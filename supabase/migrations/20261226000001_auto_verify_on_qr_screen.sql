-- Instant Auto-Verify While User Is Still On The UPI QR Screen
-- Safe & idempotent: run once in Supabase Dashboard -> SQL Editor.

ALTER TABLE public.payment_events
  ADD COLUMN IF NOT EXISTS matched_intent_id uuid REFERENCES public.checkout_intents(id) ON DELETE SET NULL;

CREATE INDEX IF NOT EXISTS idx_payment_events_matched_intent
  ON public.payment_events (matched_intent_id)
  WHERE matched_intent_id IS NOT NULL;

-- 1. Upgrade atomic matcher so incoming UPI notifications match EITHER:
--    (a) a submitted pending_verification order, OR
--    (b) an active unconsumed checkout_intent while the student is still on the QR screen!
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
  v_intent      public.checkout_intents%ROWTYPE;
  v_slot        public.delivery_slots%ROWTYPE;
  v_match_count int := 0;
  v_intent_cnt  int := 0;
  v_reason      text := NULL;
  v_new_status  public.order_status;
BEGIN
  IF p_amount_paise IS NULL OR p_amount_paise <= 0 THEN
    RETURN jsonb_build_object('ok', false, 'matched', false, 'reason', 'invalid_amount');
  END IF;

  PERFORM pg_advisory_xact_lock(hashtext('pay_amt:' || p_amount_paise::text));

  INSERT INTO public.payment_events (
    dedupe_hash, source_app, amount_paise, extracted_ref, raw_title, raw_body, status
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

  -- Priority A: Exact Order Code + Exact Amount on submitted pending order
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

  -- Priority B: Unique Exact Amount on submitted pending order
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
      UPDATE public.payment_events
      SET status = 'ambiguous',
          match_reason = format('%s pending orders matched %s paise', v_match_count, p_amount_paise)
      WHERE id = v_event_id;

      RETURN jsonb_build_object('ok', true, 'matched', false, 'reason', 'ambiguous', 'candidates', v_match_count);
    END IF;
  END IF;

  -- If a pending order matched, verify it right away!
  IF v_order.id IS NOT NULL THEN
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

    PERFORM public.recompute_slot_totals(v_order.slot_id);

    INSERT INTO public.order_audit_log (order_id, actor_id, action, from_status, to_status, metadata)
    VALUES (
      v_order.id, NULL, 'auto_payment_webhook', 'pending_verification', v_new_status::text,
      jsonb_build_object('event_id', v_event_id, 'source_app', left(coalesce(p_source_app, 'unknown'), 80), 'amount_paise', p_amount_paise, 'match_reason', v_reason)
    );

    UPDATE public.payment_events
    SET status = 'matched', match_reason = v_reason, matched_order_id = v_order.id
    WHERE id = v_event_id;

    RETURN jsonb_build_object('ok', true, 'matched', true, 'reason', v_reason, 'order_code', v_order.order_code, 'status', v_new_status::text);
  END IF;

  -- Priority C: Match active checkout_intent while student is STILL staring at the QR screen!
  IF p_extracted_ref IS NOT NULL AND length(p_extracted_ref) > 0 THEN
    SELECT * INTO v_intent
    FROM public.checkout_intents
    WHERE upper(order_code) = upper(p_extracted_ref)
      AND consumed_order_id IS NULL
      AND total_payable_paise = p_amount_paise
      AND created_at >= clock_timestamp() - interval '30 minutes'
    FOR UPDATE;

    IF FOUND THEN
      v_intent_cnt := 1;
      v_reason := 'intent_code_and_amount';
    END IF;
  END IF;

  IF v_intent_cnt = 0 THEN
    SELECT count(*) INTO v_intent_cnt
    FROM public.checkout_intents
    WHERE consumed_order_id IS NULL
      AND total_payable_paise = p_amount_paise
      AND created_at >= clock_timestamp() - interval '30 minutes';

    IF v_intent_cnt = 1 THEN
      SELECT * INTO v_intent
      FROM public.checkout_intents
      WHERE consumed_order_id IS NULL
        AND total_payable_paise = p_amount_paise
        AND created_at >= clock_timestamp() - interval '30 minutes'
      FOR UPDATE;
      v_reason := 'intent_unique_amount';
    ELSIF v_intent_cnt > 1 THEN
      UPDATE public.payment_events
      SET status = 'ambiguous',
          match_reason = format('%s active intents matched %s paise', v_intent_cnt, p_amount_paise)
      WHERE id = v_event_id;

      RETURN jsonb_build_object('ok', true, 'matched', false, 'reason', 'ambiguous', 'candidates', v_intent_cnt);
    END IF;
  END IF;

  IF v_intent.id IS NOT NULL THEN
    UPDATE public.payment_events
    SET status = 'matched',
        match_reason = v_reason,
        matched_intent_id = v_intent.id
    WHERE id = v_event_id;

    RETURN jsonb_build_object('ok', true, 'matched', true, 'reason', v_reason, 'intent_id', v_intent.id, 'order_code', v_intent.order_code);
  END IF;

  UPDATE public.payment_events
  SET status = 'unmatched', match_reason = 'no_pending_order_or_intent'
  WHERE id = v_event_id;

  RETURN jsonb_build_object('ok', true, 'matched', false, 'reason', 'unmatched');
END;
$$;

REVOKE ALL ON FUNCTION public.auto_verify_payment_atomic(text, text, int, text, text, text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.auto_verify_payment_atomic(text, text, int, text, text, text) TO service_role;

-- 2. Owner-only RPC for the QR screen to poll every ~2.5s
CREATE OR REPLACE FUNCTION public.check_intent_payment_status(p_intent_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid    uuid := auth.uid();
  v_intent public.checkout_intents%ROWTYPE;
  v_paid   boolean := false;
BEGIN
  IF v_uid IS NULL THEN
    RETURN jsonb_build_object('paid', false);
  END IF;

  SELECT * INTO v_intent
  FROM public.checkout_intents
  WHERE id = p_intent_id AND user_id = v_uid;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('paid', false);
  END IF;

  SELECT EXISTS (
    SELECT 1 FROM public.payment_events pe
    WHERE pe.status = 'matched'
      AND pe.matched_intent_id = p_intent_id
      AND pe.matched_order_id IS NULL
  ) INTO v_paid;

  -- Also check if order was already consumed & verified
  IF NOT v_paid AND v_intent.consumed_order_id IS NOT NULL THEN
    SELECT EXISTS (
      SELECT 1 FROM public.orders o
      WHERE o.id = v_intent.consumed_order_id
        AND o.status IN ('verified_queued', 'slot_locked', 'ordered_on_platform', 'out_for_delivery', 'delivered')
    ) INTO v_paid;
  END IF;

  RETURN jsonb_build_object('paid', v_paid, 'order_code', v_intent.order_code);
END;
$$;

REVOKE ALL ON FUNCTION public.check_intent_payment_status(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.check_intent_payment_status(uuid) TO authenticated;

-- 3. Owner-only RPC called immediately after submit_order so if the UPI alert
--    already arrived (either on the QR screen OR just before tapping "I've Paid"),
--    the order flips STRAIGHT to verified_queued / slot_locked with zero admin work!
CREATE OR REPLACE FUNCTION public.reconcile_order_payment(p_order_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid        uuid := auth.uid();
  v_order      public.orders%ROWTYPE;
  v_event_id   uuid;
  v_slot       public.delivery_slots%ROWTYPE;
  v_new_status public.order_status;
BEGIN
  IF v_uid IS NULL THEN
    RETURN jsonb_build_object('verified', false);
  END IF;

  SELECT * INTO v_order
  FROM public.orders
  WHERE id = p_order_id AND user_id = v_uid
  FOR UPDATE;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('verified', false);
  END IF;

  IF v_order.status <> 'pending_verification' THEN
    RETURN jsonb_build_object(
      'verified', v_order.status IN ('verified_queued', 'slot_locked', 'ordered_on_platform', 'out_for_delivery', 'delivered'),
      'status', v_order.status::text
    );
  END IF;

  -- Prefer event explicitly matched to this order's checkout_intent
  SELECT pe.id INTO v_event_id
  FROM public.payment_events pe
  JOIN public.checkout_intents ci ON ci.id = pe.matched_intent_id
  WHERE ci.consumed_order_id = v_order.id
    AND pe.status = 'matched'
    AND pe.matched_order_id IS NULL
    AND pe.amount_paise = v_order.total_payable_paise
  ORDER BY pe.received_at DESC
  LIMIT 1
  FOR UPDATE OF pe;

  -- Fallback: single unmatched event from last 30 min matching exact amount
  IF v_event_id IS NULL THEN
    SELECT pe.id INTO v_event_id
    FROM public.payment_events pe
    WHERE pe.status = 'unmatched'
      AND pe.matched_order_id IS NULL
      AND pe.amount_paise = v_order.total_payable_paise
      AND pe.received_at >= clock_timestamp() - interval '30 minutes'
    ORDER BY pe.received_at DESC
    LIMIT 1
    FOR UPDATE OF pe;
  END IF;

  IF v_event_id IS NULL THEN
    RETURN jsonb_build_object('verified', false, 'status', v_order.status::text);
  END IF;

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

  UPDATE public.payment_events
  SET status = 'matched',
      matched_order_id = v_order.id,
      match_reason = coalesce(match_reason, 'reconciled_on_submit')
  WHERE id = v_event_id;

  PERFORM public.recompute_slot_totals(v_order.slot_id);

  INSERT INTO public.order_audit_log (order_id, actor_id, action, from_status, to_status, metadata)
  VALUES (
    v_order.id, v_uid, 'auto_payment_reconcile', 'pending_verification', v_new_status::text,
    jsonb_build_object('event_id', v_event_id, 'amount_paise', v_order.total_payable_paise)
  );

  RETURN jsonb_build_object('verified', true, 'status', v_new_status::text);
END;
$$;

REVOKE ALL ON FUNCTION public.reconcile_order_payment(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.reconcile_order_payment(uuid) TO authenticated;
