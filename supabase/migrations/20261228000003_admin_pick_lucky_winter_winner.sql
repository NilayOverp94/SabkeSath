-- ============================================================================
-- Migration: Admin-only fair random winner picker for Lucky Winter Draw
-- Project: SabkeSath (souptqudyxgjfaapjjvu)
-- ============================================================================
CREATE OR REPLACE FUNCTION public.admin_pick_lucky_winter_winner()
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_total int;
  v_winner record;
BEGIN
  IF NOT public.is_admin() THEN
    RAISE EXCEPTION 'FORBIDDEN: Admin access required.';
  END IF;

  WITH first_valid_orders AS (
    SELECT
      o.user_id,
      o.id AS order_id,
      o.order_code,
      o.created_at,
      (o.items_subtotal_paise + o.custom_budget_total_paise) AS order_value_paise,
      p.full_name,
      p.phone,
      o.delivery_block,
      o.delivery_room,
      ROW_NUMBER() OVER (PARTITION BY o.user_id ORDER BY o.created_at ASC, o.id ASC) AS user_rn
    FROM public.orders o
    JOIN public.profiles p ON p.id = o.user_id
    WHERE p.role = 'student'
      AND o.status NOT IN (
        'rejected'::public.order_status,
        'cancelled_refund_pending'::public.order_status,
        'refunded'::public.order_status,
        'oos_refunded'::public.order_status
      )
  ),
  eligible AS (
    SELECT
      ROW_NUMBER() OVER (ORDER BY created_at ASC, order_id ASC)::int AS ticket_number,
      order_code,
      full_name,
      phone,
      delivery_block || '-' || delivery_room AS room,
      order_value_paise
    FROM first_valid_orders
    WHERE user_rn = 1 AND order_value_paise >= 3000
  )
  SELECT COUNT(*)::int INTO v_total FROM eligible;

  IF v_total = 0 THEN
    RETURN jsonb_build_object('total_eligible', 0, 'winner', NULL);
  END IF;

  WITH first_valid_orders AS (
    SELECT
      o.user_id,
      o.id AS order_id,
      o.order_code,
      o.created_at,
      (o.items_subtotal_paise + o.custom_budget_total_paise) AS order_value_paise,
      p.full_name,
      p.phone,
      o.delivery_block,
      o.delivery_room,
      ROW_NUMBER() OVER (PARTITION BY o.user_id ORDER BY o.created_at ASC, o.id ASC) AS user_rn
    FROM public.orders o
    JOIN public.profiles p ON p.id = o.user_id
    WHERE p.role = 'student'
      AND o.status NOT IN (
        'rejected'::public.order_status,
        'cancelled_refund_pending'::public.order_status,
        'refunded'::public.order_status,
        'oos_refunded'::public.order_status
      )
  ),
  eligible AS (
    SELECT
      ROW_NUMBER() OVER (ORDER BY created_at ASC, order_id ASC)::int AS ticket_number,
      order_code,
      full_name,
      phone,
      delivery_block || '-' || delivery_room AS room,
      order_value_paise
    FROM first_valid_orders
    WHERE user_rn = 1 AND order_value_paise >= 3000
  )
  SELECT * INTO v_winner FROM eligible ORDER BY random() LIMIT 1;

  RETURN jsonb_build_object(
    'total_eligible', v_total,
    'drawn_at', clock_timestamp(),
    'winner', jsonb_build_object(
      'ticket_number', v_winner.ticket_number,
      'order_code', v_winner.order_code,
      'full_name', v_winner.full_name,
      'phone', v_winner.phone,
      'room', v_winner.room,
      'order_value_paise', v_winner.order_value_paise
    )
  );
END;
$$;

REVOKE ALL ON FUNCTION public.admin_pick_lucky_winter_winner() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_pick_lucky_winter_winner() TO authenticated;
