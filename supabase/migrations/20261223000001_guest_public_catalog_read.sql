-- ============================================================================
-- Migration 004: Guest-First Browsing (Public Read for Catalog & Live Slots)
-- Lets first-time visitors browse real products, photos, categories, and
-- anonymized live drop slots immediately WITHOUT a login wall.
-- Orders, profiles, UTRs, screenshots, margins & audit logs remain strictly
-- blocked to anonymous callers.
-- ============================================================================

CREATE POLICY app_settings_select_anon ON public.app_settings
  FOR SELECT TO anon
  USING (true);

CREATE POLICY slot_templates_select_anon ON public.slot_templates
  FOR SELECT TO anon
  USING (is_active = true);

CREATE POLICY delivery_slots_select_anon ON public.delivery_slots
  FOR SELECT TO anon
  USING (true);

CREATE POLICY categories_select_anon ON public.categories
  FOR SELECT TO anon
  USING (is_active = true);

CREATE POLICY products_select_anon ON public.products
  FOR SELECT TO anon
  USING (is_archived = false);
