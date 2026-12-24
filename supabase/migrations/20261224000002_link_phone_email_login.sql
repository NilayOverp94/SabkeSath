-- ============================================================================
-- Migration 010: Link Mobile Number to Email Login (Admin & Google Accounts)
-- Project: SabkeSath
-- Allows signing in with EITHER a linked 10-digit mobile number OR email
-- against the exact same auth.users account (e.g. Admin Gmail or Google Sign-In).
-- ============================================================================

CREATE OR REPLACE FUNCTION public.resolve_login_email(p_phone text)
RETURNS text
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_clean text;
  v_email text;
BEGIN
  v_clean := regexp_replace(COALESCE(p_phone, ''), '\D', '', 'g');
  IF length(v_clean) > 10 THEN
    v_clean := right(v_clean, 10);
  END IF;

  IF v_clean !~ '^[0-9]{10}$' THEN
    RETURN NULL;
  END IF;

  SELECT u.email
    INTO v_email
  FROM public.profiles p
  JOIN auth.users u ON u.id = p.id
  WHERE p.phone = v_clean
  LIMIT 1;

  RETURN v_email;
END;
$$;

REVOKE ALL ON FUNCTION public.resolve_login_email(text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.resolve_login_email(text) TO anon, authenticated;
