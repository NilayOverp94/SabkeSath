-- Growth, Self-Service Order Edits, Instant OOS Swaps, and Funnel Analytics

-- 1. Referral columns on profiles
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS referral_code text UNIQUE,
  ADD COLUMN IF NOT EXISTS referred_by text;

-- 2. Suggested OOS substitute item name on order_items
ALTER TABLE public.order_items
  ADD COLUMN IF NOT EXISTS suggested_swap text;

-- 3. Funnel analytics table (write-only for authenticated/anon, read for admins)
CREATE TABLE IF NOT EXISTS public.analytics_events (
  id          uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id     uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  event_name  text NOT NULL,
  meta        jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at  timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_analytics_events_name_time
  ON public.analytics_events(event_name, created_at DESC);

ALTER TABLE public.analytics_events ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS analytics_insert_any ON public.analytics_events;
CREATE POLICY analytics_insert_any ON public.analytics_events
  FOR INSERT TO anon, authenticated
  WITH CHECK (true);

DROP POLICY IF EXISTS analytics_admin_read ON public.analytics_events;
CREATE POLICY analytics_admin_read ON public.analytics_events
  FOR SELECT TO authenticated
  USING (public.is_admin());

-- 4. Student self-cancel pending order before T-10 cutoff
CREATE OR REPLACE FUNCTION public.student_cancel_pending_order(p_order_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_order public.orders%ROWTYPE;
  v_slot  public.delivery_slots%ROWTYPE;
BEGIN
  SELECT * INTO v_order FROM public.orders WHERE id = p_order_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'ORDER_NOT_FOUND'; END IF;
  IF v_order.user_id <> auth.uid() THEN RAISE EXCEPTION 'FORBIDDEN'; END IF;
  IF v_order.status <> 'pending_verification' THEN
    RAISE EXCEPTION 'CANNOT_CANCEL_AFTER_VERIFICATION';
  END IF;

  SELECT * INTO v_slot FROM public.delivery_slots WHERE id = v_order.slot_id;
  IF now() >= v_slot.cutoff_at THEN
    RAISE EXCEPTION 'SLOT_ALREADY_LOCKED';
  END IF;

  UPDATE public.orders
  SET status = 'rejected',
      rejection_reason = 'Cancelled by student before cutoff',
      updated_at = now()
  WHERE id = p_order_id;

  PERFORM public.recompute_slot_totals(v_order.slot_id);
END;
$$;

GRANT EXECUTE ON FUNCTION public.student_cancel_pending_order(uuid) TO authenticated;

-- 5. Student edit notes / OOS preference while order is pending before cutoff
CREATE OR REPLACE FUNCTION public.student_update_pending_order(
  p_order_id uuid,
  p_notes text,
  p_oos_preference public.oos_preference
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_order public.orders%ROWTYPE;
  v_slot  public.delivery_slots%ROWTYPE;
BEGIN
  SELECT * INTO v_order FROM public.orders WHERE id = p_order_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'ORDER_NOT_FOUND'; END IF;
  IF v_order.user_id <> auth.uid() THEN RAISE EXCEPTION 'FORBIDDEN'; END IF;
  IF v_order.status <> 'pending_verification' THEN
    RAISE EXCEPTION 'CANNOT_EDIT_AFTER_VERIFICATION';
  END IF;

  SELECT * INTO v_slot FROM public.delivery_slots WHERE id = v_order.slot_id;
  IF now() >= v_slot.cutoff_at THEN
    RAISE EXCEPTION 'SLOT_ALREADY_LOCKED';
  END IF;

  UPDATE public.orders
  SET notes = NULLIF(trim(COALESCE(p_notes, '')), ''),
      oos_preference = p_oos_preference,
      updated_at = now()
  WHERE id = p_order_id;
END;
$$;

GRANT EXECUTE ON FUNCTION public.student_update_pending_order(uuid, text, public.oos_preference) TO authenticated;
