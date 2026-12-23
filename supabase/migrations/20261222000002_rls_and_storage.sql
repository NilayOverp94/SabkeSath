-- ============================================================================
-- Migration 002: Role Helpers, Strict Row-Level Security & Storage Policies
-- Default posture: RLS enabled on EVERY table; students never mutate orders
-- directly and never see other students' orders, UTRs, rooms, or screenshots.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. ROLE HELPER & PRIVILEGE ESCALATION GUARD
-- ----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.is_admin()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.profiles
    WHERE id = auth.uid()
      AND role = 'admin'
      AND is_active = true
  );
$$;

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
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_guard_profile_privileged_cols ON public.profiles;
CREATE TRIGGER trg_guard_profile_privileged_cols
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.guard_profile_privileged_cols();

-- ----------------------------------------------------------------------------
-- 2. ENABLE RLS ON ALL PUBLIC TABLES
-- ----------------------------------------------------------------------------

ALTER TABLE public.profiles             ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.app_settings         ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.slot_templates       ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.delivery_slots       ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.categories           ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.products             ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.product_admin_meta   ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.checkout_intents     ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.orders               ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.order_items          ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.custom_item_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.admin_buy_checklist  ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.order_fee_lines      ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.membership_plans     ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_memberships     ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.order_audit_log      ENABLE ROW LEVEL SECURITY;

-- ----------------------------------------------------------------------------
-- 3. POLICIES
-- ----------------------------------------------------------------------------

-- PROFILES
CREATE POLICY profiles_select_own_or_admin ON public.profiles
  FOR SELECT TO authenticated
  USING (id = auth.uid() OR public.is_admin());

CREATE POLICY profiles_insert_own_student ON public.profiles
  FOR INSERT TO authenticated
  WITH CHECK (id = auth.uid() AND role = 'student' AND is_active = true);

CREATE POLICY profiles_update_own_or_admin ON public.profiles
  FOR UPDATE TO authenticated
  USING (id = auth.uid() OR public.is_admin())
  WITH CHECK (
    public.is_admin()
    OR (id = auth.uid() AND role = 'student' AND is_active = true)
  );

-- APP SETTINGS (readable by authenticated clients; admin updates)
CREATE POLICY app_settings_select_auth ON public.app_settings
  FOR SELECT TO authenticated
  USING (true);

CREATE POLICY app_settings_update_admin ON public.app_settings
  FOR UPDATE TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

-- SLOT TEMPLATES
CREATE POLICY slot_templates_select_active_or_admin ON public.slot_templates
  FOR SELECT TO authenticated
  USING (is_active = true OR public.is_admin());

CREATE POLICY slot_templates_admin_write ON public.slot_templates
  FOR ALL TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

-- DELIVERY SLOTS (anonymized pooled totals visible to all logged-in students!)
CREATE POLICY delivery_slots_select_auth ON public.delivery_slots
  FOR SELECT TO authenticated
  USING (true);

CREATE POLICY delivery_slots_admin_write ON public.delivery_slots
  FOR ALL TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

-- CATEGORIES
CREATE POLICY categories_select_active_or_admin ON public.categories
  FOR SELECT TO authenticated
  USING (is_active = true OR public.is_admin());

CREATE POLICY categories_admin_write ON public.categories
  FOR ALL TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

-- PRODUCTS (public-safe catalog fields only)
CREATE POLICY products_select_visible_or_admin ON public.products
  FOR SELECT TO authenticated
  USING (is_archived = false OR public.is_admin());

CREATE POLICY products_admin_write ON public.products
  FOR ALL TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

-- PRODUCT ADMIN META (cost/margin hidden from students)
CREATE POLICY product_admin_meta_admin_only ON public.product_admin_meta
  FOR ALL TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

-- CHECKOUT INTENTS (read own; mutations via SECURITY DEFINER RPC only)
CREATE POLICY checkout_intents_select_own_or_admin ON public.checkout_intents
  FOR SELECT TO authenticated
  USING (user_id = auth.uid() OR public.is_admin());

-- ORDERS (read own only; NO direct student INSERT/UPDATE/DELETE)
CREATE POLICY orders_select_own_or_admin ON public.orders
  FOR SELECT TO authenticated
  USING (user_id = auth.uid() OR public.is_admin());

