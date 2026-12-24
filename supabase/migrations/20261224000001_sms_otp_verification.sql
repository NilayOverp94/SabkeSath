-- ============================================================================
-- Migration 009: Self-Hosted SMS OTP Verification (Free-OTP-Gateway)
-- Project: SabkeSath
-- Stores ONLY salted SHA-256 hashes of 6-digit OTPs with strict RLS
-- (service_role / Edge Functions only — students can never read OTP hashes).
-- ============================================================================

-- 1. Phone verification columns on profiles
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS phone_verified boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS phone_verified_at timestamptz;

-- 2. Private OTP table (no client SELECT/INSERT/UPDATE/DELETE policies)
CREATE TABLE IF NOT EXISTS public.otp_verifications (
  id           uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id      uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  phone        text NOT NULL CHECK (phone ~ '^[0-9]{10}$'),
  salt         text NOT NULL,
  otp_hash     text NOT NULL,
  attempts     int NOT NULL DEFAULT 0 CHECK (attempts >= 0),
  max_attempts int NOT NULL DEFAULT 5 CHECK (max_attempts BETWEEN 1 AND 10),
  expires_at   timestamptz NOT NULL,
  consumed_at  timestamptz,
  created_at   timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_otp_user_created
  ON public.otp_verifications (user_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_otp_phone_created
  ON public.otp_verifications (phone, created_at DESC);

ALTER TABLE public.otp_verifications ENABLE ROW LEVEL SECURITY;

-- Explicitly revoke direct access from client roles; Edge Functions use service_role
REVOKE ALL ON TABLE public.otp_verifications FROM PUBLIC, anon, authenticated;
