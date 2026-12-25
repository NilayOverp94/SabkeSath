// Supabase Edge Function: send-otp (passwordless + authenticated support)
// Generates a 6-digit OTP, stores a salted SHA-256 hash in public.otp_verifications,
// enforces cooldown + hourly rate limit per phone, and sends SMS via Free-OTP-Gateway.
//
// Required Supabase Function Secrets:
//   OTP_GATEWAY_URL  = https://<your-cloudflare-tunnel-or-domain>
//   OTP_GATEWAY_KEY  = <X-API-Key shown inside Free-OTP-Gateway app>

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

function jsonResponse(body: Record<string, unknown>, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

async function sha256Hex(input: string): Promise<string> {
  const buf = await crypto.subtle.digest(
    "SHA-256",
    new TextEncoder().encode(input),
  );
  return Array.from(new Uint8Array(buf))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

function generateOtp6(): string {
  const arr = new Uint32Array(1);
  crypto.getRandomValues(arr);
  return (arr[0] % 1_000_000).toString().padStart(6, "0");
}

function randomSalt(): string {
  const arr = new Uint8Array(16);
  crypto.getRandomValues(arr);
  return Array.from(arr)
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY") ?? "";
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
    const gatewayUrl = (Deno.env.get("OTP_GATEWAY_URL") ?? "").replace(
      /\/+$/,
      "",
    );
    const gatewayKey = Deno.env.get("OTP_GATEWAY_KEY") ?? "";

    if (!gatewayUrl || !gatewayKey) {
      console.error("Missing OTP gateway secrets");
      return jsonResponse(
        { error: "OTP service is temporarily unavailable. Please try again later." },
        503,
      );
    }

    const payload = await req.json().catch(() => ({}));
    const rawPhone = String(payload?.phone ?? "").replace(/\D/g, "");
    const phone = rawPhone.length >= 10 ? rawPhone.slice(-10) : rawPhone;
    if (!/^[6-9]\d{9}$/.test(phone)) {
      return jsonResponse(
        { error: "Enter a valid 10-digit Indian mobile number." },
        400,
      );
    }

    // Optional: attach user_id if called while already signed in
    let userId: string | null = null;
    const authHeader = req.headers.get("Authorization") ?? "";
    if (authHeader.startsWith("Bearer ")) {
      try {
        const userClient = createClient(supabaseUrl, anonKey, {
          global: { headers: { Authorization: authHeader } },
        });
        const { data } = await userClient.auth.getUser();
        userId = data?.user?.id ?? null;
      } catch {
        userId = null;
      }
    }

    const admin = createClient(supabaseUrl, serviceKey);

    // 1. 2-minute (120-second) resend cooldown per phone
    const cooldownSince = new Date(Date.now() - 120 * 1000).toISOString();
    const { data: recent } = await admin
      .from("otp_verifications")
      .select("created_at")
      .eq("phone", phone)
      .gte("created_at", cooldownSince)
      .order("created_at", { ascending: false })
      .limit(1);

    if (recent && recent.length > 0) {
      return jsonResponse(
        { error: "Please wait 2 minutes before requesting another OTP." },
        429,
      );
    }

    // 2. Hourly cap per phone (protects personal SIM 100 SMS/day limit)
    const hourAgo = new Date(Date.now() - 60 * 60 * 1000).toISOString();
    const { count: hourlyCount } = await admin
      .from("otp_verifications")
      .select("id", { count: "exact", head: true })
      .eq("phone", phone)
      .gte("created_at", hourAgo);

    if ((hourlyCount ?? 0) >= 6) {
      return jsonResponse(
        { error: "Too many OTP requests for this number. Try again in an hour." },
        429,
      );
    }

    // 3. Generate & store hashed OTP (5-min expiry)
    const otp = generateOtp6();
    const salt = randomSalt();
    const otpHash = await sha256Hex(`${salt}:${otp}`);
    const expiresAt = new Date(Date.now() + 5 * 60 * 1000).toISOString();

    const { data: inserted, error: insErr } = await admin
      .from("otp_verifications")
      .insert({
        user_id: userId,
        phone,
        salt,
        otp_hash: otpHash,
        expires_at: expiresAt,
      })
      .select("id")
      .single();

    if (insErr) {
      console.error("otp_verifications insert error:", insErr.message);
      return jsonResponse(
        { error: "Could not send OTP right now. Please try again." },
        500,
      );
    }

    // 4. Send SMS via Free-OTP-Gateway
    let smsResp: Response;
    try {
      smsResp = await fetch(`${gatewayUrl}/api/send`, {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "X-API-Key": gatewayKey,
        },
        body: JSON.stringify({
          phone_number: `+91${phone}`,
          message: `Your SabkeSath OTP is ${otp}. Valid for 5 minutes.`,
        }),
      });
    } catch (fetchErr) {
      console.error("OTP gateway fetch error:", String(fetchErr));
      // Clean up row on network/DNS failure so user doesn't hit a false 2-min cooldown
      if (inserted?.id) {
        await admin.from("otp_verifications").delete().eq("id", inserted.id);
      }
      return jsonResponse(
        {
          error: "OTP service is temporarily unavailable. Please try again shortly.",
        },
        502,
      );
    }

    if (!smsResp.ok) {
      const errText = await smsResp.text().catch(() => "");
      console.error(`OTP gateway HTTP ${smsResp.status}:`, errText.slice(0, 200));
      if (inserted?.id) {
        await admin.from("otp_verifications").delete().eq("id", inserted.id);
      }
      return jsonResponse(
        {
          error: "OTP service is temporarily unavailable. Please try again shortly.",
        },
        502,
      );
    }

    return jsonResponse({
      success: true,
      expires_in_seconds: 300,
      cooldown_seconds: 120,
    });
  } catch (e) {
    console.error("send-otp unexpected error:", String(e));
    return jsonResponse(
      { error: "Could not send OTP right now. Please try again." },
      500,
    );
  }
});
