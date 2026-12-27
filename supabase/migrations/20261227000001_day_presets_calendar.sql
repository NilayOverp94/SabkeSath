-- ============================================================================
-- Migration: Working / Non-Working Day Presets + 5-Day Schedule Calendar
-- Project: SabkeSath
--
-- Working Day (`working`) — 4 slots (IST):
--   6:00 PM  (freezes 5:50 PM,  10m lead, min ₹0   — shop run)
--   7:00 PM  (freezes 6:50 PM,  10m lead, min ₹0   — shop run)
--   9:00 PM  (freezes 8:45 PM,  15m lead, min ₹200 — online order)
--   11:30 PM (freezes 11:15 PM, 15m lead, min ₹200 — online order)
--
-- Non-Working Day (`non_working`) — 5 slots (IST):
--   12:00 PM (freezes 11:50 AM, 10m lead, min ₹0   — shop run)
--   3:00 PM  (freezes 2:50 PM,  10m lead, min ₹0   — shop run)
--   6:00 PM  (freezes 5:50 PM,  10m lead, min ₹0   — shop run)
--   9:30 PM  (freezes 9:15 PM,  15m lead, min ₹200 — online order)
--   11:30 PM (freezes 11:15 PM, 15m lead, min ₹200 — online order)
-- ============================================================================

