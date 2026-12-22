-- ============================================================================
-- Migration 003: SECURITY DEFINER RPCs, Slot Lifecycle Automation, Realtime
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. SLOT GENERATION & LIFECYCLE SYNC (IST-SAFE)
-- ----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.ensure_upcoming_slots(p_days int DEFAULT 7)
RETURNS int
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_today_ist date := (now() AT TIME ZONE 'Asia/Kolkata')::date;
  v_day int;
  v_inserted int := 0;
  v_tpl record;
  v_drop_at timestamptz;
  v_cutoff_at timestamptz;
  v_opens_at timestamptz;
  v_prev_drop_at timestamptz;
  v_rows int;
BEGIN
  IF p_days < 1 OR p_days > 30 THEN
    RAISE EXCEPTION 'p_days must be between 1 and 30';
  END IF;

  FOR v_day IN 0..(p_days - 1) LOOP
    v_prev_drop_at := NULL;
    FOR v_tpl IN
      SELECT * FROM public.slot_templates
      WHERE is_active = true
      ORDER BY sort_order ASC
    LOOP
      v_drop_at := ((v_today_ist + v_day + v_tpl.day_offset) + v_tpl.drop_time_ist)
                   AT TIME ZONE 'Asia/Kolkata';
      v_cutoff_at := v_drop_at - make_interval(mins => v_tpl.cutoff_lead_mins);

      IF v_prev_drop_at IS NULL THEN
        -- First slot of the cycle (e.g. 3PM) opens at 00:00 IST that morning
        v_opens_at := ((v_today_ist + v_day)::timestamp) AT TIME ZONE 'Asia/Kolkata';
      ELSE
        -- Next slot opens right when the previous slot freezes (zero dead time)
        v_opens_at := v_prev_drop_at - make_interval(mins => v_tpl.cutoff_lead_mins);
      END IF;

      INSERT INTO public.delivery_slots (
        template_id, slot_date, code, label,
        opens_at, cutoff_at, drop_at,
        min_pool_paise, status
      )
      VALUES (
        v_tpl.id,
        v_today_ist + v_day,
        v_tpl.code,
        v_tpl.label,
        v_opens_at,
        v_cutoff_at,
        v_drop_at,
        v_tpl.default_min_pool_paise,
        CASE
          WHEN now() >= v_opens_at AND now() < v_cutoff_at THEN 'open'::public.slot_status
          WHEN now() >= v_cutoff_at THEN 'locked'::public.slot_status
          ELSE 'scheduled'::public.slot_status
        END
      )
      ON CONFLICT (template_id, slot_date) DO NOTHING;

      GET DIAGNOSTICS v_rows = ROW_COUNT;
      v_inserted := v_inserted + v_rows;
      v_prev_drop_at := v_drop_at;
    END LOOP;
  END LOOP;

  RETURN v_inserted;
END;
$$;

