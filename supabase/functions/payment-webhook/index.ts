// Supabase Edge Function: payment-webhook
// Receives real-time UPI payment-received notifications from MacroDroid on the
// admin's Android phone (FamApp, PhonePe, GPay, Paytm, BHIM, Amazon Pay).
//
// Security:
// - Strictly POST only
// - Constant-time check against PAYMENT_WEBHOOK_SECRET header (`X-Webhook-Secret`)
// - Whitelisted UPI app names only (never Gmail, WhatsApp, or SMS)
// - Credit-only guard (ignores sent / paid to / debited / failed alerts)
// - Atomic Postgres matching via public.auto_verify_payment_atomic (deduped)
//
// Required Supabase Function Secret:
//   PAYMENT_WEBHOOK_SECRET = <long random secret, e.g. openssl rand -hex 24>
//
// Optional Secret:
//   ALLOWED_UPI_APPS = super.money,supermoney,famapp,fampay,phonepe,gpay,google pay,paytm,bhim,amazon pay

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

function jsonResponse(body: Record<string, unknown>, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

function constantTimeEqual(a: string, b: string): boolean {
  if (a.length !== b.length || a.length === 0) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) {
    diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  }
  return diff === 0;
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

function parseAmountPaise(text: string): number | null {
  // Matches: ₹120, ₹120.03, Rs. 1,250.50, INR 99.01
  const patterns = [
    /(?:₹|rs\.?|inr)\s*([0-9][0-9,]*(?:\.[0-9]{1,2})?)/i,
    /received\s+(?:a\s+payment\s+of\s+)?([0-9][0-9,]*(?:\.[0-9]{1,2})?)/i,
  ];
  for (const re of patterns) {
    const m = re.exec(text);
    if (!m) continue;
    const cleaned = m[1].replace(/,/g, "");
    const value = Number.parseFloat(cleaned);
    if (Number.isFinite(value) && value > 0 && value <= 50_000) {
      return Math.round(value * 100);
    }
  }
  return null;
}

function parseOrderRef(text: string): string | null {
  const m = /\b(SS-[A-Z0-9-]{4,24})\b/i.exec(text);
  return m ? m[1].toUpperCase() : null;
}

function isIncomingCredit(text: string): boolean {
  const lower = text.toLowerCase();

  // Reject outgoing / failed / request notifications strictly
  const deny = [
    "paid to",
    "sent to",
    "you paid",
    "you sent",
    "debited",
    "deducted",
    "payment failed",
    "declined",
    "unsuccessful",
    "pending request",
    "requested money",
    "collect request",
    "autopay",
    "cashback",
  ];
  if (deny.some((phrase) => lower.includes(phrase))) {
    return false;
  }

  // Require a clear incoming credit signal
  const allow = [
    "received",
    "credited",
    "sent you",
    "paid you",
    "money received",
    "payment received",
    "added to your",
    "deposited",
  ];
  return allow.some((phrase) => lower.includes(phrase));
}

Deno.serve(async (req) => {
  if (req.method !== "POST") {
    return jsonResponse({ error: "Method Not Allowed" }, 405);
  }

  try {
    const expectedSecret = (Deno.env.get("PAYMENT_WEBHOOK_SECRET") ?? "").trim();
    if (expectedSecret.length < 16) {
      console.error("PAYMENT_WEBHOOK_SECRET missing or too short");
      return jsonResponse({ error: "Webhook not configured." }, 503);
    }

    const providedSecret = (
      req.headers.get("X-Webhook-Secret") ??
      req.headers.get("x-webhook-secret") ??
      ""
    ).trim();

    if (!constantTimeEqual(providedSecret, expectedSecret)) {
      return jsonResponse({ error: "Unauthorized" }, 401);
    }

    const payload = await req.json().catch(() => null);
    if (!payload || typeof payload !== "object") {
      return jsonResponse({ error: "Invalid JSON body" }, 400);
    }

    const app = String(payload.app ?? payload.source_app ?? "").trim();
    const title = String(payload.title ?? "").trim().slice(0, 200);
    const body = String(payload.text ?? payload.body ?? "").trim().slice(0, 600);
    const combined = `${title} ${body}`.trim();

    if (!combined) {
      return jsonResponse({ ok: true, matched: false, reason: "empty_text" });
    }

    // Only accept notifications from real UPI apps (never Gmail / WhatsApp / SMS)
    const allowedRaw =
      Deno.env.get("ALLOWED_UPI_APPS") ??
      "super.money,supermoney,famapp,fampay,phonepe,gpay,google pay,paytm,bhim,amazon pay";
    const allowedApps = allowedRaw
      .split(",")
      .map((s) => s.trim().toLowerCase())
      .filter(Boolean);

    const appLower = app.toLowerCase();
    const isAllowedApp =
      appLower.length > 0 &&
      allowedApps.some((a) => appLower.includes(a));

    if (!isAllowedApp) {
      return jsonResponse({ ok: true, matched: false, reason: "ignored_app" });
    }

    if (!isIncomingCredit(combined)) {
      return jsonResponse({ ok: true, matched: false, reason: "not_credit" });
    }

    const amountPaise = parseAmountPaise(combined);
    if (!amountPaise) {
      return jsonResponse({ ok: true, matched: false, reason: "no_amount" });
    }

    const extractedRef = parseOrderRef(combined);

    // Build a deterministic 2-minute bucket dedupe hash to ignore duplicate OS alerts
    // (while still allowing two legitimate same-amount payments spaced apart).
    const twoMinBucket = Math.floor(Date.now() / (2 * 60 * 1000));
    const dedupeHash = await sha256Hex(
      `${appLower}|${amountPaise}|${extractedRef ?? ""}|${twoMinBucket}|${combined.slice(0, 120)}`,
    );

    const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
    const admin = createClient(supabaseUrl, serviceKey);

    const { data, error } = await admin.rpc("auto_verify_payment_atomic", {
      p_dedupe_hash: dedupeHash,
      p_source_app: app,
      p_amount_paise: amountPaise,
      p_extracted_ref: extractedRef,
      p_raw_title: title,
      p_raw_body: body,
    });

    if (error) {
      console.error("auto_verify_payment_atomic error:", error.message);
      return jsonResponse({ error: "Verification failed." }, 500);
    }

    return jsonResponse(
      typeof data === "object" && data !== null
        ? (data as Record<string, unknown>)
        : { ok: true, matched: false },
    );
  } catch (e) {
    console.error("payment-webhook unexpected error:", String(e));
    return jsonResponse({ error: "Internal error" }, 500);
  }
});
