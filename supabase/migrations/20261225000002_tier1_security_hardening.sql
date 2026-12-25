-- Tier 1 Security Hardening Migration
-- Safe & idempotent: run once in Supabase Dashboard -> SQL Editor.

-- 1. Stop unauthenticated phone -> email enumeration (including admin Gmail!)
DO $$
BEGIN
  IF to_regprocedure('public.resolve_login_email(text)') IS NOT NULL THEN
    REVOKE EXECUTE ON FUNCTION public.resolve_login_email(text) FROM anon, authenticated;
  END IF;
END
$$;

-- 2. Lock privileged verification columns on public.profiles so students
--    cannot self-mark phone_verified / whatsapp_verified via direct UPDATE.
--    Also resets verification whenever a non-admin changes their phone number.
CREATE OR REPLACE FUNCTION public.guard_profile_privileged_cols()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF auth.uid() IS NOT NULL AND NOT public.is_admin() THEN
    NEW.role := OLD.role;
    NEW.is_active := OLD.is_active;
    NEW.phone_verified := OLD.phone_verified;
    NEW.phone_verified_at := OLD.phone_verified_at;
    NEW.whatsapp_verified := OLD.whatsapp_verified;
    NEW.whatsapp_verified_at := OLD.whatsapp_verified_at;

    IF NEW.phone IS DISTINCT FROM OLD.phone THEN
      NEW.phone_verified := false;
      NEW.phone_verified_at := NULL;
      NEW.whatsapp_verified := false;
      NEW.whatsapp_verified_at := NULL;
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_guard_profile_privileged_cols ON public.profiles;
CREATE TRIGGER trg_guard_profile_privileged_cols
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.guard_profile_privileged_cols();

-- 3. Tighten analytics_events INSERT policy (prevent user_id spoofing & bloat)
DROP POLICY IF EXISTS analytics_insert_any ON public.analytics_events;
CREATE POLICY analytics_insert_any ON public.analytics_events
  FOR INSERT TO anon, authenticated
  WITH CHECK (
    ((user_id IS NULL AND auth.uid() IS NULL) OR (user_id = auth.uid()))
    AND length(coalesce(event_name, '')) BETWEEN 1 AND 80
    AND pg_column_size(coalesce(meta, '{}'::jsonb)) <= 4096
  );

-- 4. Fix device_tokens policy so admins can manage tokens without WITH CHECK failure
DROP POLICY IF EXISTS device_tokens_owner_all ON public.device_tokens;
CREATE POLICY device_tokens_owner_all ON public.device_tokens
  FOR ALL TO authenticated
  USING (user_id = auth.uid() OR public.is_admin())
  WITH CHECK (user_id = auth.uid() OR public.is_admin());

-- 5. Atomic OTP request & rate-limiting RPC (eliminates concurrent TOCTOU bypass
--    and protects the personal SIM's 100 SMS/day quota with a global daily cap).
--    Callable strictly by service_role (Edge Functions).
CREATE OR REPLACE FUNCTION public.otp_request_atomic(
  p_phone text,
  p_user_id uuid,
  p_salt text,
  p_otp_hash text,
  p_expires_at timestamptz
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_recent_count int;
  v_hourly_count int;
  v_daily_global int;
  v_id uuid;
BEGIN
  -- Serialize requests for this phone number inside the transaction
  PERFORM pg_advisory_xact_lock(hashtext('otp:' || p_phone));

  -- 120s cooldown per phone
  SELECT count(*) INTO v_recent_count
  FROM public.otp_verifications
  WHERE phone = p_phone
    AND created_at >= clock_timestamp() - interval '120 seconds';

  IF v_recent_count > 0 THEN
    RETURN jsonb_build_object(
      'ok', false,
      'status', 429,
      'error', 'Please wait 2 minutes before requesting another OTP.'
    );
  END IF;

  -- Hourly cap per phone (6/hr)
  SELECT count(*) INTO v_hourly_count
  FROM public.otp_verifications
  WHERE phone = p_phone
    AND created_at >= clock_timestamp() - interval '1 hour';

  IF v_hourly_count >= 6 THEN
    RETURN jsonb_build_object(
      'ok', false,
      'status', 429,
      'error', 'Too many OTP requests for this number. Please try again in an hour.'
    );
  END IF;

  -- Global daily cap (protects personal SIM 100 SMS/day quota from SMS bombing)
  SELECT count(*) INTO v_daily_global
  FROM public.otp_verifications
  WHERE created_at >= clock_timestamp() - interval '24 hours';

  IF v_daily_global >= 80 THEN
    RETURN jsonb_build_object(
      'ok', false,
      'status', 429,
      'error', 'Daily OTP limit reached. Please try again later.'
    );
  END IF;

  INSERT INTO public.otp_verifications (user_id, phone, salt, otp_hash, expires_at)
  VALUES (p_user_id, p_phone, p_salt, p_otp_hash, p_expires_at)
  RETURNING id INTO v_id;

  RETURN jsonb_build_object('ok', true, 'id', v_id);
END;
$$;

REVOKE ALL ON FUNCTION public.otp_request_atomic(text, uuid, text, text, timestamptz) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.otp_request_atomic(text, uuid, text, text, timestamptz) TO service_role;

-- 6. Atomic OTP attempt counter & single-use consume helpers (prevents brute-force
--    race & double-replay minting two magiclink tokens).
CREATE OR REPLACE FUNCTION public.otp_record_failed_attempt(p_id uuid)
RETURNS int
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_left int;
BEGIN
  UPDATE public.otp_verifications
  SET attempts = attempts + 1
  WHERE id = p_id
    AND consumed_at IS NULL
    AND attempts < max_attempts
  RETURNING greatest(0, max_attempts - attempts) INTO v_left;

  RETURN coalesce(v_left, 0);
END;
$$;

REVOKE ALL ON FUNCTION public.otp_record_failed_attempt(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.otp_record_failed_attempt(uuid) TO service_role;

CREATE OR REPLACE FUNCTION public.otp_consume_atomic(p_id uuid)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_consumed_id uuid;
BEGIN
  UPDATE public.otp_verifications
  SET consumed_at = clock_timestamp()
  WHERE id = p_id
    AND consumed_at IS NULL
    AND expires_at >= clock_timestamp()
    AND attempts < max_attempts
  RETURNING id INTO v_consumed_id;

  RETURN v_consumed_id IS NOT NULL;
END;
$$;

REVOKE ALL ON FUNCTION public.otp_consume_atomic(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.otp_consume_atomic(uuid) TO service_role;

-- 7. OTP housekeeping helper (purge expired/consumed rows older than 24h)
CREATE OR REPLACE FUNCTION public.cleanup_old_otps()
RETURNS int
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_deleted int;
BEGIN
  DELETE FROM public.otp_verifications
  WHERE (consumed_at IS NOT NULL AND consumed_at < clock_timestamp() - interval '24 hours')
     OR expires_at < clock_timestamp() - interval '24 hours';
  GET DIAGNOSTICS v_deleted = ROW_COUNT;
  RETURN v_deleted;
END;
$$;

REVOKE ALL ON FUNCTION public.cleanup_old_otps() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.cleanup_old_otps() TO service_role;

-- 8. Also purge stale OTP rows automatically whenever sync runs
--    (call inside your existing pg_cron or manually anytime via: SELECT public.cleanup_old_otps();)
