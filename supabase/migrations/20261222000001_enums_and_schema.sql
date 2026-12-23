-- ============================================================================
-- Migration 001: Enums, Core Schema, Constraints, and Indexes
-- Project: HostelDrop (Hyperlocal Hostel Group-Ordering App)
-- Convention: All money stored as integer paise (INR 20.00 = 2000).
--             All timestamps stored as UTC TIMESTAMPTZ; IST applied on slot gen.
-- ============================================================================

CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- ----------------------------------------------------------------------------
-- 1. ENUMS
-- ----------------------------------------------------------------------------

CREATE TYPE public.user_role AS ENUM ('student', 'admin');

CREATE TYPE public.slot_status AS ENUM (
  'scheduled',   -- pre-generated for upcoming cycle
  'open',        -- accepting checkout intents & orders
  'locked',      -- T-10 cutoff passed; verifying & placing bulk order
  'ordered',     -- consolidated Zepto/Blinkit order placed
  'delivering',  -- rider arrived at gate; lift drops in progress
  'completed',   -- all orders fulfilled or rolled over
  'cancelled'    -- unmet minimum; cancelled for refund
);

CREATE TYPE public.order_status AS ENUM (
  'pending_verification',
  'verified_queued',
  'slot_locked',
  'ordered_on_platform',
  'out_for_delivery',
  'delivered',
  'rejected',
  'rolled_over',
  'oos_refunded',
  'cancelled_refund_pending',
  'refunded'
);

CREATE TYPE public.oos_preference AS ENUM ('swap_similar', 'refund_upi');

CREATE TYPE public.order_item_status AS ENUM (
  'pending',
  'fulfilled',
  'oos_swapped',
  'oos_refund_pending',
  'oos_refunded'
);

CREATE TYPE public.fee_type AS ENUM (
  'convenience',
  'room_delivery',
  'late_night',
  'membership_discount',
  'paisa_offset'
);

-- ----------------------------------------------------------------------------
-- 2. UTILITY TRIGGER FOR updated_at
-- ----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  NEW.updated_at := now();
  RETURN NEW;
END;
$$;

-- ----------------------------------------------------------------------------
-- 3. PROFILES & APP SETTINGS
-- ----------------------------------------------------------------------------

