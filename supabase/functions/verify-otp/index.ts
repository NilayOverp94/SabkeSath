// Supabase Edge Function: verify-otp
// Verifies a 6-digit SMS OTP against the salted SHA-256 hash in public.otp_verifications
// and marks public.profiles.phone_verified = true on success.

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

function constantTimeEqual(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) {
    diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  }
  return diff === 0;
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY") ?? "";
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";

    const authHeader = req.headers.get("Authorization") ?? "";
    const userClient = createClient(supabaseUrl, anonKey, {
      global: { headers: { Authorization: authHeader } },
    });
    const {
      data: { user },
      error: authErr,
    } = await userClient.auth.getUser();
    if (authErr || !user) {
      return jsonResponse({ error: "Please sign in first." }, 401);
    }

    const payload = await req.json().catch(() => ({}));
    const rawPhone = String(payload?.phone ?? "").replace(/\D/g, "");
    const phone = rawPhone.length >= 10 ? rawPhone.slice(-10) : rawPhone;
    const code = String(payload?.code ?? "").replace(/\D/g, "");

    if (!/^[6-9]\d{9}$/.test(phone) || code.length !== 6) {
      return jsonResponse(
        { error: "Enter a valid 10-digit number and 6-digit OTP." },
        400,
      );
    }

    const admin = createClient(supabaseUrl, serviceKey);

    const { data: row } = await admin
      .from("otp_verifications")
      .select("id, salt, otp_hash, attempts, max_attempts, expires_at")
      .eq("user_id", user.id)
      .eq("phone", phone)
      .is("consumed_at", null)
      .order("created_at", { ascending: false })
      .limit(1)
      .maybeSingle();

    if (!row) {
      return jsonResponse(
        { error: "No active OTP found. Please request a new code." },
        400,
      );
    }

    if (new Date(row.expires_at).getTime() < Date.now()) {
      return jsonResponse(
        { error: "OTP expired. Please request a new code." },
        400,
      );
    }

    if (row.attempts >= row.max_attempts) {
      return jsonResponse(
        { error: "Too many wrong attempts. Request a new OTP." },
        429,
      );
    }

    const computed = await sha256Hex(`${row.salt}:${code}`);
    if (!constantTimeEqual(computed, row.otp_hash)) {
      await admin
        .from("otp_verifications")
        .update({ attempts: row.attempts + 1 })
        .eq("id", row.id);
      const left = Math.max(0, row.max_attempts - (row.attempts + 1));
      return jsonResponse(
        { error: `Incorrect OTP. ${left} attempt${left === 1 ? "" : "s"} left.` },
        400,
      );
    }

    // Success: consume OTP and mark phone verified on profile
    const nowIso = new Date().toISOString();
    await admin
      .from("otp_verifications")
      .update({ consumed_at: nowIso })
      .eq("id", row.id);

    await admin
      .from("profiles")
      .update({
        phone,
        phone_verified: true,
        phone_verified_at: nowIso,
      })
      .eq("id", user.id);

    return jsonResponse({ verified: true, phone });
  } catch (e) {
    return jsonResponse({ error: `verify-otp failed: ${String(e)}` }, 500);
  }
});
