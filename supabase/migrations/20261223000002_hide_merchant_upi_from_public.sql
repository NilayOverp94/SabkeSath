-- ============================================================================
-- Migration 005: Move Merchant UPI ID into Admin-Only `public.app_secrets`
-- Ensures guests & students browsing the app/API can NEVER read the founder's
-- personal UPI ID. It is returned ONLY inside `create_checkout_intent` when an
-- authenticated student actively initiates payment.
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.app_secrets (
  id              int PRIMARY KEY CHECK (id = 1),
  merchant_upi_id text NOT NULL,
  updated_at      timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.app_secrets ENABLE ROW LEVEL SECURITY;

-- Admin-only access; zero anon or student read
CREATE POLICY app_secrets_admin_only ON public.app_secrets
  FOR ALL TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

REVOKE ALL ON TABLE public.app_secrets FROM PUBLIC, anon;

-- Migrate existing live UPI ID without ever hardcoding it in SQL
DO $$
BEGIN
  IF EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name = 'app_settings'
      AND column_name = 'merchant_upi_id'
  ) THEN
    INSERT INTO public.app_secrets (id, merchant_upi_id)
    SELECT id, merchant_upi_id FROM public.app_settings WHERE id = 1
    ON CONFLICT (id) DO UPDATE SET merchant_upi_id = EXCLUDED.merchant_upi_id;

    ALTER TABLE public.app_settings DROP COLUMN merchant_upi_id;
  END IF;
END $$;

-- Update create_checkout_intent to read UPI ID strictly from `public.app_secrets`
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
  v_merchant_upi text;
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

  SELECT merchant_upi_id INTO v_merchant_upi FROM public.app_secrets WHERE id = 1;
  IF v_merchant_upi IS NULL OR trim(v_merchant_upi) = '' THEN
    RAISE EXCEPTION 'PAYMENT_UNAVAILABLE: Merchant UPI is not configured yet.';
  END IF;

  IF p_delivery_mode NOT IN ('room', 'gate') THEN
    RAISE EXCEPTION 'INVALID_DELIVERY_MODE: Must be room or gate.';
  END IF;

  PERFORM pg_advisory_xact_lock(hashtext(p_slot_id::text));

  SELECT * INTO v_slot FROM public.delivery_slots WHERE id = p_slot_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'SLOT_NOT_FOUND: Selected drop slot does not exist.';
  END IF;
  IF v_slot.status <> 'open' OR v_now >= v_slot.cutoff_at THEN
    RAISE EXCEPTION 'SLOT_LOCKED: Orders for % have closed.', v_slot.label;
  END IF;

  FOR v_item IN SELECT * FROM jsonb_array_elements(COALESCE(p_items, '[]'::jsonb)) LOOP
    v_qty := COALESCE((v_item->>'quantity')::int, 0);
    IF v_qty < 1 OR v_qty > 50 THEN
      RAISE EXCEPTION 'INVALID_QUANTITY: Quantity must be between 1 and 50.';
    END IF;

    SELECT * INTO v_product FROM public.products WHERE id = (v_item->>'product_id')::uuid;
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

  SELECT true, mp.waives_convenience_fee, mp.waives_room_delivery_fee
  INTO v_has_pass, v_pass_waives_conv, v_pass_waives_room
  FROM public.user_memberships um
  JOIN public.membership_plans mp ON mp.id = um.plan_id
  WHERE um.user_id = v_uid
    AND um.status = 'active'
    AND um.ends_at > v_now
  ORDER BY um.ends_at DESC
  LIMIT 1;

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
    v_merchant_upi,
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
    'merchant_upi_id', v_merchant_upi,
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
