-- Optional UTR: allow submit_order without requiring a user-entered 12-digit UTR.
-- Existing UNIQUE partial index already permits multiple NULL utr_number rows.

CREATE OR REPLACE FUNCTION public.submit_order(
  p_intent_id       uuid,
  p_utr_number      text DEFAULT NULL,
  p_screenshot_path text DEFAULT NULL,
  p_oos_preference  public.oos_preference DEFAULT 'swap_similar',
  p_notes           text DEFAULT NULL,
  p_idempotency_key uuid DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_now timestamptz := clock_timestamp();
  v_clean_utr text := NULLIF(regexp_replace(COALESCE(p_utr_number, ''), '[^0-9]', '', 'g'), '');
  v_intent public.checkout_intents%ROWTYPE;
  v_slot public.delivery_slots%ROWTYPE;
  v_profile public.profiles%ROWTYPE;
  v_settings public.app_settings%ROWTYPE;
  v_existing public.orders%ROWTYPE;
  v_order_id uuid;
  v_item jsonb;
  v_custom jsonb;
  v_effective_cutoff timestamptz;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'UNAUTHENTICATED: Please sign in first.';
  END IF;

  IF p_idempotency_key IS NOT NULL THEN
    SELECT * INTO v_existing
    FROM public.orders
    WHERE idempotency_key = p_idempotency_key AND user_id = v_uid;
    IF FOUND THEN
      RETURN jsonb_build_object(
        'order_id', v_existing.id,
        'order_code', v_existing.order_code,
        'status', v_existing.status,
        'total_payable_paise', v_existing.total_payable_paise,
        'replayed', true
      );
    END IF;
  END IF;

  IF v_clean_utr IS NOT NULL AND v_clean_utr !~ '^[0-9]{12}$' THEN
    RAISE EXCEPTION 'INVALID_UTR: Leave blank or enter a 12-digit numeric UTR.';
  END IF;

  SELECT * INTO v_intent
  FROM public.checkout_intents
  WHERE id = p_intent_id AND user_id = v_uid
  FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'INTENT_NOT_FOUND: Checkout session not found.';
  END IF;

  IF v_intent.consumed_order_id IS NOT NULL THEN
    SELECT * INTO v_existing FROM public.orders WHERE id = v_intent.consumed_order_id;
    RETURN jsonb_build_object(
      'order_id', v_existing.id,
      'order_code', v_existing.order_code,
      'status', v_existing.status,
      'total_payable_paise', v_existing.total_payable_paise,
      'replayed', true
    );
  END IF;

  SELECT * INTO v_slot FROM public.delivery_slots WHERE id = v_intent.slot_id FOR SHARE;
  SELECT * INTO v_profile FROM public.profiles WHERE id = v_uid;
  SELECT * INTO v_settings FROM public.app_settings WHERE id = 1;

  v_effective_cutoff := v_slot.cutoff_at;
  IF v_slot.status <> 'open' OR v_now >= v_effective_cutoff THEN
    RAISE EXCEPTION 'SLOT_LOCKED: This slot has closed for new orders.';
  END IF;

  INSERT INTO public.orders (
    order_code, slot_id, user_id, status,
    items_subtotal_paise, custom_budget_total_paise,
    convenience_fee_paise, room_delivery_fee_paise,
    paisa_offset_paise, total_payable_paise,
    oos_preference, utr_number, payment_screenshot_path,
    delivery_block, delivery_floor, delivery_room,
    notes, idempotency_key
  )
  VALUES (
    v_intent.order_code, v_slot.id, v_uid, 'pending_verification',
    v_intent.items_subtotal_paise, v_intent.custom_budget_total_paise,
    v_intent.convenience_fee_paise, v_intent.room_delivery_fee_paise,
    v_intent.paisa_offset_paise, v_intent.total_payable_paise,
    p_oos_preference, v_clean_utr, NULLIF(trim(COALESCE(p_screenshot_path, '')), ''),
    v_profile.hostel_block, v_profile.floor_number, v_profile.room_number,
    NULLIF(trim(COALESCE(p_notes, '')), ''), p_idempotency_key
  )
  RETURNING id INTO v_order_id;

  FOR v_item IN SELECT * FROM jsonb_array_elements(v_intent.items_snapshot) LOOP
    INSERT INTO public.order_items (
      order_id, product_id, product_name_snapshot, variant_snapshot,
      category_name_snapshot, unit_price_paise_snapshot, quantity
    )
    VALUES (
      v_order_id,
      (v_item->>'product_id')::uuid,
      v_item->>'name',
      v_item->>'variant_label',
      v_item->>'category_name',
      (v_item->>'unit_price_paise')::int,
      (v_item->>'quantity')::int
    );
  END LOOP;

  FOR v_custom IN SELECT * FROM jsonb_array_elements(v_intent.custom_items_snapshot) LOOP
    INSERT INTO public.custom_item_requests (
      order_id, slot_id, user_id, item_name, brand_details,
      quantity, max_budget_paise, product_url
    )
    VALUES (
      v_order_id, v_slot.id, v_uid,
      v_custom->>'item_name',
      NULLIF(v_custom->>'brand_details', ''),
      (v_custom->>'quantity')::int,
      (v_custom->>'max_budget_paise')::int,
      NULLIF(v_custom->>'product_url', '')
    );
  END LOOP;

  UPDATE public.checkout_intents SET consumed_order_id = v_order_id WHERE id = v_intent.id;
  PERFORM public.recompute_slot_totals(v_slot.id);

  RETURN jsonb_build_object(
    'order_id', v_order_id,
    'order_code', v_intent.order_code,
    'status', 'pending_verification',
    'total_payable_paise', v_intent.total_payable_paise,
    'replayed', false
  );
END;
$$;
