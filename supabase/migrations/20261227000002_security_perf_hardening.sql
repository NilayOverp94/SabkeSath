-- ============================================================================
-- Migration: Comprehensive Security, Performance, Cron & Hygiene Hardening
-- Project: SabkeSath (souptqudyxgjfaapjjvu)
-- ============================================================================

-- 1. Pin immutable search_path on trigger helper (lint 0011)
ALTER FUNCTION public.set_updated_at() SET search_path = public;

-- 2. Revoke EXECUTE from PUBLIC & anon on all non-public SECURITY DEFINER RPCs
--    (lint 0028). Leaves get_trending_products() callable by anon for guest Home.
REVOKE EXECUTE ON FUNCTION public.admin_apply_day_preset(date, text) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.admin_bulk_upsert_products(jsonb) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.admin_cancel_slot_for_refund(uuid, text) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.admin_get_export_rows(date, date, uuid) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.admin_get_lift_delivery_list(uuid) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.admin_get_master_buy_list(uuid) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.admin_mark_item_oos(text, uuid, text) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.admin_mark_order_delivered(uuid) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.admin_record_refund(uuid, text) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.admin_release_mistyped_utr(uuid, text) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.admin_rollover_slot(uuid, uuid, boolean) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.admin_set_whatsapp_verified(uuid, boolean) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.admin_toggle_buy_checklist(uuid, uuid, boolean) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.admin_update_slot_status(uuid, public.slot_status, boolean, integer) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.admin_verify_order(uuid, boolean, text) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.create_checkout_intent(uuid, jsonb, jsonb, text) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.student_cancel_pending_order(uuid) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.student_update_pending_order(uuid, text, public.oos_preference) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.submit_order(uuid, text, text, public.oos_preference, text, uuid) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.is_admin() FROM PUBLIC, anon;

-- Trigger functions must never be directly RPC-callable
REVOKE EXECUTE ON FUNCTION public.guard_profile_privileged_cols() FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.set_updated_at() FROM PUBLIC, anon, authenticated;

-- 3. Fix all 11 auth_rls_initplan warnings (lint 0003) using (select auth.uid())
DROP POLICY IF EXISTS profiles_select_own_or_admin ON public.profiles;
CREATE POLICY profiles_select_own_or_admin ON public.profiles
  FOR SELECT TO authenticated
  USING ((id = (select auth.uid())) OR public.is_admin());

DROP POLICY IF EXISTS profiles_insert_own_student ON public.profiles;
CREATE POLICY profiles_insert_own_student ON public.profiles
  FOR INSERT TO authenticated
  WITH CHECK ((id = (select auth.uid())) AND (role = 'student'::public.user_role) AND (is_active = true));

DROP POLICY IF EXISTS profiles_update_own_or_admin ON public.profiles;
CREATE POLICY profiles_update_own_or_admin ON public.profiles
  FOR UPDATE TO authenticated
  USING ((id = (select auth.uid())) OR public.is_admin())
  WITH CHECK (public.is_admin() OR ((id = (select auth.uid())) AND (role = 'student'::public.user_role) AND (is_active = true)));

DROP POLICY IF EXISTS checkout_intents_select_own_or_admin ON public.checkout_intents;
CREATE POLICY checkout_intents_select_own_or_admin ON public.checkout_intents
  FOR SELECT TO authenticated
  USING ((user_id = (select auth.uid())) OR public.is_admin());

DROP POLICY IF EXISTS orders_select_own_or_admin ON public.orders;
CREATE POLICY orders_select_own_or_admin ON public.orders
  FOR SELECT TO authenticated
  USING ((user_id = (select auth.uid())) OR public.is_admin());

DROP POLICY IF EXISTS order_items_select_own_or_admin ON public.order_items;
CREATE POLICY order_items_select_own_or_admin ON public.order_items
  FOR SELECT TO authenticated
  USING (public.is_admin() OR EXISTS (
    SELECT 1 FROM public.orders o
    WHERE o.id = order_items.order_id AND o.user_id = (select auth.uid())
  ));

DROP POLICY IF EXISTS custom_items_select_own_or_admin ON public.custom_item_requests;
CREATE POLICY custom_items_select_own_or_admin ON public.custom_item_requests
  FOR SELECT TO authenticated
  USING (public.is_admin() OR EXISTS (
    SELECT 1 FROM public.orders o
    WHERE o.id = custom_item_requests.order_id AND o.user_id = (select auth.uid())
  ));

