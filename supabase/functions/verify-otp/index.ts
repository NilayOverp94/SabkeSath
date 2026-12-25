// Supabase Edge Function: verify-otp (passwordless login/signup + phone verify)
// Uses atomic Postgres helpers (otp_record_failed_attempt / otp_consume_atomic)
// to eliminate TOCTOU brute-force & OTP replay race conditions.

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

    const payload = await req.json().catch(() => ({}));
    const phone = normalizeIndianPhone(payload?.phone);
    const code = String(payload?.code ?? "").replace(/\D/g, "");

    if (!phone || code.length !== 6) {
      return jsonResponse(
        { error: "Enter a valid 10-digit number and 6-digit OTP." },
        400,
      );
    }

    const admin = createClient(supabaseUrl, serviceKey);

    const { data: row } = await admin
      .from("otp_verifications")
      .select("id, salt, otp_hash, attempts, max_attempts, expires_at")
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
      const { data: leftRaw } = await admin.rpc("otp_record_failed_attempt", {
        p_id: row.id,
      });
      const left = typeof leftRaw === "number" ? leftRaw : 0;
      if (left === 0) {
        return jsonResponse(
          { error: "Too many wrong attempts. Request a new OTP." },
          429,
        );
      }
      return jsonResponse(
        { error: `Incorrect OTP. ${left} attempt${left === 1 ? "" : "s"} left.` },
        400,
      );
    }

    // Atomically mark OTP consumed (strictly single-use even under concurrent replay)
    const { data: consumedOk, error: consumeErr } = await admin.rpc(
      "otp_consume_atomic",
      { p_id: row.id },
    );

    if (consumeErr || consumedOk !== true) {
      return jsonResponse(
        { error: "OTP already used or expired. Please request a new code." },
        400,
      );
    }

    const nowIso = new Date().toISOString();

    // Authenticated phone-verification flow
    let callerUserId: string | null = null;
    const authHeader = req.headers.get("Authorization") ?? "";
    if (authHeader.startsWith("Bearer ")) {
      try {
        const userClient = createClient(supabaseUrl, anonKey, {
          global: { headers: { Authorization: authHeader } },
        });
        const { data } = await userClient.auth.getUser();
        callerUserId = data?.user?.id ?? null;
      } catch {
        callerUserId = null;
      }
    }

    if (callerUserId) {
      const { error: updErr } = await admin
        .from("profiles")
        .update({
          phone,
          phone_verified: true,
          phone_verified_at: nowIso,
        })
        .eq("id", callerUserId);

      if (updErr) {
        console.error("Profile phone update error:", updErr.message);
        return jsonResponse(
          { error: "That phone number is already linked to another account." },
          409,
        );
      }
      return jsonResponse({ verified: true, phone });
    }

    // Passwordless Login / Signup flow
    let targetEmail: string | null = null;
    let targetUserId: string | null = null;
    let isNewUser = false;

    const { data: existingProfile } = await admin
      .from("profiles")
      .select("id")
      .eq("phone", phone)
      .maybeSingle();

    if (existingProfile?.id) {
      targetUserId = existingProfile.id;
      const { data: authUser } = await admin.auth.admin.getUserById(
        existingProfile.id,
      );
      targetEmail = authUser?.user?.email ?? null;
    }

    if (!targetEmail) {
      const syntheticEmail = `${phone}@phone.sabkesath.app`;
      targetEmail = syntheticEmail;
      const { data: created, error: createErr } =
        await admin.auth.admin.createUser({
          email: syntheticEmail,
          email_confirm: true,
          user_metadata: { phone, auth_method: "sms_otp" },
        });
      if (!createErr && created?.user?.id) {
        isNewUser = true;
        targetUserId = created.user.id;
      }
    }

    // Issue magiclink token_hash first before committing verified state
    const { data: linkData, error: linkErr } =
      await admin.auth.admin.generateLink({
        type: "magiclink",
        email: targetEmail,
      });

    if (linkErr || !linkData?.properties?.hashed_token) {
      console.error("generateLink error:", linkErr?.message ?? "unknown");
      return jsonResponse(
        { error: "Could not sign you in right now. Please try again." },
        500,
      );
    }

    if (targetUserId) {
      await admin
        .from("profiles")
        .update({
          phone,
          phone_verified: true,
          phone_verified_at: nowIso,
        })
        .eq("id", targetUserId);
    }

    return jsonResponse({
      verified: true,
      phone,
      token_hash: linkData.properties.hashed_token,
      is_new_user: isNewUser,
    });
  } catch (e) {
    console.error("verify-otp unexpected error:", String(e));
    return jsonResponse(
      { error: "Could not verify OTP right now. Please try again." },
      500,
    );
  }
});