CREATE OR REPLACE FUNCTION public.recompute_slot_totals(p_slot_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  UPDATE public.delivery_slots s
  SET
    verified_total_paise = COALESCE((
      SELECT SUM(o.items_subtotal_paise + o.custom_budget_total_paise)::int
      FROM public.orders o
      WHERE o.slot_id = p_slot_id
        AND o.status IN ('verified_queued', 'slot_locked', 'ordered_on_platform', 'out_for_delivery', 'delivered')
    ), 0),
    pending_total_paise = COALESCE((
      SELECT SUM(o.items_subtotal_paise + o.custom_budget_total_paise)::int
      FROM public.orders o
      WHERE o.slot_id = p_slot_id
        AND o.status = 'pending_verification'
    ), 0),
    verified_order_count = (
      SELECT COUNT(*)::int
      FROM public.orders o
      WHERE o.slot_id = p_slot_id
        AND o.status IN ('verified_queued', 'slot_locked', 'ordered_on_platform', 'out_for_delivery', 'delivered')
    ),
    pending_order_count = (
      SELECT COUNT(*)::int
      FROM public.orders o
      WHERE o.slot_id = p_slot_id
        AND o.status = 'pending_verification'
    ),
    updated_at = now()
  WHERE s.id = p_slot_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.fn_sync_slot_lifecycle()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_now timestamptz := clock_timestamp();
  v_opened int := 0;
  v_locked int := 0;
  v_promoted int := 0;
  v_purged int := 0;
  v_seeded int := 0;
  v_locked_ids uuid[];
BEGIN
  -- 1. Keep at least 7 days of slots generated
  v_seeded := public.ensure_upcoming_slots(7);

  -- 2. Open scheduled slots whose window has arrived (respecting manual overrides)
  UPDATE public.delivery_slots
  SET status = 'open', updated_at = v_now
  WHERE status = 'scheduled'
    AND manual_override = false
    AND v_now >= opens_at
    AND v_now < cutoff_at;
  GET DIAGNOSTICS v_opened = ROW_COUNT;

  -- 3. Lock open slots that reached T-10 cutoff
  WITH newly_locked AS (
    UPDATE public.delivery_slots
    SET status = 'locked', updated_at = v_now
    WHERE status = 'open'
      AND manual_override = false
      AND v_now >= cutoff_at
    RETURNING id
  )
  SELECT ARRAY_AGG(id) INTO v_locked_ids FROM newly_locked;

  v_locked := COALESCE(array_length(v_locked_ids, 1), 0);

  IF v_locked > 0 THEN
    UPDATE public.orders
    SET status = 'slot_locked', updated_at = v_now
    WHERE slot_id = ANY(v_locked_ids)
      AND status = 'verified_queued';
    GET DIAGNOSTICS v_promoted = ROW_COUNT;
  END IF;

  -- 4. Purge unconsumed expired checkout intents older than 1 hour
  DELETE FROM public.checkout_intents
  WHERE consumed_order_id IS NULL
    AND expires_at < (v_now - interval '1 hour');
  GET DIAGNOSTICS v_purged = ROW_COUNT;

  RETURN jsonb_build_object(
    'seeded_slots', v_seeded,
    'opened_slots', v_opened,
    'locked_slots', v_locked,
    'promoted_orders', v_promoted,
    'purged_intents', v_purged,
    'ran_at', v_now
  );
END;
$$;

-- ----------------------------------------------------------------------------
-- 2. STUDENT CHECKOUT RPCs (ZERO CLIENT PRICE TRUST + ATOMIC CUTOFF GUARD)
-- ----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.create_checkout_intent(
  p_slot_id       uuid,
  p_items         jsonb,
  p_custom_items  jsonb DEFAULT '[]'::jsonb,
  p_delivery_mode text DEFAULT 'room'
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_now timestamptz := clock_timestamp();
  v_settings public.app_settings%ROWTYPE;
  v_slot public.delivery_slots%ROWTYPE;
  v_profile public.profiles%ROWTYPE;
  v_has_pass boolean := false;
  v_pass_waives_conv boolean := false;
  v_pass_waives_room boolean := false;

  v_item jsonb;
  v_product public.products%ROWTYPE;
  v_qty int;
  v_items_out jsonb := '[]'::jsonb;
  v_items_subtotal int := 0;

  v_custom jsonb;
  v_c_name text;
  v_c_brand text;
  v_c_qty int;
  v_c_budget int;
  v_c_url text;
  v_custom_out jsonb := '[]'::jsonb;
  v_custom_subtotal int := 0;

  v_fee_lines jsonb := '[]'::jsonb;
  v_fee_total int := 0;
  v_discount_total int := 0;
  v_base_total int;
  v_paisa_offset int := 0;
  v_final_total int;
  v_try_offset int;
  v_collision boolean;

  v_seq int;
  v_order_code text;
  v_intent_id uuid;
  v_expires_at timestamptz;
  v_upi_uri text;
  v_amount_str text;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'UNAUTHENTICATED: Please sign in first.';
  END IF;

  SELECT * INTO v_profile FROM public.profiles WHERE id = v_uid;
  IF NOT FOUND OR NOT v_profile.is_active THEN
    RAISE EXCEPTION 'PROFILE_REQUIRED: Complete your hostel profile before ordering.';
  END IF;

  SELECT * INTO v_settings FROM public.app_settings WHERE id = 1;
  IF v_settings.maintenance_mode THEN
    RAISE EXCEPTION 'MAINTENANCE: Ordering is temporarily paused.';
  END IF;

  IF p_delivery_mode NOT IN ('room', 'gate') THEN
    RAISE EXCEPTION 'INVALID_DELIVERY_MODE: Must be room or gate.';
  END IF;

  -- Serialize order sequence & paisa offset assignment per slot
  PERFORM pg_advisory_xact_lock(hashtext(p_slot_id::text));

  SELECT * INTO v_slot FROM public.delivery_slots WHERE id = p_slot_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'SLOT_NOT_FOUND: Selected drop slot does not exist.';
  END IF;
  IF v_slot.status <> 'open' OR v_now >= v_slot.cutoff_at THEN
    RAISE EXCEPTION 'SLOT_LOCKED: Orders for % have closed.', v_slot.label;
  END IF;

  -- Validate catalog items from authoritative DB prices
  FOR v_item IN SELECT * FROM jsonb_array_elements(COALESCE(p_items, '[]'::jsonb)) LOOP
    v_qty := COALESCE((v_item->>'quantity')::int, 0);
    IF v_qty < 1 OR v_qty > 50 THEN
      RAISE EXCEPTION 'INVALID_QUANTITY: Quantity must be between 1 and 50.';
    END IF;

    SELECT * INTO v_product
    FROM public.products
    WHERE id = (v_item->>'product_id')::uuid;

    IF NOT FOUND OR v_product.is_archived THEN
      RAISE EXCEPTION 'PRODUCT_UNAVAILABLE: One of your items is no longer available.';
    END IF;
    IF NOT v_product.in_stock THEN
      RAISE EXCEPTION 'OUT_OF_STOCK:% (%). Please remove it from your cart.', v_product.name, v_product.variant_label;
    END IF;

    v_items_subtotal := v_items_subtotal + (v_product.mrp_paise * v_qty);
    v_items_out := v_items_out || jsonb_build_array(jsonb_build_object(
      'product_id', v_product.id,
      'sku_code_snapshot', v_product.sku_code,
      'product_name_snapshot', v_product.name,
      'variant_label_snapshot', v_product.variant_label,
      'unit_price_paise_snapshot', v_product.mrp_paise,
      'quantity', v_qty
    ));
  END LOOP;

  -- Validate custom item requests
  FOR v_custom IN SELECT * FROM jsonb_array_elements(COALESCE(p_custom_items, '[]'::jsonb)) LOOP
    v_c_name := trim(COALESCE(v_custom->>'item_name', ''));
    v_c_brand := NULLIF(trim(COALESCE(v_custom->>'brand_details', '')), '');
    v_c_qty := COALESCE((v_custom->>'quantity')::int, 1);
    v_c_budget := COALESCE((v_custom->>'max_budget_paise')::int, 0);
    v_c_url := NULLIF(trim(COALESCE(v_custom->>'product_url', '')), '');

    IF char_length(v_c_name) < 2 OR char_length(v_c_name) > 120 THEN
      RAISE EXCEPTION 'INVALID_CUSTOM_ITEM: Name must be 2-120 characters.';
    END IF;
    IF v_c_qty < 1 OR v_c_qty > 20 THEN
      RAISE EXCEPTION 'INVALID_CUSTOM_QTY: Quantity must be 1-20.';
    END IF;
    IF v_c_budget < 100 OR v_c_budget > 500000 THEN
      RAISE EXCEPTION 'INVALID_CUSTOM_BUDGET: Max budget must be between ₹1 and ₹5000.';
    END IF;
    IF v_c_url IS NOT NULL AND v_c_url !~ '^https?://' THEN
      RAISE EXCEPTION 'INVALID_CUSTOM_URL: Product link must start with http:// or https://.';
    END IF;

    v_custom_subtotal := v_custom_subtotal + (v_c_budget * v_c_qty);
    v_custom_out := v_custom_out || jsonb_build_array(jsonb_build_object(
      'item_name', v_c_name,
      'brand_details', v_c_brand,
      'quantity', v_c_qty,
      'max_budget_paise', v_c_budget,
      'product_url', v_c_url
    ));
  END LOOP;

  IF (v_items_subtotal + v_custom_subtotal) <= 0 THEN
    RAISE EXCEPTION 'EMPTY_CART: Add at least one item or custom request.';
  END IF;

  -- Check active membership pass (future monetization hook)
  SELECT true, mp.waives_convenience_fee, mp.waives_room_delivery_fee
  INTO v_has_pass, v_pass_waives_conv, v_pass_waives_room
  FROM public.user_memberships um
  JOIN public.membership_plans mp ON mp.id = um.plan_id
  WHERE um.user_id = v_uid
    AND um.status = 'active'
    AND um.ends_at > v_now
  ORDER BY um.ends_at DESC
  LIMIT 1;

  -- Apply configurable fees (all 0 at launch = exact MRP)
  IF v_settings.convenience_fee_paise > 0 THEN
    v_fee_total := v_fee_total + v_settings.convenience_fee_paise;
    v_fee_lines := v_fee_lines || jsonb_build_array(jsonb_build_object(
      'fee_type', 'convenience', 'label', 'Handling & Pool Fee', 'amount_paise', v_settings.convenience_fee_paise
    ));
    IF COALESCE(v_has_pass, false) AND v_pass_waives_conv THEN
      v_discount_total := v_discount_total + v_settings.convenience_fee_paise;
      v_fee_lines := v_fee_lines || jsonb_build_array(jsonb_build_object(
        'fee_type', 'membership_discount', 'label', 'Pass Waiver (Handling)', 'amount_paise', -v_settings.convenience_fee_paise
      ));
    END IF;
  END IF;

  IF p_delivery_mode = 'room' AND v_settings.room_delivery_fee_paise > 0 THEN
    v_fee_total := v_fee_total + v_settings.room_delivery_fee_paise;
    v_fee_lines := v_fee_lines || jsonb_build_array(jsonb_build_object(
      'fee_type', 'room_delivery', 'label', 'Lift Room Delivery', 'amount_paise', v_settings.room_delivery_fee_paise
    ));
    IF COALESCE(v_has_pass, false) AND v_pass_waives_room THEN
      v_discount_total := v_discount_total + v_settings.room_delivery_fee_paise;
      v_fee_lines := v_fee_lines || jsonb_build_array(jsonb_build_object(
        'fee_type', 'membership_discount', 'label', 'Pass Waiver (Room Delivery)', 'amount_paise', -v_settings.room_delivery_fee_paise
      ));
    END IF;
  END IF;

  IF v_slot.code = '12AM' AND v_settings.late_night_fee_paise > 0 THEN
    v_fee_total := v_fee_total + v_settings.late_night_fee_paise;
    v_fee_lines := v_fee_lines || jsonb_build_array(jsonb_build_object(
      'fee_type', 'late_night', 'label', 'Late-Night Drop Fee', 'amount_paise', v_settings.late_night_fee_paise
    ));
  END IF;

  v_base_total := v_items_subtotal + v_custom_subtotal + v_fee_total - v_discount_total;

  -- Optional 1..9 paisa discount offset to eliminate identical-amount collisions
  IF v_settings.enable_paisa_offset AND v_base_total > 10 THEN
    FOR v_try_offset IN 1..9 LOOP
      SELECT EXISTS (
        SELECT 1 FROM public.orders o
        WHERE o.slot_id = p_slot_id
          AND o.total_payable_paise = (v_base_total - v_try_offset)
          AND o.status IN ('pending_verification', 'verified_queued', 'slot_locked')
      ) OR EXISTS (
        SELECT 1 FROM public.checkout_intents ci
        WHERE ci.slot_id = p_slot_id
          AND ci.consumed_order_id IS NULL
          AND ci.expires_at > v_now
          AND ci.total_payable_paise = (v_base_total - v_try_offset)
      ) INTO v_collision;

      IF NOT v_collision THEN
        v_paisa_offset := v_try_offset;
        v_fee_lines := v_fee_lines || jsonb_build_array(jsonb_build_object(
          'fee_type', 'paisa_offset', 'label', 'Unique Verification Discount', 'amount_paise', -v_try_offset
        ));
        EXIT;
      END IF;
    END LOOP;
  END IF;

  v_final_total := v_base_total - v_paisa_offset;

  -- Allocate atomic human-friendly order code (e.g. HD-2212-8PM-001)
  UPDATE public.delivery_slots
  SET order_seq = order_seq + 1
  WHERE id = p_slot_id
  RETURNING order_seq INTO v_seq;

  v_order_code := format(
    'SS-%s-%s-%s',
    to_char(v_slot.slot_date, 'DDMM'),
    v_slot.code,
    lpad(v_seq::text, 3, '0')
  );

  v_expires_at := LEAST(v_now + interval '15 minutes', v_slot.cutoff_at);

  INSERT INTO public.checkout_intents (
    order_code, slot_id, user_id,
    items_json, custom_items_json, fee_lines_json,
    items_subtotal_paise, custom_budget_paise,
    fee_total_paise, discount_paise, paisa_offset_paise, total_payable_paise,
    delivery_mode, expires_at
  )
  VALUES (
    v_order_code, p_slot_id, v_uid,
    v_items_out, v_custom_out, v_fee_lines,
    v_items_subtotal, v_custom_subtotal,
    v_fee_total, v_discount_total, v_paisa_offset, v_final_total,
    p_delivery_mode, v_expires_at
  )
  RETURNING id INTO v_intent_id;

  v_amount_str := to_char(v_final_total::numeric / 100.0, 'FM999999990.00');
  v_upi_uri := format(
    'upi://pay?pa=%s&pn=%s&am=%s&cu=INR&tn=%s',
    v_settings.merchant_upi_id,
    replace(v_settings.app_name, ' ', '%20'),
    v_amount_str,
    v_order_code
  );

  RETURN jsonb_build_object(
    'intent_id', v_intent_id,
    'order_code', v_order_code,
    'slot_id', p_slot_id,
    'slot_label', v_slot.label,
    'cutoff_at', v_slot.cutoff_at,
    'expires_at', v_expires_at,
    'merchant_upi_id', v_settings.merchant_upi_id,
    'app_name', v_settings.app_name,
    'require_screenshot', v_settings.require_payment_screenshot,
    'items_subtotal_paise', v_items_subtotal,
    'custom_budget_paise', v_custom_subtotal,
    'fee_total_paise', v_fee_total,
    'discount_paise', v_discount_total,
    'paisa_offset_paise', v_paisa_offset,
    'total_payable_paise', v_final_total,
    'fee_lines', v_fee_lines,
    'upi_uri', v_upi_uri
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.submit_order(
  p_intent_id       uuid,
  p_utr_number      text,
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
  v_clean_utr text := regexp_replace(COALESCE(p_utr_number, ''), '[^0-9]', '', 'g');
  v_intent public.checkout_intents%ROWTYPE;
  v_slot public.delivery_slots%ROWTYPE;
  v_profile public.profiles%ROWTYPE;
  v_settings public.app_settings%ROWTYPE;
  v_existing public.orders%ROWTYPE;
  v_order_id uuid;
  v_item jsonb;
  v_custom jsonb;
  v_fee jsonb;
  v_effective_cutoff timestamptz;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'UNAUTHENTICATED: Please sign in first.';
  END IF;

  -- Idempotency replay check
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

  IF v_clean_utr !~ '^[0-9]{12}$' THEN
    RAISE EXCEPTION 'INVALID_UTR: Enter the exact 12-digit numeric UTR/UPI Reference Number.';
  END IF;

  SELECT * INTO v_intent
  FROM public.checkout_intents
  WHERE id = p_intent_id AND user_id = v_uid
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'INTENT_NOT_FOUND: Checkout session not found. Please try again.';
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

  SELECT * INTO v_settings FROM public.app_settings WHERE id = 1;
  IF v_settings.require_payment_screenshot AND NULLIF(trim(COALESCE(p_screenshot_path, '')), '') IS NULL THEN
    RAISE EXCEPTION 'SCREENSHOT_REQUIRED: Please upload your payment screenshot before submitting.';
  END IF;

  -- Validate screenshot path belongs to caller's private folder
  IF p_screenshot_path IS NOT NULL AND trim(p_screenshot_path) <> '' THEN
    IF split_part(p_screenshot_path, '/', 1) <> v_uid::text THEN
      RAISE EXCEPTION 'INVALID_SCREENSHOT_PATH: Screenshot must be uploaded to your account folder.';
    END IF;
  END IF;

  -- CRITICAL: Row-lock slot & verify cutoff against Postgres clock_timestamp()
  SELECT * INTO v_slot
  FROM public.delivery_slots
  WHERE id = v_intent.slot_id
  FOR UPDATE;

  v_effective_cutoff := v_slot.cutoff_at + make_interval(secs => v_settings.post_cutoff_grace_seconds);

  IF v_slot.status <> 'open' AND v_settings.post_cutoff_grace_seconds = 0 THEN
    RAISE EXCEPTION 'SLOT_LOCKED: % has already locked at T-10 min.', v_slot.label;
  END IF;

  IF v_now >= v_effective_cutoff THEN
    RAISE EXCEPTION 'SLOT_LOCKED: Cutoff time for % has passed. Please place your order in the next slot.', v_slot.label;
  END IF;

  IF v_now > (v_intent.expires_at + make_interval(secs => v_settings.post_cutoff_grace_seconds)) THEN
    RAISE EXCEPTION 'INTENT_EXPIRED: Your checkout session expired. Please refresh the cart and retry.';
  END IF;

  SELECT * INTO v_profile FROM public.profiles WHERE id = v_uid;

  BEGIN
    INSERT INTO public.orders (
      order_code, slot_id, user_id, status, oos_preference, delivery_mode,
      items_subtotal_paise, custom_budget_total_paise,
      fee_total_paise, discount_paise, paisa_offset_paise, total_payable_paise,
      refund_upi_id, utr_number, payment_screenshot_path,
      delivery_block, delivery_floor, delivery_room,
      notes, idempotency_key
    )
    VALUES (
      v_intent.order_code, v_intent.slot_id, v_uid, 'pending_verification',
      p_oos_preference, v_intent.delivery_mode,
      v_intent.items_subtotal_paise, v_intent.custom_budget_paise,
      v_intent.fee_total_paise, v_intent.discount_paise,
      v_intent.paisa_offset_paise, v_intent.total_payable_paise,
      v_profile.default_upi_id, v_clean_utr, NULLIF(trim(COALESCE(p_screenshot_path, '')), ''),
      v_profile.hostel_block, v_profile.floor_number, v_profile.room_number,
      NULLIF(trim(COALESCE(p_notes, '')), ''), p_idempotency_key
    )
    RETURNING id INTO v_order_id;
  EXCEPTION
    WHEN unique_violation THEN
      RAISE EXCEPTION 'DUPLICATE_UTR: This 12-digit UTR has already been submitted. If you made a mistake, contact the hostel admin.';
  END;

  -- Materialize immutable catalog snapshots
  FOR v_item IN SELECT * FROM jsonb_array_elements(v_intent.items_json) LOOP
    INSERT INTO public.order_items (
      order_id, product_id, sku_code_snapshot,
      product_name_snapshot, variant_label_snapshot,
      unit_price_paise_snapshot, quantity
    )
    VALUES (
      v_order_id,
      (v_item->>'product_id')::uuid,
      v_item->>'sku_code_snapshot',
      v_item->>'product_name_snapshot',
      v_item->>'variant_label_snapshot',
      (v_item->>'unit_price_paise_snapshot')::int,
      (v_item->>'quantity')::int
    );
  END LOOP;

  -- Materialize custom item requests
  FOR v_custom IN SELECT * FROM jsonb_array_elements(v_intent.custom_items_json) LOOP
    INSERT INTO public.custom_item_requests (
      order_id, slot_id, item_name, brand_details,
      quantity, max_budget_paise, product_url
    )
    VALUES (
      v_order_id, v_intent.slot_id,
      v_custom->>'item_name',
      NULLIF(v_custom->>'brand_details', ''),
      (v_custom->>'quantity')::int,
      (v_custom->>'max_budget_paise')::int,
      NULLIF(v_custom->>'product_url', '')
    );
  END LOOP;

  -- Materialize fee lines ledger
  FOR v_fee IN SELECT * FROM jsonb_array_elements(v_intent.fee_lines_json) LOOP
    INSERT INTO public.order_fee_lines (order_id, fee_type, label, amount_paise)
    VALUES (
      v_order_id,
      (v_fee->>'fee_type')::public.fee_type,
      v_fee->>'label',
      (v_fee->>'amount_paise')::int
    );
  END LOOP;

  UPDATE public.checkout_intents
  SET consumed_order_id = v_order_id
  WHERE id = v_intent.id;

  INSERT INTO public.order_audit_log (order_id, actor_id, action, from_status, to_status, metadata)
  VALUES (
    v_order_id, v_uid, 'order_submitted', NULL, 'pending_verification',
    jsonb_build_object('slot_id', v_intent.slot_id, 'order_code', v_intent.order_code)
  );

  PERFORM public.recompute_slot_totals(v_intent.slot_id);

  RETURN jsonb_build_object(
    'order_id', v_order_id,
    'order_code', v_intent.order_code,
    'status', 'pending_verification',
    'total_payable_paise', v_intent.total_payable_paise,
    'replayed', false
  );
END;
$$;

-- ----------------------------------------------------------------------------
-- 3. ADMIN COMMAND CENTER RPCs
-- ----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.admin_verify_order(
  p_order_id         uuid,
  p_approve          boolean,
  p_rejection_reason text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_admin uuid := auth.uid();
  v_order public.orders%ROWTYPE;
  v_slot public.delivery_slots%ROWTYPE;
  v_new_status public.order_status;
BEGIN
  IF NOT public.is_admin() THEN
    RAISE EXCEPTION 'FORBIDDEN: Admin access required.';
  END IF;

  SELECT * INTO v_order FROM public.orders WHERE id = p_order_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'ORDER_NOT_FOUND';
  END IF;

  -- Idempotent guard against double-taps
  IF v_order.status <> 'pending_verification' THEN
    RETURN jsonb_build_object('order_id', v_order.id, 'status', v_order.status, 'changed', false);
  END IF;

  SELECT * INTO v_slot FROM public.delivery_slots WHERE id = v_order.slot_id;

  IF p_approve THEN
    v_new_status := CASE
      WHEN v_slot.status = 'open' THEN 'verified_queued'::public.order_status
      ELSE 'slot_locked'::public.order_status
    END;

    UPDATE public.orders
    SET status = v_new_status,
        verified_by = v_admin,
        verified_at = now(),
        rejection_reason = NULL
    WHERE id = p_order_id;
  ELSE
    v_new_status := 'rejected'::public.order_status;
    UPDATE public.orders
    SET status = v_new_status,
        verified_by = v_admin,
        verified_at = now(),
        rejection_reason = COALESCE(NULLIF(trim(p_rejection_reason), ''), 'Payment could not be verified')
    WHERE id = p_order_id;
  END IF;

  INSERT INTO public.order_audit_log (order_id, actor_id, action, from_status, to_status, metadata)
  VALUES (
    p_order_id, v_admin,
    CASE WHEN p_approve THEN 'payment_approved' ELSE 'payment_rejected' END,
    v_order.status::text, v_new_status::text,
    jsonb_build_object('reason', p_rejection_reason)
  );

  PERFORM public.recompute_slot_totals(v_order.slot_id);

  RETURN jsonb_build_object('order_id', p_order_id, 'status', v_new_status, 'changed', true);
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_release_mistyped_utr(
  p_rejected_order_id uuid,
  p_reason            text DEFAULT 'Mistyped UTR released by admin'
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_admin uuid := auth.uid();
  v_order public.orders%ROWTYPE;
  v_old_utr text;
BEGIN
  IF NOT public.is_admin() THEN
    RAISE EXCEPTION 'FORBIDDEN: Admin access required.';
  END IF;

  SELECT * INTO v_order FROM public.orders WHERE id = p_rejected_order_id FOR UPDATE;
  IF NOT FOUND OR v_order.status <> 'rejected' THEN
    RAISE EXCEPTION 'INVALID_STATE: Only rejected orders can have their UTR released.';
  END IF;

  v_old_utr := v_order.utr_number;
  UPDATE public.orders SET utr_number = NULL WHERE id = p_rejected_order_id;

  INSERT INTO public.order_audit_log (order_id, actor_id, action, from_status, to_status, metadata)
  VALUES (
    p_rejected_order_id, v_admin, 'utr_released',
    v_order.status::text, v_order.status::text,
    jsonb_build_object('released_utr', v_old_utr, 'reason', p_reason)
  );

  RETURN jsonb_build_object('order_id', p_rejected_order_id, 'released_utr', v_old_utr);
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_update_slot_status(
  p_slot_id             uuid,
  p_new_status          public.slot_status,
  p_manual_override     boolean DEFAULT true,
  p_extend_cutoff_mins  int DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_admin uuid := auth.uid();
  v_slot public.delivery_slots%ROWTYPE;
  v_promoted int := 0;
  v_new_cutoff timestamptz;
BEGIN
  IF NOT public.is_admin() THEN
    RAISE EXCEPTION 'FORBIDDEN: Admin access required.';
  END IF;

  SELECT * INTO v_slot FROM public.delivery_slots WHERE id = p_slot_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'SLOT_NOT_FOUND'; END IF;

  v_new_cutoff := CASE
    WHEN p_extend_cutoff_mins IS NOT NULL AND p_extend_cutoff_mins > 0
      THEN GREATEST(v_slot.cutoff_at, now()) + make_interval(mins => p_extend_cutoff_mins)
    ELSE v_slot.cutoff_at
  END;

  UPDATE public.delivery_slots
  SET status = p_new_status,
      manual_override = p_manual_override,
      cutoff_at = v_new_cutoff,
      drop_at = CASE WHEN v_new_cutoff >= drop_at THEN v_new_cutoff + interval '10 minutes' ELSE drop_at END,
      updated_at = now()
  WHERE id = p_slot_id;

  IF p_new_status = 'locked' THEN
    UPDATE public.orders SET status = 'slot_locked'
    WHERE slot_id = p_slot_id AND status = 'verified_queued';
    GET DIAGNOSTICS v_promoted = ROW_COUNT;
  ELSIF p_new_status = 'ordered' THEN
    UPDATE public.orders SET status = 'ordered_on_platform'
    WHERE slot_id = p_slot_id AND status IN ('verified_queued', 'slot_locked');
    GET DIAGNOSTICS v_promoted = ROW_COUNT;
  ELSIF p_new_status = 'delivering' THEN
    UPDATE public.orders SET status = 'out_for_delivery'
    WHERE slot_id = p_slot_id AND status IN ('ordered_on_platform', 'slot_locked', 'verified_queued');
    GET DIAGNOSTICS v_promoted = ROW_COUNT;
  END IF;

  PERFORM public.recompute_slot_totals(p_slot_id);

  RETURN jsonb_build_object(
    'slot_id', p_slot_id,
    'status', p_new_status,
    'cutoff_at', v_new_cutoff,
    'orders_updated', v_promoted
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_mark_order_delivered(p_order_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_admin uuid := auth.uid();
  v_order public.orders%ROWTYPE;
BEGIN
  IF NOT public.is_admin() THEN RAISE EXCEPTION 'FORBIDDEN'; END IF;

  SELECT * INTO v_order FROM public.orders WHERE id = p_order_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'ORDER_NOT_FOUND'; END IF;

  IF v_order.status = 'delivered' THEN
    RETURN jsonb_build_object('order_id', p_order_id, 'status', 'delivered', 'changed', false);
  END IF;

  UPDATE public.orders
  SET status = 'delivered', delivered_at = now()
  WHERE id = p_order_id;

  UPDATE public.order_items
  SET item_status = 'fulfilled'
  WHERE order_id = p_order_id AND item_status = 'pending';

  UPDATE public.custom_item_requests
  SET item_status = 'fulfilled'
  WHERE order_id = p_order_id AND item_status = 'pending';

  INSERT INTO public.order_audit_log (order_id, actor_id, action, from_status, to_status)
  VALUES (p_order_id, v_admin, 'order_delivered', v_order.status::text, 'delivered');

  PERFORM public.recompute_slot_totals(v_order.slot_id);

  RETURN jsonb_build_object('order_id', p_order_id, 'status', 'delivered', 'changed', true);
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_mark_item_oos(
  p_item_type text,      -- 'catalog' or 'custom'
  p_item_id   uuid,
  p_action    text       -- 'swap' or 'refund'
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_admin uuid := auth.uid();
  v_order_id uuid;
  v_refund_delta int := 0;
  v_new_item_status public.order_item_status;
BEGIN
  IF NOT public.is_admin() THEN RAISE EXCEPTION 'FORBIDDEN'; END IF;
  IF p_action NOT IN ('swap', 'refund') THEN RAISE EXCEPTION 'INVALID_ACTION'; END IF;

  v_new_item_status := CASE
    WHEN p_action = 'swap' THEN 'oos_swapped'::public.order_item_status
    ELSE 'oos_refund_pending'::public.order_item_status
  END;

  IF p_item_type = 'catalog' THEN
    SELECT order_id, CASE WHEN p_action = 'refund' THEN line_total_paise ELSE 0 END
    INTO v_order_id, v_refund_delta
    FROM public.order_items
    WHERE id = p_item_id AND item_status = 'pending'
    FOR UPDATE;

    IF NOT FOUND THEN RAISE EXCEPTION 'ITEM_NOT_PENDING'; END IF;
    UPDATE public.order_items SET item_status = v_new_item_status WHERE id = p_item_id;
  ELSIF p_item_type = 'custom' THEN
    SELECT order_id, CASE WHEN p_action = 'refund' THEN (max_budget_paise * quantity) ELSE 0 END
    INTO v_order_id, v_refund_delta
    FROM public.custom_item_requests
    WHERE id = p_item_id AND item_status = 'pending'
    FOR UPDATE;

    IF NOT FOUND THEN RAISE EXCEPTION 'ITEM_NOT_PENDING'; END IF;
    UPDATE public.custom_item_requests SET item_status = v_new_item_status WHERE id = p_item_id;
  ELSE
    RAISE EXCEPTION 'INVALID_ITEM_TYPE';
  END IF;

  IF v_refund_delta > 0 THEN
    UPDATE public.orders
    SET refund_due_paise = refund_due_paise + v_refund_delta
    WHERE id = v_order_id;
  END IF;

  INSERT INTO public.order_audit_log (order_id, actor_id, action, metadata)
  VALUES (
    v_order_id, v_admin, 'item_marked_oos',
    jsonb_build_object('item_type', p_item_type, 'item_id', p_item_id, 'action', p_action, 'refund_delta_paise', v_refund_delta)
  );

  RETURN jsonb_build_object('order_id', v_order_id, 'item_status', v_new_item_status, 'refund_added_paise', v_refund_delta);
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_record_refund(
  p_order_id         uuid,
  p_refund_reference text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_admin uuid := auth.uid();
  v_order public.orders%ROWTYPE;
BEGIN
  IF NOT public.is_admin() THEN RAISE EXCEPTION 'FORBIDDEN'; END IF;

  SELECT * INTO v_order FROM public.orders WHERE id = p_order_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'ORDER_NOT_FOUND'; END IF;

  UPDATE public.order_items SET item_status = 'oos_refunded'
  WHERE order_id = p_order_id AND item_status = 'oos_refund_pending';

  UPDATE public.custom_item_requests SET item_status = 'oos_refunded'
  WHERE order_id = p_order_id AND item_status = 'oos_refund_pending';

  UPDATE public.orders
  SET refund_reference = trim(p_refund_reference),
      status = CASE
        WHEN status = 'cancelled_refund_pending' THEN 'refunded'::public.order_status
        ELSE 'oos_refunded'::public.order_status
      END
  WHERE id = p_order_id;

  INSERT INTO public.order_audit_log (order_id, actor_id, action, from_status, to_status, metadata)
  VALUES (p_order_id, v_admin, 'refund_recorded', v_order.status::text, 'refunded',
          jsonb_build_object('refund_reference', p_refund_reference, 'amount_paise', v_order.refund_due_paise));

  RETURN jsonb_build_object('order_id', p_order_id, 'refund_reference', p_refund_reference);
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_rollover_slot(
  p_from_slot_id    uuid,
  p_to_slot_id      uuid,
  p_include_pending boolean DEFAULT false
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_admin uuid := auth.uid();
  v_pending_cnt int;
  v_moved_ids uuid[];
  v_moved int := 0;
  v_dest public.delivery_slots%ROWTYPE;
BEGIN
  IF NOT public.is_admin() THEN RAISE EXCEPTION 'FORBIDDEN'; END IF;
  IF p_from_slot_id = p_to_slot_id THEN RAISE EXCEPTION 'INVALID_TARGET_SLOT'; END IF;

  SELECT * INTO v_dest FROM public.delivery_slots WHERE id = p_to_slot_id FOR UPDATE;
  IF NOT FOUND OR v_dest.status NOT IN ('scheduled', 'open') THEN
    RAISE EXCEPTION 'TARGET_SLOT_CLOSED: Choose an upcoming open or scheduled slot.';
  END IF;

  SELECT COUNT(*)::int INTO v_pending_cnt
  FROM public.orders
  WHERE slot_id = p_from_slot_id AND status = 'pending_verification';

  IF v_pending_cnt > 0 AND NOT p_include_pending THEN
    RAISE EXCEPTION 'PENDING_ORDERS_REMAIN: Verify or reject % pending orders before rolling over.', v_pending_cnt;
  END IF;

  WITH moved AS (
    UPDATE public.orders
    SET original_slot_id = COALESCE(original_slot_id, slot_id),
        slot_id = p_to_slot_id,
        status = CASE
          WHEN status = 'pending_verification' THEN 'pending_verification'::public.order_status
          ELSE 'verified_queued'::public.order_status
        END,
        updated_at = now()
    WHERE slot_id = p_from_slot_id
      AND (
        status IN ('verified_queued', 'slot_locked')
        OR (p_include_pending AND status = 'pending_verification')
      )
    RETURNING id
  )
  SELECT COALESCE(ARRAY_AGG(id), ARRAY[]::uuid[]), COUNT(*)::int
  INTO v_moved_ids, v_moved
  FROM moved;

  IF v_moved > 0 THEN
    UPDATE public.custom_item_requests
    SET slot_id = p_to_slot_id
    WHERE order_id = ANY(v_moved_ids);
  END IF;

  UPDATE public.delivery_slots
  SET status = 'completed', manual_override = true, updated_at = now()
  WHERE id = p_from_slot_id;

  PERFORM public.recompute_slot_totals(p_from_slot_id);
  PERFORM public.recompute_slot_totals(p_to_slot_id);

  INSERT INTO public.order_audit_log (actor_id, action, metadata)
  VALUES (v_admin, 'slot_rolled_over',
          jsonb_build_object('from_slot', p_from_slot_id, 'to_slot', p_to_slot_id, 'orders_moved', v_moved));

  RETURN jsonb_build_object('from_slot_id', p_from_slot_id, 'to_slot_id', p_to_slot_id, 'orders_moved', v_moved);
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_cancel_slot_for_refund(
  p_slot_id uuid,
  p_reason  text DEFAULT 'Minimum pool target not reached'
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_admin uuid := auth.uid();
  v_count int := 0;
BEGIN
  IF NOT public.is_admin() THEN RAISE EXCEPTION 'FORBIDDEN'; END IF;

  UPDATE public.orders
  SET status = 'cancelled_refund_pending',
      refund_due_paise = total_payable_paise,
      rejection_reason = p_reason
  WHERE slot_id = p_slot_id
    AND status IN ('verified_queued', 'slot_locked');
  GET DIAGNOSTICS v_count = ROW_COUNT;

  UPDATE public.delivery_slots
  SET status = 'cancelled', manual_override = true, updated_at = now()
  WHERE id = p_slot_id;

  PERFORM public.recompute_slot_totals(p_slot_id);

  INSERT INTO public.order_audit_log (actor_id, action, metadata)
  VALUES (v_admin, 'slot_cancelled_for_refund',
          jsonb_build_object('slot_id', p_slot_id, 'reason', p_reason, 'orders_flagged', v_count));

  RETURN jsonb_build_object('slot_id', p_slot_id, 'orders_flagged_for_refund', v_count);
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_toggle_buy_checklist(
  p_slot_id    uuid,
  p_product_id uuid,
  p_is_checked boolean
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NOT public.is_admin() THEN RAISE EXCEPTION 'FORBIDDEN'; END IF;

  INSERT INTO public.admin_buy_checklist (slot_id, product_id, is_checked, checked_by, checked_at)
  VALUES (p_slot_id, p_product_id, p_is_checked, auth.uid(), CASE WHEN p_is_checked THEN now() ELSE NULL END)
  ON CONFLICT (slot_id, product_id) DO UPDATE SET
    is_checked = EXCLUDED.is_checked,
    checked_by = EXCLUDED.checked_by,
    checked_at = EXCLUDED.checked_at;

  RETURN jsonb_build_object('slot_id', p_slot_id, 'product_id', p_product_id, 'is_checked', p_is_checked);
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_get_master_buy_list(p_slot_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_catalog jsonb;
  v_custom jsonb;
BEGIN
  IF NOT public.is_admin() THEN RAISE EXCEPTION 'FORBIDDEN'; END IF;

  SELECT COALESCE(jsonb_agg(row_to_json(t)), '[]'::jsonb) INTO v_catalog
  FROM (
    SELECT
      oi.product_id,
      oi.sku_code_snapshot AS sku_code,
      oi.product_name_snapshot AS product_name,
      oi.variant_label_snapshot AS variant_label,
      c.name AS category_name,
      oi.unit_price_paise_snapshot AS unit_price_paise,
      SUM(oi.quantity)::int AS total_qty,
      SUM(oi.line_total_paise)::int AS total_mrp_paise,
      COUNT(DISTINCT oi.order_id)::int AS order_count,
      COALESCE(bc.is_checked, false) AS is_checked,
      p.image_path,
      pm.platform_source,
      pm.platform_url
    FROM public.order_items oi
    JOIN public.orders o ON o.id = oi.order_id
    JOIN public.products p ON p.id = oi.product_id
    JOIN public.categories c ON c.id = p.category_id
    LEFT JOIN public.product_admin_meta pm ON pm.product_id = p.id
    LEFT JOIN public.admin_buy_checklist bc ON bc.slot_id = p_slot_id AND bc.product_id = oi.product_id
    WHERE o.slot_id = p_slot_id
      AND o.status IN ('verified_queued', 'slot_locked', 'ordered_on_platform', 'out_for_delivery')
      AND oi.item_status IN ('pending', 'oos_swapped')
    GROUP BY oi.product_id, oi.sku_code_snapshot, oi.product_name_snapshot,
             oi.variant_label_snapshot, c.name, c.sort_order,
             oi.unit_price_paise_snapshot, bc.is_checked, p.image_path,
             pm.platform_source, pm.platform_url
    ORDER BY c.sort_order ASC, oi.product_name_snapshot ASC
  ) t;

  SELECT COALESCE(jsonb_agg(row_to_json(c_req)), '[]'::jsonb) INTO v_custom
  FROM (
    SELECT
      cr.id,
      cr.order_id,
      o.order_code,
      pr.full_name AS student_name,
      o.delivery_block || '-' || o.delivery_room AS room,
      cr.item_name,
      cr.brand_details,
      cr.quantity,
      cr.max_budget_paise,
      cr.product_url,
      cr.admin_checked,
      cr.item_status
    FROM public.custom_item_requests cr
    JOIN public.orders o ON o.id = cr.order_id
    JOIN public.profiles pr ON pr.id = o.user_id
    WHERE cr.slot_id = p_slot_id
      AND o.status IN ('verified_queued', 'slot_locked', 'ordered_on_platform', 'out_for_delivery')
    ORDER BY cr.created_at ASC
  ) c_req;

  RETURN jsonb_build_object('catalog_items', v_catalog, 'custom_items', v_custom);
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_get_lift_delivery_list(p_slot_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NOT public.is_admin() THEN RAISE EXCEPTION 'FORBIDDEN'; END IF;

  RETURN COALESCE((
    SELECT jsonb_agg(row_to_json(r))
    FROM (
      SELECT
        o.id AS order_id,
        o.order_code,
        o.status,
        o.oos_preference,
        o.delivery_mode,
        o.delivery_block,
        o.delivery_floor,
        o.delivery_room,
        o.total_payable_paise,
        o.refund_due_paise,
        o.notes,
        p.full_name AS student_name,
        p.phone AS student_phone,
        COALESCE((
          SELECT jsonb_agg(jsonb_build_object(
            'id', oi.id,
            'type', 'catalog',
            'name', oi.product_name_snapshot || ' (' || oi.variant_label_snapshot || ')',
            'quantity', oi.quantity,
            'amount_paise', oi.line_total_paise,
            'item_status', oi.item_status
          ) ORDER BY oi.product_name_snapshot)
          FROM public.order_items oi WHERE oi.order_id = o.id
        ), '[]'::jsonb) AS catalog_items,
        COALESCE((
          SELECT jsonb_agg(jsonb_build_object(
            'id', cr.id,
            'type', 'custom',
            'name', cr.item_name || COALESCE(' - ' || cr.brand_details, ''),
            'quantity', cr.quantity,
            'amount_paise', cr.max_budget_paise * cr.quantity,
            'item_status', cr.item_status
          ) ORDER BY cr.created_at)
          FROM public.custom_item_requests cr WHERE cr.order_id = o.id
        ), '[]'::jsonb) AS custom_items
      FROM public.orders o
      JOIN public.profiles p ON p.id = o.user_id
      WHERE o.slot_id = p_slot_id
        AND o.status IN ('verified_queued', 'slot_locked', 'ordered_on_platform', 'out_for_delivery', 'delivered')
      ORDER BY
        o.delivery_block ASC,
        o.delivery_floor ASC,
        NULLIF(regexp_replace(o.delivery_room, '[^0-9]', '', 'g'), '')::int NULLS LAST,
        o.delivery_room ASC
    ) r
  ), '[]'::jsonb);
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_bulk_upsert_products(p_rows jsonb)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_row jsonb;
  v_cat_id uuid;
  v_prod_id uuid;
  v_count int := 0;
BEGIN
  IF NOT public.is_admin() THEN RAISE EXCEPTION 'FORBIDDEN'; END IF;

  FOR v_row IN SELECT * FROM jsonb_array_elements(p_rows) LOOP
    SELECT id INTO v_cat_id
    FROM public.categories
    WHERE slug = lower(trim(v_row->>'category_slug'))
       OR lower(name) = lower(trim(v_row->>'category_slug'));

    IF v_cat_id IS NULL THEN
      RAISE EXCEPTION 'UNKNOWN_CATEGORY: %', v_row->>'category_slug';
    END IF;

    INSERT INTO public.products (
      sku_code, category_id, name, variant_label, brand,
      mrp_paise, image_path, in_stock, sort_order
    )
    VALUES (
      upper(trim(v_row->>'sku_code')),
      v_cat_id,
      trim(v_row->>'name'),
      trim(v_row->>'variant_label'),
      NULLIF(trim(COALESCE(v_row->>'brand', '')), ''),
      ((v_row->>'mrp_rupees')::numeric * 100)::int,
      NULLIF(trim(COALESCE(v_row->>'image_path', '')), ''),
      COALESCE((v_row->>'in_stock')::boolean, true),
      COALESCE((v_row->>'sort_order')::int, 0)
    )
    ON CONFLICT (sku_code) DO UPDATE SET
      category_id   = EXCLUDED.category_id,
      name          = EXCLUDED.name,
      variant_label = EXCLUDED.variant_label,
      brand         = EXCLUDED.brand,
      mrp_paise     = EXCLUDED.mrp_paise,
      image_path    = COALESCE(EXCLUDED.image_path, public.products.image_path),
      in_stock      = EXCLUDED.in_stock,
      sort_order    = EXCLUDED.sort_order,
      updated_at    = now()
    RETURNING id INTO v_prod_id;

    IF v_row ? 'cost_estimate_rupees' AND NULLIF(trim(COALESCE(v_row->>'cost_estimate_rupees', '')), '') IS NOT NULL THEN
      INSERT INTO public.product_admin_meta (product_id, cost_estimate_paise, platform_source)
      VALUES (
        v_prod_id,
        ((v_row->>'cost_estimate_rupees')::numeric * 100)::int,
        NULLIF(trim(COALESCE(v_row->>'platform_source', '')), '')
      )
      ON CONFLICT (product_id) DO UPDATE SET
        cost_estimate_paise = EXCLUDED.cost_estimate_paise,
        platform_source = COALESCE(EXCLUDED.platform_source, public.product_admin_meta.platform_source);
    END IF;

    v_count := v_count + 1;
  END LOOP;

  RETURN jsonb_build_object('upserted', v_count);
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_get_export_rows(
  p_date_from date DEFAULT NULL,
  p_date_to   date DEFAULT NULL,
  p_slot_id   uuid DEFAULT NULL
)
RETURNS TABLE (
  order_code        text,
  slot_date         date,
  slot_label        text,
  status            text,
  student_name      text,
  phone             text,
  block             text,
  floor_number      int,
  room_number       text,
  oos_preference    text,
  utr_number        text,
  items_summary     text,
  custom_summary    text,
  subtotal_rupees   numeric,
  fees_rupees       numeric,
  discount_rupees   numeric,
  total_rupees      numeric,
  refund_due_rupees numeric,
  created_at_ist    text
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT
    o.order_code,
    s.slot_date,
    s.label,
    o.status::text,
    p.full_name,
    p.phone,
    o.delivery_block,
    o.delivery_floor,
    o.delivery_room,
    o.oos_preference::text,
    COALESCE(o.utr_number, ''),
    COALESCE((
      SELECT string_agg(oi.quantity || 'x ' || oi.product_name_snapshot || ' ' || oi.variant_label_snapshot, ' | ')
      FROM public.order_items oi WHERE oi.order_id = o.id
    ), ''),
    COALESCE((
      SELECT string_agg(cr.quantity || 'x ' || cr.item_name, ' | ')
      FROM public.custom_item_requests cr WHERE cr.order_id = o.id
    ), ''),
    round((o.items_subtotal_paise + o.custom_budget_total_paise)::numeric / 100.0, 2),
    round(o.fee_total_paise::numeric / 100.0, 2),
    round((o.discount_paise + o.paisa_offset_paise)::numeric / 100.0, 2),
    round(o.total_payable_paise::numeric / 100.0, 2),
    round(o.refund_due_paise::numeric / 100.0, 2),
    to_char(o.created_at AT TIME ZONE 'Asia/Kolkata', 'YYYY-MM-DD HH24:MI:SS')
  FROM public.orders o
  JOIN public.delivery_slots s ON s.id = o.slot_id
  JOIN public.profiles p ON p.id = o.user_id
  WHERE public.is_admin()
    AND (p_slot_id IS NULL OR o.slot_id = p_slot_id)
    AND (p_date_from IS NULL OR s.slot_date >= p_date_from)
    AND (p_date_to IS NULL OR s.slot_date <= p_date_to)
  ORDER BY s.slot_date DESC, s.drop_at DESC, o.created_at ASC;
$$;

-- ----------------------------------------------------------------------------
-- 4. LOCK DOWN RPC EXECUTE PERMISSIONS
-- ----------------------------------------------------------------------------

REVOKE ALL ON FUNCTION public.fn_sync_slot_lifecycle() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.recompute_slot_totals(uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.ensure_upcoming_slots(int) FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION public.create_checkout_intent(uuid, jsonb, jsonb, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.submit_order(uuid, text, text, public.oos_preference, text, uuid) TO authenticated;

GRANT EXECUTE ON FUNCTION public.admin_verify_order(uuid, boolean, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_release_mistyped_utr(uuid, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_update_slot_status(uuid, public.slot_status, boolean, int) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_mark_order_delivered(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_mark_item_oos(text, uuid, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_record_refund(uuid, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_rollover_slot(uuid, uuid, boolean) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_cancel_slot_for_refund(uuid, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_toggle_buy_checklist(uuid, uuid, boolean) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_get_master_buy_list(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_get_lift_delivery_list(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_bulk_upsert_products(jsonb) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_get_export_rows(date, date, uuid) TO authenticated;

-- ----------------------------------------------------------------------------
-- 5. REALTIME PUBLICATION & pg_cron SCHEDULES
-- ----------------------------------------------------------------------------

DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_publication WHERE pubname = 'supabase_realtime') THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.delivery_slots;
    ALTER PUBLICATION supabase_realtime ADD TABLE public.orders;
  END IF;
EXCEPTION
  WHEN duplicate_object THEN NULL;
END $$;

-- Schedule 1-minute slot lifecycle sync if pg_cron extension is available
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_available_extensions WHERE name = 'pg_cron') THEN
    CREATE EXTENSION IF NOT EXISTS pg_cron;
    IF EXISTS (SELECT 1 FROM cron.job WHERE jobname = 'sabkesath-slot-lifecycle') THEN
      PERFORM cron.unschedule('sabkesath-slot-lifecycle');
    END IF;
    PERFORM cron.schedule(
      'sabkesath-slot-lifecycle',
      '* * * * *',
      $job$SELECT public.fn_sync_slot_lifecycle();$job$
    );
  END IF;
END $$;