CREATE TABLE public.profiles (
  id              uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  role            public.user_role NOT NULL DEFAULT 'student',
  full_name       text NOT NULL CHECK (char_length(trim(full_name)) >= 2),
  phone           text NOT NULL UNIQUE CHECK (phone ~ '^[0-9]{10}$'),
  hostel_block    text NOT NULL CHECK (char_length(trim(hostel_block)) >= 1),
  floor_number    int NOT NULL CHECK (floor_number BETWEEN 0 AND 30),
  room_number     text NOT NULL CHECK (char_length(trim(room_number)) >= 1),
  default_upi_id  text CHECK (default_upi_id IS NULL OR char_length(trim(default_upi_id)) >= 3),
  is_active       boolean NOT NULL DEFAULT true,
  created_at      timestamptz NOT NULL DEFAULT now(),
  updated_at      timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.app_settings (
  id                         int PRIMARY KEY CHECK (id = 1),
  app_name                   text NOT NULL DEFAULT 'SabkeSath',
  merchant_upi_id            text NOT NULL DEFAULT 'SET_IN_SUPABASE_APP_SECRETS',
  default_min_pool_paise     int NOT NULL DEFAULT 19900 CHECK (default_min_pool_paise >= 0),
  default_cutoff_lead_mins   int NOT NULL DEFAULT 10 CHECK (default_cutoff_lead_mins BETWEEN 1 AND 60),
  enable_paisa_offset        boolean NOT NULL DEFAULT false,
  require_payment_screenshot boolean NOT NULL DEFAULT false,
  post_cutoff_grace_seconds  int NOT NULL DEFAULT 0 CHECK (post_cutoff_grace_seconds BETWEEN 0 AND 180),
  -- Future monetization knobs (all 0 at launch = exact MRP)
  convenience_fee_paise      int NOT NULL DEFAULT 0 CHECK (convenience_fee_paise >= 0),
  room_delivery_fee_paise    int NOT NULL DEFAULT 0 CHECK (room_delivery_fee_paise >= 0),
  late_night_fee_paise       int NOT NULL DEFAULT 0 CHECK (late_night_fee_paise >= 0),
  maintenance_mode           boolean NOT NULL DEFAULT false,
  min_supported_app_version  text NOT NULL DEFAULT '1.0.0',
  updated_at                 timestamptz NOT NULL DEFAULT now()
);

-- ----------------------------------------------------------------------------
-- 4. SLOTS (TEMPLATES + DAILY INSTANCES)
-- ----------------------------------------------------------------------------

CREATE TABLE public.slot_templates (
  id                     uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  code                   text NOT NULL UNIQUE,   -- '3PM', '8PM', '12AM'
  label                  text NOT NULL,          -- '3:00 PM Drop'
  drop_time_ist          time NOT NULL,          -- 15:00, 20:00, 00:00
  day_offset             int NOT NULL DEFAULT 0 CHECK (day_offset BETWEEN 0 AND 1), -- 1 for 12:00 AM next day
  cutoff_lead_mins       int NOT NULL DEFAULT 10 CHECK (cutoff_lead_mins BETWEEN 1 AND 60),
  default_min_pool_paise int NOT NULL DEFAULT 19900 CHECK (default_min_pool_paise >= 0),
  sort_order             int NOT NULL,
  is_active              boolean NOT NULL DEFAULT true,
  created_at             timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.delivery_slots (
  id                    uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  template_id           uuid NOT NULL REFERENCES public.slot_templates(id),
  slot_date             date NOT NULL,           -- IST operational date
  code                  text NOT NULL,           -- e.g. '8PM'
  label                 text NOT NULL,           -- e.g. '8:00 PM Drop'
  opens_at              timestamptz NOT NULL,
  cutoff_at             timestamptz NOT NULL,
  drop_at               timestamptz NOT NULL,
  min_pool_paise        int NOT NULL CHECK (min_pool_paise >= 0),
  status                public.slot_status NOT NULL DEFAULT 'scheduled',
  manual_override       boolean NOT NULL DEFAULT false,
  -- Denormalized anonymized counters updated ONLY by SECURITY DEFINER RPCs
  verified_total_paise  int NOT NULL DEFAULT 0 CHECK (verified_total_paise >= 0),
  pending_total_paise   int NOT NULL DEFAULT 0 CHECK (pending_total_paise >= 0),
  verified_order_count  int NOT NULL DEFAULT 0 CHECK (verified_order_count >= 0),
  pending_order_count   int NOT NULL DEFAULT 0 CHECK (pending_order_count >= 0),
  order_seq             int NOT NULL DEFAULT 0 CHECK (order_seq >= 0),
  created_at            timestamptz NOT NULL DEFAULT now(),
  updated_at            timestamptz NOT NULL DEFAULT now(),
  UNIQUE (template_id, slot_date),
  CHECK (opens_at < cutoff_at AND cutoff_at < drop_at)
);

-- ----------------------------------------------------------------------------
-- 5. CATALOG (PUBLIC SKUs + ADMIN-ONLY ECONOMICS)
-- ----------------------------------------------------------------------------

CREATE TABLE public.categories (
  id          uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  slug        text NOT NULL UNIQUE,
  name        text NOT NULL UNIQUE,
  sort_order  int NOT NULL DEFAULT 0,
  is_active   boolean NOT NULL DEFAULT true,
  created_at  timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.products (
  id              uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  sku_code        text NOT NULL UNIQUE,     -- e.g. 'LAYS-MM-48G'
  category_id     uuid NOT NULL REFERENCES public.categories(id),
  name            text NOT NULL,            -- e.g. "Lay's Magic Masala"
  variant_label   text NOT NULL,            -- e.g. '48g'
  brand           text,
  mrp_paise       int NOT NULL CHECK (mrp_paise > 0),
  image_path      text,                     -- Storage path in 'product-images'
  in_stock        boolean NOT NULL DEFAULT true,
  is_archived     boolean NOT NULL DEFAULT false,
  sort_order      int NOT NULL DEFAULT 0,
  created_at      timestamptz NOT NULL DEFAULT now(),
  updated_at      timestamptz NOT NULL DEFAULT now()
);

-- Separate table so students can safely SELECT * from products without seeing margins
CREATE TABLE public.product_admin_meta (
  product_id          uuid PRIMARY KEY REFERENCES public.products(id) ON DELETE CASCADE,
  cost_estimate_paise int CHECK (cost_estimate_paise IS NULL OR cost_estimate_paise >= 0),
  platform_source     text CHECK (platform_source IS NULL OR platform_source IN ('zepto', 'blinkit', 'either')),
  platform_url        text CHECK (platform_url IS NULL OR platform_url ~ '^https?://'),
  notes               text,
  updated_at          timestamptz NOT NULL DEFAULT now()
);

-- ----------------------------------------------------------------------------
-- 6. CHECKOUT INTENTS & ORDERS
-- ----------------------------------------------------------------------------

-- Pre-payment lock table: reserves order_code + exact amount (+ optional paisa offset)
-- BEFORE the student opens GPay/PhonePe, without polluting `orders` on abandonment.
CREATE TABLE public.checkout_intents (
  id                    uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  order_code            text NOT NULL UNIQUE,
  slot_id               uuid NOT NULL REFERENCES public.delivery_slots(id),
  user_id               uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  items_json            jsonb NOT NULL DEFAULT '[]'::jsonb,
  custom_items_json     jsonb NOT NULL DEFAULT '[]'::jsonb,
  fee_lines_json        jsonb NOT NULL DEFAULT '[]'::jsonb,
  items_subtotal_paise  int NOT NULL DEFAULT 0 CHECK (items_subtotal_paise >= 0),
  custom_budget_paise   int NOT NULL DEFAULT 0 CHECK (custom_budget_paise >= 0),
  fee_total_paise       int NOT NULL DEFAULT 0,
  discount_paise        int NOT NULL DEFAULT 0 CHECK (discount_paise >= 0),
  paisa_offset_paise    int NOT NULL DEFAULT 0 CHECK (paisa_offset_paise BETWEEN 0 AND 9),
  total_payable_paise   int NOT NULL CHECK (total_payable_paise > 0),
  delivery_mode         text NOT NULL DEFAULT 'room' CHECK (delivery_mode IN ('room', 'gate')),
  expires_at            timestamptz NOT NULL,
  consumed_order_id     uuid,
  created_at            timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.orders (
  id                        uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  order_code                text NOT NULL UNIQUE,
  slot_id                   uuid NOT NULL REFERENCES public.delivery_slots(id),
  original_slot_id          uuid REFERENCES public.delivery_slots(id),
  user_id                   uuid NOT NULL REFERENCES public.profiles(id),
  status                    public.order_status NOT NULL DEFAULT 'pending_verification',
  oos_preference            public.oos_preference NOT NULL,
  delivery_mode             text NOT NULL DEFAULT 'room' CHECK (delivery_mode IN ('room', 'gate')),
  -- Money snapshots (integer paise)
  items_subtotal_paise      int NOT NULL DEFAULT 0 CHECK (items_subtotal_paise >= 0),
  custom_budget_total_paise int NOT NULL DEFAULT 0 CHECK (custom_budget_total_paise >= 0),
  fee_total_paise           int NOT NULL DEFAULT 0,
  discount_paise            int NOT NULL DEFAULT 0 CHECK (discount_paise >= 0),
  paisa_offset_paise        int NOT NULL DEFAULT 0 CHECK (paisa_offset_paise BETWEEN 0 AND 9),
  total_payable_paise       int NOT NULL CHECK (total_payable_paise > 0),
  refund_due_paise          int NOT NULL DEFAULT 0 CHECK (refund_due_paise >= 0),
  refund_upi_id             text,
  refund_reference          text,
  -- Direct UPI verification
  utr_number                text CHECK (utr_number IS NULL OR utr_number ~ '^[0-9]{12}$'),
  payment_screenshot_path   text,
  rejection_reason          text,
  -- Delivery address snapshot (survives later room moves)
  delivery_block            text NOT NULL,
  delivery_floor            int NOT NULL,
  delivery_room             text NOT NULL,
  -- Operations & idempotency
  verified_by               uuid REFERENCES public.profiles(id),
  verified_at               timestamptz,
  delivered_at              timestamptz,
  notes                     text,
  idempotency_key           uuid UNIQUE,
  created_at                timestamptz NOT NULL DEFAULT now(),
  updated_at                timestamptz NOT NULL DEFAULT now()
);

-- Strict DB-level anti-replay constraint on UTR
CREATE UNIQUE INDEX uq_orders_utr_number
  ON public.orders (utr_number)
  WHERE utr_number IS NOT NULL;

-- Unique active paisa-offset amount per slot when offset > 0
CREATE UNIQUE INDEX uq_slot_active_paisa_amount
  ON public.orders (slot_id, total_payable_paise)
  WHERE paisa_offset_paise > 0
    AND status IN ('pending_verification', 'verified_queued', 'slot_locked');

-- ----------------------------------------------------------------------------
-- 7. ORDER LINE ITEMS & CUSTOM REQUESTS
-- ----------------------------------------------------------------------------

CREATE TABLE public.order_items (
  id                        uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id                  uuid NOT NULL REFERENCES public.orders(id) ON DELETE CASCADE,
  product_id                uuid NOT NULL REFERENCES public.products(id),
  sku_code_snapshot         text NOT NULL,
  product_name_snapshot     text NOT NULL,
  variant_label_snapshot    text NOT NULL,
  unit_price_paise_snapshot int NOT NULL CHECK (unit_price_paise_snapshot > 0),
  quantity                  int NOT NULL CHECK (quantity BETWEEN 1 AND 50),
  line_total_paise          int GENERATED ALWAYS AS (unit_price_paise_snapshot * quantity) STORED,
  item_status               public.order_item_status NOT NULL DEFAULT 'pending',
  created_at                timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.custom_item_requests (
  id                 uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id           uuid NOT NULL REFERENCES public.orders(id) ON DELETE CASCADE,
  slot_id            uuid NOT NULL REFERENCES public.delivery_slots(id),
  item_name          text NOT NULL CHECK (char_length(trim(item_name)) BETWEEN 2 AND 120),
  brand_details      text,
  quantity           int NOT NULL DEFAULT 1 CHECK (quantity BETWEEN 1 AND 20),
  max_budget_paise   int NOT NULL CHECK (max_budget_paise > 0),
  product_url        text CHECK (product_url IS NULL OR product_url ~ '^https?://'),
  actual_price_paise int CHECK (actual_price_paise IS NULL OR actual_price_paise >= 0),
  item_status        public.order_item_status NOT NULL DEFAULT 'pending',
  admin_checked      boolean NOT NULL DEFAULT false,
  created_at         timestamptz NOT NULL DEFAULT now()
);

-- Persistent checkmarks for the Admin Master Buy List (survives app switches)
CREATE TABLE public.admin_buy_checklist (
  slot_id    uuid NOT NULL REFERENCES public.delivery_slots(id) ON DELETE CASCADE,
  product_id uuid NOT NULL REFERENCES public.products(id) ON DELETE CASCADE,
  is_checked boolean NOT NULL DEFAULT false,
  checked_by uuid REFERENCES public.profiles(id),
  checked_at timestamptz,
  PRIMARY KEY (slot_id, product_id)
);

-- ----------------------------------------------------------------------------
-- 8. FUTURE-PROOF MONETIZATION LEDGER (DORMANT AT ₹0 ON LAUNCH)
-- ----------------------------------------------------------------------------

CREATE TABLE public.order_fee_lines (
  id           uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id     uuid NOT NULL REFERENCES public.orders(id) ON DELETE CASCADE,
  fee_type     public.fee_type NOT NULL,
  label        text NOT NULL,
  amount_paise int NOT NULL, -- negative for discounts / paisa offset
  created_at   timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.membership_plans (
  id                       uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  code                     text NOT NULL UNIQUE,
  name                     text NOT NULL,
  price_paise              int NOT NULL CHECK (price_paise > 0),
  duration_days            int NOT NULL CHECK (duration_days > 0),
  waives_convenience_fee   boolean NOT NULL DEFAULT true,
  waives_room_delivery_fee boolean NOT NULL DEFAULT true,
  is_active                boolean NOT NULL DEFAULT false,
  created_at               timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.user_memberships (
  id          uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id     uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  plan_id     uuid NOT NULL REFERENCES public.membership_plans(id),
  starts_at   timestamptz,
  ends_at     timestamptz,
  status      text NOT NULL CHECK (status IN ('pending_verification', 'active', 'expired', 'rejected')),
  utr_number  text UNIQUE CHECK (utr_number IS NULL OR utr_number ~ '^[0-9]{12}$'),
  verified_at timestamptz,
  created_at  timestamptz NOT NULL DEFAULT now()
);

-- ----------------------------------------------------------------------------
-- 9. APPEND-ONLY AUDIT LOG
-- ----------------------------------------------------------------------------

CREATE TABLE public.order_audit_log (
  id          bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  order_id    uuid REFERENCES public.orders(id) ON DELETE SET NULL,
  actor_id    uuid REFERENCES public.profiles(id),
  action      text NOT NULL,
  from_status text,
  to_status   text,
  metadata    jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at  timestamptz NOT NULL DEFAULT now()
);

-- ----------------------------------------------------------------------------
-- 10. INDEXES
-- ----------------------------------------------------------------------------

CREATE INDEX idx_orders_slot_status
  ON public.orders (slot_id, status);

CREATE INDEX idx_orders_user_created
  ON public.orders (user_id, created_at DESC);

CREATE INDEX idx_orders_lift_delivery
  ON public.orders (slot_id, delivery_block, delivery_floor, delivery_room)
  WHERE status IN ('verified_queued', 'slot_locked', 'ordered_on_platform', 'out_for_delivery');

CREATE INDEX idx_order_items_order_id ON public.order_items (order_id);
CREATE INDEX idx_order_items_product_id ON public.order_items (product_id);
CREATE INDEX idx_custom_items_slot_id ON public.custom_item_requests (slot_id);
CREATE INDEX idx_custom_items_order_id ON public.custom_item_requests (order_id);
CREATE INDEX idx_products_category_active ON public.products (category_id, sort_order) WHERE is_archived = false;
CREATE INDEX idx_slots_status_cutoff ON public.delivery_slots (status, cutoff_at);
CREATE INDEX idx_slots_drop_at ON public.delivery_slots (drop_at);
CREATE INDEX idx_intents_expires ON public.checkout_intents (expires_at) WHERE consumed_order_id IS NULL;
CREATE INDEX idx_intents_slot_offset ON public.checkout_intents (slot_id, total_payable_paise) WHERE consumed_order_id IS NULL AND paisa_offset_paise > 0;
CREATE INDEX idx_audit_order_created ON public.order_audit_log (order_id, created_at DESC);
CREATE INDEX idx_memberships_user_active ON public.user_memberships (user_id, ends_at) WHERE status = 'active';

-- ----------------------------------------------------------------------------
-- 11. updated_at TRIGGERS
-- ----------------------------------------------------------------------------

CREATE TRIGGER trg_profiles_updated_at BEFORE UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TRIGGER trg_app_settings_updated_at BEFORE UPDATE ON public.app_settings
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TRIGGER trg_slots_updated_at BEFORE UPDATE ON public.delivery_slots
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TRIGGER trg_products_updated_at BEFORE UPDATE ON public.products
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TRIGGER trg_product_meta_updated_at BEFORE UPDATE ON public.product_admin_meta
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TRIGGER trg_orders_updated_at BEFORE UPDATE ON public.orders
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