-- 1. Day schedule override table (1 row per IST date)
CREATE TABLE IF NOT EXISTS public.day_schedules (
  schedule_date date PRIMARY KEY,
  preset        text NOT NULL CHECK (preset IN ('working', 'non_working')),
  updated_at    timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.day_schedules ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS day_schedules_select_all ON public.day_schedules;
CREATE POLICY day_schedules_select_all ON public.day_schedules
  FOR SELECT TO anon, authenticated
  USING (true);

DROP POLICY IF EXISTS day_schedules_admin_write ON public.day_schedules;
CREATE POLICY day_schedules_admin_write ON public.day_schedules
  FOR ALL TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

-- 2. Deactivate ALL old recurring templates so old pg_cron rules never interfere
UPDATE public.slot_templates
SET is_active = false;

-- 3. Upsert canonical preset templates (kept is_active = false so ONLY the
--    day_schedules-driven functions below ever instantiate them).
INSERT INTO public.slot_templates (
  code, label, drop_time_ist, day_offset, cutoff_lead_mins,
  default_min_pool_paise, sort_order, is_active
)
VALUES
  -- Working day preset
  ('WD-6PM',    '6:00 PM Drop',  '18:00:00', 0, 10,     0, 110, false),
  ('WD-7PM',    '7:00 PM Drop',  '19:00:00', 0, 10,     0, 120, false),
  ('WD-9PM',    '9:00 PM Drop',  '21:00:00', 0, 15, 20000, 130, false),
  ('WD-1130PM', '11:30 PM Drop', '23:30:00', 0, 15, 20000, 140, false),
  -- Non-working day preset
  ('NW-12PM',   '12:00 PM Drop', '12:00:00', 0, 10,     0, 210, false),
  ('NW-3PM',    '3:00 PM Drop',  '15:00:00', 0, 10,     0, 220, false),
  ('NW-6PM',    '6:00 PM Drop',  '18:00:00', 0, 10,     0, 230, false),
  ('NW-930PM',  '9:30 PM Drop',  '21:30:00', 0, 15, 20000, 240, false),
  ('NW-1130PM', '11:30 PM Drop', '23:30:00', 0, 15, 20000, 250, false)
ON CONFLICT (code) DO UPDATE SET
  label                  = EXCLUDED.label,
  drop_time_ist          = EXCLUDED.drop_time_ist,
  day_offset             = EXCLUDED.day_offset,
  cutoff_lead_mins       = EXCLUDED.cutoff_lead_mins,
  default_min_pool_paise = EXCLUDED.default_min_pool_paise,
  sort_order             = EXCLUDED.sort_order,
  is_active              = false;

-- 4. Internal helper: materialize one day's exact preset slots safely
CREATE OR REPLACE FUNCTION public._apply_day_preset_internal(
  p_date   date,
  p_preset text
)
RETURNS int
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_now         timestamptz := clock_timestamp();
  v_codes       text[];
  v_display     text[];
  v_tpl         record;
  v_drop_at     timestamptz;
  v_cutoff_at   timestamptz;
  v_opens_at    timestamptz;
  v_prev_cutoff timestamptz := NULL;
  v_status      public.slot_status;
  v_inserted    int := 0;
  v_idx         int := 0;
BEGIN
  IF p_preset NOT IN ('working', 'non_working') THEN
    RAISE EXCEPTION 'Invalid preset: %. Use working or non_working.', p_preset;
  END IF;

  INSERT INTO public.day_schedules (schedule_date, preset, updated_at)
  VALUES (p_date, p_preset, v_now)
  ON CONFLICT (schedule_date) DO UPDATE
    SET preset = EXCLUDED.preset,
        updated_at = v_now;

  IF p_preset = 'working' THEN
    v_codes   := ARRAY['WD-6PM', 'WD-7PM', 'WD-9PM', 'WD-1130PM'];
    v_display := ARRAY['6PM', '7PM', '9PM', '1130PM'];
  ELSE
    v_codes   := ARRAY['NW-12PM', 'NW-3PM', 'NW-6PM', 'NW-930PM', 'NW-1130PM'];
    v_display := ARRAY['12PM', '3PM', '6PM', '930PM', '1130PM'];
  END IF;

  -- Clean up empty slots on p_date that don't belong to the chosen preset
  -- (never touches any slot referenced by orders or checkout intents)
  DELETE FROM public.delivery_slots s
  WHERE s.slot_date = p_date
    AND s.verified_order_count = 0
    AND s.pending_order_count = 0
    AND NOT EXISTS (SELECT 1 FROM public.orders o WHERE o.slot_id = s.id)
    AND NOT EXISTS (SELECT 1 FROM public.checkout_intents ci WHERE ci.slot_id = s.id)
    AND (
      s.template_id IS NULL
      OR s.template_id NOT IN (
        SELECT id FROM public.slot_templates WHERE code = ANY(v_codes)
      )
    );

  -- Hide any leftover non-matching slot on p_date that still has past orders
  UPDATE public.delivery_slots s
  SET status = 'cancelled', manual_override = true, updated_at = v_now
  WHERE s.slot_date = p_date
    AND s.status <> 'cancelled'
    AND (
      s.template_id IS NULL
      OR s.template_id NOT IN (
        SELECT id FROM public.slot_templates WHERE code = ANY(v_codes)
      )
    )
    AND NOT EXISTS (
      SELECT 1 FROM public.orders o
      WHERE o.slot_id = s.id
        AND o.status IN (
          'pending_verification', 'verified_queued', 'slot_locked',
          'ordered_on_platform', 'out_for_delivery'
        )
    );

  -- Create (or restore) every slot in the chosen preset with exact IST times
  FOR v_tpl IN
    SELECT * FROM public.slot_templates
    WHERE code = ANY(v_codes)
    ORDER BY sort_order ASC
  LOOP
    v_idx := v_idx + 1;
    v_drop_at := (p_date + v_tpl.drop_time_ist) AT TIME ZONE 'Asia/Kolkata';
    v_cutoff_at := v_drop_at - make_interval(mins => v_tpl.cutoff_lead_mins);

    IF v_prev_cutoff IS NULL THEN
      v_opens_at := (p_date::timestamp) AT TIME ZONE 'Asia/Kolkata';
    ELSE
      -- Auto-chain: next slot opens right when the previous slot freezes!
      v_opens_at := v_prev_cutoff;
    END IF;

    IF v_opens_at >= v_cutoff_at THEN
      v_opens_at := v_cutoff_at - interval '15 minutes';
    END IF;

    v_status := CASE
      WHEN v_now >= v_cutoff_at THEN 'locked'::public.slot_status
      WHEN v_now >= v_opens_at  THEN 'open'::public.slot_status
      ELSE 'scheduled'::public.slot_status
    END;

    INSERT INTO public.delivery_slots (
      template_id, slot_date, code, label,
      opens_at, cutoff_at, drop_at,
      min_pool_paise, status, manual_override
    )
    VALUES (
      v_tpl.id,
      p_date,
      v_display[v_idx],
      v_tpl.label,
      v_opens_at,
      v_cutoff_at,
      v_drop_at,
      v_tpl.default_min_pool_paise,
      v_status,
      false
    )
    ON CONFLICT (template_id, slot_date) DO UPDATE SET
      code            = EXCLUDED.code,
      label           = EXCLUDED.label,
      opens_at        = EXCLUDED.opens_at,
      cutoff_at       = EXCLUDED.cutoff_at,
      drop_at         = EXCLUDED.drop_at,
      min_pool_paise  = EXCLUDED.min_pool_paise,
      status          = CASE
        WHEN public.delivery_slots.status = 'cancelled' THEN EXCLUDED.status
        ELSE public.delivery_slots.status
      END,
      manual_override = false,
      updated_at      = v_now;

    v_inserted := v_inserted + 1;
    v_prev_cutoff := v_cutoff_at;
  END LOOP;

  RETURN v_inserted;
END;
$$;

REVOKE ALL ON FUNCTION public._apply_day_preset_internal(date, text) FROM PUBLIC, anon, authenticated;

-- 5. Public admin RPC called when tapping a day in the 5-day calendar
CREATE OR REPLACE FUNCTION public.admin_apply_day_preset(
  p_date   date,
  p_preset text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_count int;
BEGIN
  IF NOT public.is_admin() THEN
    RAISE EXCEPTION 'FORBIDDEN: Admin access required.';
  END IF;

  v_count := public._apply_day_preset_internal(p_date, p_preset);

  RETURN jsonb_build_object(
    'ok', true,
    'date', p_date,
    'preset', p_preset,
    'slots_synced', v_count
  );
END;
$$;

GRANT EXECUTE ON FUNCTION public.admin_apply_day_preset(date, text) TO authenticated;

-- 6. Replace ensure_upcoming_slots so pg_cron respects day_schedules
--    (defaults Mon-Fri -> working, Sat-Sun -> non_working when unset).
CREATE OR REPLACE FUNCTION public.ensure_upcoming_slots(p_days int DEFAULT 5)
RETURNS int
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_today_ist date := (now() AT TIME ZONE 'Asia/Kolkata')::date;
  v_day       int;
  v_date      date;
  v_preset    text;
  v_total     int := 0;
  v_has_any   boolean;
BEGIN
  IF p_days < 1 OR p_days > 14 THEN
    RAISE EXCEPTION 'p_days must be between 1 and 14';
  END IF;

  FOR v_day IN 0..(p_days - 1) LOOP
    v_date := v_today_ist + v_day;

    SELECT preset INTO v_preset
    FROM public.day_schedules
    WHERE schedule_date = v_date;

    IF v_preset IS NULL THEN
      -- Default: Mon-Fri = working, Sat-Sun = non_working
      IF EXTRACT(ISODOW FROM v_date)::int IN (6, 7) THEN
        v_preset := 'non_working';
      ELSE
        v_preset := 'working';
      END IF;
    END IF;

    -- Only auto-populate days that don't have active preset slots yet
    SELECT EXISTS (
      SELECT 1 FROM public.delivery_slots s
      JOIN public.slot_templates t ON t.id = s.template_id
      WHERE s.slot_date = v_date
        AND t.code LIKE (CASE WHEN v_preset = 'working' THEN 'WD-%' ELSE 'NW-%' END)
    ) INTO v_has_any;

    IF NOT v_has_any THEN
      v_total := v_total + public._apply_day_preset_internal(v_date, v_preset);
    END IF;
  END LOOP;

  RETURN v_total;
END;
$$;

REVOKE ALL ON FUNCTION public.ensure_upcoming_slots(int) FROM PUBLIC, anon, authenticated;

-- 7. Immediately seed the next 5 days using the default rule (Mon-Fri working, Sat-Sun non_working)
SELECT public.ensure_upcoming_slots(5);
