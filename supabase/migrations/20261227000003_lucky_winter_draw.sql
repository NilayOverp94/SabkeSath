-- ============================================================================
-- Migration: Lucky Winter Draw status RPC (privacy-safe)
-- Project: SabkeSath (souptqudyxgjfaapjjvu)
-- ============================================================================
-- Returns ONLY the aggregate count of registered students and (if signed in)
-- the caller's own queue/ticket number. NEVER exposes other users' names,
-- phones, rooms, UUIDs, or order codes.

CREATE OR REPLACE FUNCTION public.get_lucky_winter_status()
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
  WITH first_valid_orders AS (
    SELECT
      o.user_id,
      o.id AS order_id,
      o.order_code,
      o.created_at,
      (o.items_subtotal_paise + o.custom_budget_total_paise) AS order_value_paise,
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
  eligible_entries AS (
    SELECT
      f.user_id,
      f.order_code,
      f.order_value_paise,
      ROW_NUMBER() OVER (ORDER BY f.created_at ASC, f.order_id ASC)::int AS ticket_number
    FROM first_valid_orders f
    WHERE f.user_rn = 1
      AND f.order_value_paise >= 3000
  ),
  caller_first AS (
    SELECT f.order_value_paise
    FROM first_valid_orders f
    WHERE f.user_id = (select auth.uid())
      AND f.user_rn = 1
    LIMIT 1
  ),
  caller_entry AS (
    SELECT e.ticket_number, e.order_code, e.order_value_paise
    FROM eligible_entries e
    WHERE e.user_id = (select auth.uid())
    LIMIT 1
  ),
  caller_role AS (
    SELECT (p.role = 'admin') AS is_admin
    FROM public.profiles p
    WHERE p.id = (select auth.uid())
    LIMIT 1
  )
  SELECT jsonb_build_object(
    'total_registered', (SELECT COUNT(*)::int FROM eligible_entries),
    'user_ticket_number', (SELECT ticket_number FROM caller_entry),
    'is_registered', EXISTS (SELECT 1 FROM caller_entry),
    'has_prior_order_below_min', COALESCE((SELECT order_value_paise < 3000 FROM caller_first), false),
    'is_admin_viewer', COALESCE((SELECT is_admin FROM caller_role), false),
    'qualifying_order_code', (SELECT order_code FROM caller_entry),
    'qualifying_amount_paise', (SELECT order_value_paise FROM caller_entry),
    'min_order_paise', 3000,
    'prize_rupees', 1000,
    'draw_at', '2027-01-03T14:30:00+00:00'
  );
$$;

REVOKE ALL ON FUNCTION public.get_lucky_winter_status() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_lucky_winter_status() TO anon, authenticated;