DROP POLICY IF EXISTS order_fee_lines_select_own_or_admin ON public.order_fee_lines;
CREATE POLICY order_fee_lines_select_own_or_admin ON public.order_fee_lines
  FOR SELECT TO authenticated
  USING (public.is_admin() OR EXISTS (
    SELECT 1 FROM public.orders o
    WHERE o.id = order_fee_lines.order_id AND o.user_id = (select auth.uid())
  ));

DROP POLICY IF EXISTS user_memberships_select_own_or_admin ON public.user_memberships;
CREATE POLICY user_memberships_select_own_or_admin ON public.user_memberships
  FOR SELECT TO authenticated
  USING ((user_id = (select auth.uid())) OR public.is_admin());

DROP POLICY IF EXISTS analytics_insert_any ON public.analytics_events;
CREATE POLICY analytics_insert_any ON public.analytics_events
  FOR INSERT TO anon, authenticated
  WITH CHECK (
    (((user_id IS NULL) AND ((select auth.uid()) IS NULL)) OR (user_id = (select auth.uid())))
    AND (length(COALESCE(event_name, ''::text)) BETWEEN 1 AND 80)
    AND (pg_column_size(COALESCE(meta, '{}'::jsonb)) <= 4096)
  );

DROP POLICY IF EXISTS device_tokens_owner_all ON public.device_tokens;
CREATE POLICY device_tokens_owner_all ON public.device_tokens
  FOR ALL TO authenticated
  USING ((user_id = (select auth.uid())) OR public.is_admin())
  WITH CHECK ((user_id = (select auth.uid())) OR public.is_admin());

-- 4. Eliminate all 7 multiple_permissive_policies SELECT overlaps (lint 0006)
--    Split FOR ALL admin write policies into INSERT / UPDATE / DELETE since SELECT
--    is already covered by the dedicated *_select_* policies.

DROP POLICY IF EXISTS categories_admin_write ON public.categories;
CREATE POLICY categories_admin_insert ON public.categories FOR INSERT TO authenticated WITH CHECK (public.is_admin());
CREATE POLICY categories_admin_update ON public.categories FOR UPDATE TO authenticated USING (public.is_admin()) WITH CHECK (public.is_admin());
CREATE POLICY categories_admin_delete ON public.categories FOR DELETE TO authenticated USING (public.is_admin());

DROP POLICY IF EXISTS day_schedules_admin_write ON public.day_schedules;
CREATE POLICY day_schedules_admin_insert ON public.day_schedules FOR INSERT TO authenticated WITH CHECK (public.is_admin());
CREATE POLICY day_schedules_admin_update ON public.day_schedules FOR UPDATE TO authenticated USING (public.is_admin()) WITH CHECK (public.is_admin());
CREATE POLICY day_schedules_admin_delete ON public.day_schedules FOR DELETE TO authenticated USING (public.is_admin());

DROP POLICY IF EXISTS delivery_slots_admin_write ON public.delivery_slots;
CREATE POLICY delivery_slots_admin_insert ON public.delivery_slots FOR INSERT TO authenticated WITH CHECK (public.is_admin());
CREATE POLICY delivery_slots_admin_update ON public.delivery_slots FOR UPDATE TO authenticated USING (public.is_admin()) WITH CHECK (public.is_admin());
CREATE POLICY delivery_slots_admin_delete ON public.delivery_slots FOR DELETE TO authenticated USING (public.is_admin());

DROP POLICY IF EXISTS membership_plans_admin_write ON public.membership_plans;
CREATE POLICY membership_plans_admin_insert ON public.membership_plans FOR INSERT TO authenticated WITH CHECK (public.is_admin());
CREATE POLICY membership_plans_admin_update ON public.membership_plans FOR UPDATE TO authenticated USING (public.is_admin()) WITH CHECK (public.is_admin());
CREATE POLICY membership_plans_admin_delete ON public.membership_plans FOR DELETE TO authenticated USING (public.is_admin());

DROP POLICY IF EXISTS products_admin_write ON public.products;
CREATE POLICY products_admin_insert ON public.products FOR INSERT TO authenticated WITH CHECK (public.is_admin());
CREATE POLICY products_admin_update ON public.products FOR UPDATE TO authenticated USING (public.is_admin()) WITH CHECK (public.is_admin());
CREATE POLICY products_admin_delete ON public.products FOR DELETE TO authenticated USING (public.is_admin());

