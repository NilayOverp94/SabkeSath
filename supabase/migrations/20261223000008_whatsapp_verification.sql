-- ============================================================================
-- Migration 008: Tap-to-Verify on WhatsApp (₹0 forever)
-- Project: SabkeSath
-- Adds whatsapp_verified status on profiles, admin_whatsapp_phone on app_settings
-- (stored strictly in DB — never hardcoded in source/git), and an admin-only
-- RPC to mark a student's WhatsApp number as verified.
-- ============================================================================

-- 1. Profile verification columns
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS whatsapp_verified boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS whatsapp_verified_at timestamptz;

-- 2. Admin WhatsApp number (nullable, edited from Admin Console)
ALTER TABLE public.app_settings
  ADD COLUMN IF NOT EXISTS admin_whatsapp_phone text;

-- 3. Admin-only RPC to toggle a student's WhatsApp verification status
CREATE OR REPLACE FUNCTION public.admin_set_whatsapp_verified(
  p_user_id uuid,
  p_verified boolean
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NOT public.is_admin() THEN
    RAISE EXCEPTION 'Forbidden: admin only';
  END IF;

  UPDATE public.profiles
  SET
    whatsapp_verified    = p_verified,
    whatsapp_verified_at = CASE WHEN p_verified THEN now() ELSE NULL END,
    updated_at           = now()
  WHERE id = p_user_id;
END;
$$;

REVOKE ALL ON FUNCTION public.admin_set_whatsapp_verified(uuid, boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_set_whatsapp_verified(uuid, boolean) TO authenticated;
