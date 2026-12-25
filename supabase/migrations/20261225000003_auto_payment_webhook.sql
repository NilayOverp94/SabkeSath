-- Hardened Auto-Verify Payment Webhook Schema & Atomic RPC
-- Zero Gmail passwords, zero db.json, zero third-party AI APIs.
-- Safe & idempotent: run once in Supabase Dashboard -> SQL Editor.

-- 1. Audit log of incoming payment notifications from your own phone (MacroDroid)
CREATE TABLE IF NOT EXISTS public.payment_events (
  id                uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  dedupe_hash       text NOT NULL UNIQUE,
  source_app        text NOT NULL,
  amount_paise      int NOT NULL CHECK (amount_paise > 0),
  extracted_ref     text,
  raw_title         text,
  raw_body          text,
  status            text NOT NULL CHECK (status IN ('matched', 'unmatched', 'ambiguous', 'ignored')),
  match_reason      text,
  matched_order_id  uuid REFERENCES public.orders(id) ON DELETE SET NULL,
  received_at       timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_payment_events_received_at
  ON public.payment_events (received_at DESC);

ALTER TABLE public.payment_events ENABLE ROW LEVEL SECURITY;

-- Only admins can view payment_events; students & anon have zero access.
DROP POLICY IF EXISTS payment_events_admin_select ON public.payment_events;
CREATE POLICY payment_events_admin_select ON public.payment_events
  FOR SELECT TO authenticated
  USING (public.is_admin());

-- 2. Atomic matcher + verifier (callable strictly by service_role Edge Function)
CREATE OR REPLACE FUNCTION public.auto_verify_payment_atomic(
  p_dedupe_hash   text,
  p_source_app    text,
  p_amount_paise  int,
  p_extracted_ref text DEFAULT NULL,
  p_raw_title     text DEFAULT NULL,
  p_raw_body      text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_event_id    uuid;
  v_order       public.orders%ROWTYPE;
  v_slot        public.delivery_slots%ROWTYPE;
  v_match_count int := 0;
  v_reason      text := NULL;
  v_new_status  public.order_status;
BEGIN
  IF p_amount_paise IS NULL OR p_amount_paise <= 0 THEN
    RETURN jsonb_build_object('ok', false, 'matched', false, 'reason', 'invalid_amount');
  END IF;

  -- Serialize matching per exact amount to prevent two notifications matching one order
  PERFORM pg_advisory_xact_lock(hashtext('pay_amt:' || p_amount_paise::text));

  -- Deduplicate repeated Android notification updates (e.g. grouped/expanded alerts)
  INSERT INTO public.payment_events (
    dedupe_hash,
    source_app,
    amount_paise,
    extracted_ref,
    raw_title,
    raw_body,
    status
  )
  VALUES (
    p_dedupe_hash,
    left(coalesce(p_source_app, 'unknown'), 80),
    p_amount_paise,
    left(p_extracted_ref, 40),
    left(p_raw_title, 200),
    left(p_raw_body, 600),
    'unmatched'
  )
  ON CONFLICT (dedupe_hash) DO NOTHING
  RETURNING id INTO v_event_id;

  IF v_event_id IS NULL THEN
    RETURN jsonb_build_object('ok', true, 'matched', false, 'reason', 'duplicate');
  END IF;

  -- Priority A: Exact Order Code + Exact Amount (pending within last 60 minutes)
  IF p_extracted_ref IS NOT NULL AND length(p_extracted_ref) > 0 THEN
    SELECT * INTO v_order
    FROM public.orders
    WHERE upper(order_code) = upper(p_extracted_ref)
      AND status = 'pending_verification'
      AND total_payable_paise = p_amount_paise
      AND created_at >= clock_timestamp() - interval '60 minutes'
    FOR UPDATE;

    IF FOUND THEN
      v_reason := 'order_code_and_amount';
      v_match_count := 1;
    END IF;
  END IF;

  -- Priority B: Unique Exact Amount among pending orders in last 60 minutes
  IF v_match_count = 0 THEN
    SELECT count(*) INTO v_match_count
    FROM public.orders
    WHERE status = 'pending_verification'
      AND total_payable_paise = p_amount_paise
      AND created_at >= clock_timestamp() - interval '60 minutes';

    IF v_match_count = 1 THEN
      SELECT * INTO v_order
      FROM public.orders
      WHERE status = 'pending_verification'
        AND total_payable_paise = p_amount_paise
        AND created_at >= clock_timestamp() - interval '60 minutes'
      FOR UPDATE;
      v_reason := 'unique_exact_amount';
    ELSIF v_match_count > 1 THEN
      -- Refuse to guess when multiple pending orders share the exact same amount
      UPDATE public.payment_events
      SET status = 'ambiguous',
          match_reason = format('%s pending orders matched %s paise', v_match_count, p_amount_paise)
      WHERE id = v_event_id;

      RETURN jsonb_build_object(
        'ok', true,
        'matched', false,
        'reason', 'ambiguous',
        'candidates', v_match_count
      );
    END IF;
  END IF;

  IF v_order.id IS NULL THEN
    UPDATE public.payment_events
    SET status = 'unmatched',
        match_reason = 'no_pending_order_for_amount'
    WHERE id = v_event_id;

    RETURN jsonb_build_object('ok', true, 'matched', false, 'reason', 'unmatched');
  END IF;

  -- Re-check slot status and transition order atomically
  SELECT * INTO v_slot FROM public.delivery_slots WHERE id = v_order.slot_id;
  v_new_status := CASE
    WHEN v_slot.status = 'open' THEN 'verified_queued'::public.order_status
    ELSE 'slot_locked'::public.order_status
  END;

  UPDATE public.orders
  SET status = v_new_status,
      verified_at = clock_timestamp(),
      rejection_reason = NULL
  WHERE id = v_order.id;

  -- Recompute live slot totals so Realtime updates students & admin immediately
  PERFORM public.recompute_slot_totals(v_order.slot_id);

  INSERT INTO public.order_audit_log (order_id, actor_id, action, from_status, to_status, metadata)
  VALUES (
    v_order.id,
    NULL,
    'auto_payment_webhook',
    'pending_verification',
    v_new_status::text,
    jsonb_build_object(
      'event_id', v_event_id,
      'source_app', left(coalesce(p_source_app, 'unknown'), 80),
      'amount_paise', p_amount_paise,
      'match_reason', v_reason
    )
  );

  UPDATE public.payment_events
  SET status = 'matched',
      match_reason = v_reason,
      matched_order_id = v_order.id
  WHERE id = v_event_id;

  RETURN jsonb_build_object(
    'ok', true,
    'matched', true,
    'reason', v_reason,
    'order_code', v_order.order_code,
    'status', v_new_status::text
  );
END;
$$;

REVOKE ALL ON FUNCTION public.auto_verify_payment_atomic(text, text, int, text, text, text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.auto_verify_payment_atomic(text, text, int, text, text, text) TO service_role;