-- ORDER ITEMS (scoped via parent order ownership)
CREATE POLICY order_items_select_own_or_admin ON public.order_items
  FOR SELECT TO authenticated
  USING (
    public.is_admin()
    OR EXISTS (
      SELECT 1 FROM public.orders o
      WHERE o.id = order_items.order_id AND o.user_id = auth.uid()
    )
  );

-- CUSTOM ITEM REQUESTS
CREATE POLICY custom_items_select_own_or_admin ON public.custom_item_requests
  FOR SELECT TO authenticated
  USING (
    public.is_admin()
    OR EXISTS (
      SELECT 1 FROM public.orders o
      WHERE o.id = custom_item_requests.order_id AND o.user_id = auth.uid()
    )
  );

-- ADMIN BUY CHECKLIST
CREATE POLICY admin_buy_checklist_admin_only ON public.admin_buy_checklist
  FOR ALL TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

-- ORDER FEE LINES
CREATE POLICY order_fee_lines_select_own_or_admin ON public.order_fee_lines
  FOR SELECT TO authenticated
  USING (
    public.is_admin()
    OR EXISTS (
      SELECT 1 FROM public.orders o
      WHERE o.id = order_fee_lines.order_id AND o.user_id = auth.uid()
    )
  );

-- MEMBERSHIP PLANS
CREATE POLICY membership_plans_select_active_or_admin ON public.membership_plans
  FOR SELECT TO authenticated
  USING (is_active = true OR public.is_admin());

CREATE POLICY membership_plans_admin_write ON public.membership_plans
  FOR ALL TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

-- USER MEMBERSHIPS
CREATE POLICY user_memberships_select_own_or_admin ON public.user_memberships
  FOR SELECT TO authenticated
  USING (user_id = auth.uid() OR public.is_admin());

CREATE POLICY user_memberships_admin_write ON public.user_memberships
  FOR ALL TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

-- ORDER AUDIT LOG (immutable, admin read-only)
CREATE POLICY order_audit_log_admin_select ON public.order_audit_log
  FOR SELECT TO authenticated
  USING (public.is_admin());

-- ----------------------------------------------------------------------------
-- 4. STORAGE BUCKETS & POLICIES
-- ----------------------------------------------------------------------------

INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES
  ('product-images', 'product-images', true, 524288, ARRAY['image/webp', 'image/jpeg', 'image/png']),
  ('payment-screenshots', 'payment-screenshots', false, 2097152, ARRAY['image/webp', 'image/jpeg', 'image/png'])
ON CONFLICT (id) DO UPDATE SET
  public = EXCLUDED.public,
  file_size_limit = EXCLUDED.file_size_limit,
  allowed_mime_types = EXCLUDED.allowed_mime_types;

-- Product images: public read, admin write
CREATE POLICY product_images_public_read ON storage.objects
  FOR SELECT
  USING (bucket_id = 'product-images');

CREATE POLICY product_images_admin_insert ON storage.objects
  FOR INSERT TO authenticated
  WITH CHECK (bucket_id = 'product-images' AND public.is_admin());

CREATE POLICY product_images_admin_update ON storage.objects
  FOR UPDATE TO authenticated
  USING (bucket_id = 'product-images' AND public.is_admin());

CREATE POLICY product_images_admin_delete ON storage.objects
  FOR DELETE TO authenticated
  USING (bucket_id = 'product-images' AND public.is_admin());

-- Payment screenshots: private per-user folder `<auth.uid()>/<intent_id>.<ext>`
CREATE POLICY payment_screenshots_student_insert ON storage.objects
  FOR INSERT TO authenticated
  WITH CHECK (
    bucket_id = 'payment-screenshots'
    AND (storage.foldername(name))[1] = auth.uid()::text
  );

CREATE POLICY payment_screenshots_select_own_or_admin ON storage.objects
  FOR SELECT TO authenticated
  USING (
    bucket_id = 'payment-screenshots'
    AND (
      (storage.foldername(name))[1] = auth.uid()::text
      OR public.is_admin()
    )
  );

CREATE POLICY payment_screenshots_admin_delete ON storage.objects
  FOR DELETE TO authenticated
  USING (bucket_id = 'payment-screenshots' AND public.is_admin());
