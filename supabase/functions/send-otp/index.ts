// Supabase Edge Function: send-otp (passwordless + authenticated support)
// Generates a 6-digit OTP, atomically enforces 120s cooldown + hourly/daily caps
// via public.otp_request_atomic, and sends SMS via Free-OTP-Gateway with timeout.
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

function normalizeIndianPhone(input: unknown): string | null {
  const digits = String(input ?? "").replace(/\D/g, "");
  const match = /^(?:91)?([6-9]\d{9})$/.exec(digits);
  return match ? match[1] : null;
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (req.method !== "POST") {
    return jsonResponse({ error: "Method Not Allowed" }, 405);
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
    const phone = normalizeIndianPhone(payload?.phone);
    if (!phone) {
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

    // Atomically enforce 120s cooldown, 6/hr cap, and 80/day global SMS cap
    const otp = generateOtp6();
    const salt = randomSalt();
    const otpHash = await sha256Hex(`${salt}:${otp}`);
    const expiresAt = new Date(Date.now() + 5 * 60 * 1000).toISOString();

    const { data: rpcRes, error: rpcErr } = await admin.rpc(
      "otp_request_atomic",
      {
        p_phone: phone,
        p_user_id: userId,
        p_salt: salt,
        p_otp_hash: otpHash,
        p_expires_at: expiresAt,
      },
    );

    if (rpcErr) {
      console.error("otp_request_atomic error:", rpcErr.message);
      return jsonResponse(
        { error: "Could not send OTP right now. Please try again." },
        500,
      );
    }

    if (!rpcRes || rpcRes.ok !== true) {
      return jsonResponse(
        {
          error:
            typeof rpcRes?.error === "string"
              ? rpcRes.error
              : "Please wait 2 minutes before requesting another OTP.",
        },
        Number(rpcRes?.status ?? 429),
      );
    }

    const insertedId = rpcRes.id as string | undefined;

    // Send SMS via Free-OTP-Gateway with strict 10-second timeout
    const controller = new AbortController();
    const timeout = setTimeout(() => controller.abort(), 10_000);
    let smsResp: Response;
    try {
      smsResp = await fetch(`${gatewayUrl}/api/send`, {
        method: "POST",
        signal: controller.signal,
        headers: {
          "Content-Type": "application/json",
          "X-API-Key": gatewayKey,
          "ngrok-skip-browser-warning": "1",
        },
        body: JSON.stringify({
          phone_number: `+91${phone}`,
          message: `Your SabkeSath OTP is ${otp}. Valid for 5 minutes.`,
        }),
      });
    } catch (fetchErr) {
      console.error("OTP gateway fetch error:", String(fetchErr));
      if (insertedId) {
        await admin.from("otp_verifications").delete().eq("id", insertedId);
      }
      return jsonResponse(
        {
          error: "OTP service is temporarily unavailable. Please try again shortly.",
        },
        502,
      );
    } finally {
      clearTimeout(timeout);
    }

    if (!smsResp.ok) {
      const errText = await smsResp.text().catch(() => "");
      console.error(`OTP gateway HTTP ${smsResp.status}:`, errText.slice(0, 200));
      if (insertedId) {
        await admin.from("otp_verifications").delete().eq("id", insertedId);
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
