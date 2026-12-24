-- ============================================================================
-- Migration 011: Passwordless SMS OTP Login & Signup
-- Project: SabkeSath
-- Allows unauthenticated students to request & verify a 6-digit OTP using
-- only their 10-digit mobile number (zero password required).
-- ============================================================================

ALTER TABLE public.otp_verifications
  ALTER COLUMN user_id DROP NOT NULL;