DROP POLICY IF EXISTS slot_templates_admin_write ON public.slot_templates;
CREATE POLICY slot_templates_admin_insert ON public.slot_templates FOR INSERT TO authenticated WITH CHECK (public.is_admin());
CREATE POLICY slot_templates_admin_update ON public.slot_templates FOR UPDATE TO authenticated USING (public.is_admin()) WITH CHECK (public.is_admin());
CREATE POLICY slot_templates_admin_delete ON public.slot_templates FOR DELETE TO authenticated USING (public.is_admin());

DROP POLICY IF EXISTS user_memberships_admin_write ON public.user_memberships;
CREATE POLICY user_memberships_admin_insert ON public.user_memberships FOR INSERT TO authenticated WITH CHECK (public.is_admin());
CREATE POLICY user_memberships_admin_update ON public.user_memberships FOR UPDATE TO authenticated USING (public.is_admin()) WITH CHECK (public.is_admin());
CREATE POLICY user_memberships_admin_delete ON public.user_memberships FOR DELETE TO authenticated USING (public.is_admin());

-- 5. Add covering indexes for unindexed foreign keys (lint 0001)
CREATE INDEX IF NOT EXISTS idx_admin_buy_checklist_checked_by ON public.admin_buy_checklist (checked_by);
CREATE INDEX IF NOT EXISTS idx_admin_buy_checklist_product_id ON public.admin_buy_checklist (product_id);
CREATE INDEX IF NOT EXISTS idx_analytics_events_user_id ON public.analytics_events (user_id);
CREATE INDEX IF NOT EXISTS idx_checkout_intents_user_id ON public.checkout_intents (user_id);
CREATE INDEX IF NOT EXISTS idx_order_audit_log_actor_id ON public.order_audit_log (actor_id);
CREATE INDEX IF NOT EXISTS idx_order_fee_lines_order_id ON public.order_fee_lines (order_id);
CREATE INDEX IF NOT EXISTS idx_orders_original_slot_id ON public.orders (original_slot_id);
CREATE INDEX IF NOT EXISTS idx_orders_verified_by ON public.orders (verified_by);
CREATE INDEX IF NOT EXISTS idx_payment_events_matched_intent_id ON public.payment_events (matched_intent_id);
CREATE INDEX IF NOT EXISTS idx_payment_events_matched_order_id ON public.payment_events (matched_order_id);
CREATE INDEX IF NOT EXISTS idx_user_memberships_plan_id ON public.user_memberships (plan_id);

-- 6. Remove unused indexes from reverted payment webhook
DROP INDEX IF EXISTS public.idx_payment_events_received_at;
DROP INDEX IF EXISTS public.idx_payment_events_matched_intent;

-- 7. Schedule daily OTP table cleanup via pg_cron (was defined but never scheduled!)
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM cron.job WHERE jobname = 'cleanup-old-otps-daily') THEN
    PERFORM cron.unschedule('cleanup-old-otps-daily');
  END IF;
  PERFORM cron.schedule(
    'cleanup-old-otps-daily',
    '30 3 * * *',
    $cron$SELECT public.cleanup_old_otps();$cron$
  );
END $$;

-- 8. Hygiene: clear reverted payment_events test rows & old pre-launch empty slots
DELETE FROM public.payment_events;

DELETE FROM public.delivery_slots s
WHERE s.slot_date < (now() AT TIME ZONE 'Asia/Kolkata')::date
  AND s.verified_order_count = 0
  AND s.pending_order_count = 0
  AND NOT EXISTS (SELECT 1 FROM public.orders o WHERE o.slot_id = s.id)
  AND NOT EXISTS (SELECT 1 FROM public.orders o WHERE o.original_slot_id = s.id)
  AND NOT EXISTS (SELECT 1 FROM public.checkout_intents ci WHERE ci.slot_id = s.id);

-- Remove unreferenced legacy slot templates (never touches WD-*, NW-*, or referenced rows)
DELETE FROM public.slot_templates t
WHERE t.is_active = false
  AND t.code NOT LIKE 'WD-%'
  AND t.code NOT LIKE 'NW-%'
  AND NOT EXISTS (SELECT 1 FROM public.delivery_slots s WHERE s.template_id = t.id);
