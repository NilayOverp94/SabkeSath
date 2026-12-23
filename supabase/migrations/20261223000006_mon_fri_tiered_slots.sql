-- ============================================================================
-- Migration 006: Mon-Fri Tiered Drop Slots (6PM, 7PM Shop | 9PM, 11:30PM Online)
-- Project: SabkeSath
-- Schedule (IST, Mon-Fri only, ISODOW 1..5):
--   6:00 PM  (freeze 5:50 PM,  10 min lead) -> min ₹0   (local shop run)
--   7:00 PM  (freeze 6:50 PM,  10 min lead) -> min ₹0   (local shop run)
--   9:00 PM  (freeze 8:50 PM,  10 min lead) -> min ₹200 (online order)
--   11:30 PM (freeze 11:15 PM, 15 min lead) -> min ₹200 (online order)
-- ============================================================================

-- 1. Support weekday filtering on recurring templates (ISODOW: 1=Mon .. 7=Sun)
ALTER TABLE public.slot_templates
  ADD COLUMN IF NOT EXISTS days_of_week int[] NOT NULL DEFAULT '{1,2,3,4,5}';

-- 2. Deactivate old templates (3PM, 8PM, 12AM, etc.)
UPDATE public.slot_templates
SET is_active = false
WHERE code NOT IN ('6PM', '7PM', '9PM', '1130PM');

-- 3. Upsert the 4 Mon-Fri recurring slot templates
INSERT INTO public.slot_templates (
  code,
  label,
  drop_time_ist,
  day_offset,
  cutoff_lead_mins,
  default_min_pool_paise,
  sort_order,
  is_active,
  days_of_week
)
VALUES
  ('6PM',    '6:00 PM Drop',  '18:00:00', 0, 10,     0, 10, true, '{1,2,3,4,5}'),
  ('7PM',    '7:00 PM Drop',  '19:00:00', 0, 10,     0, 20, true, '{1,2,3,4,5}'),
  ('9PM',    '9:00 PM Drop',  '21:00:00', 0, 10, 20000, 30, true, '{1,2,3,4,5}'),
  ('1130PM', '11:30 PM Drop', '23:30:00', 0, 15, 20000, 40, true, '{1,2,3,4,5}')
ON CONFLICT (code) DO UPDATE SET
  label                  = EXCLUDED.label,
  drop_time_ist          = EXCLUDED.drop_time_ist,
  day_offset             = EXCLUDED.day_offset,
  cutoff_lead_mins       = EXCLUDED.cutoff_lead_mins,
  default_min_pool_paise = EXCLUDED.default_min_pool_paise,
  sort_order             = EXCLUDED.sort_order,
  is_active              = true,
  days_of_week           = EXCLUDED.days_of_week;

-- 4. Update ensure_upcoming_slots to skip days not in slot_templates.days_of_week
CREATE OR REPLACE FUNCTION public.ensure_upcoming_slots(p_days int DEFAULT 10)
RETURNS int
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_today_ist date := (now() AT TIME ZONE 'Asia/Kolkata')::date;
  v_day int;
  v_isodow int;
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
    v_isodow := EXTRACT(ISODOW FROM (v_today_ist + v_day))::int;
    v_prev_drop_at := NULL;

    FOR v_tpl IN
      SELECT * FROM public.slot_templates
      WHERE is_active = true
        AND v_isodow = ANY(days_of_week)
      ORDER BY sort_order ASC
    LOOP
      v_drop_at := ((v_today_ist + v_day + v_tpl.day_offset) + v_tpl.drop_time_ist)
                   AT TIME ZONE 'Asia/Kolkata';
      v_cutoff_at := v_drop_at - make_interval(mins => v_tpl.cutoff_lead_mins);

      IF v_prev_drop_at IS NULL THEN
        v_opens_at := ((v_today_ist + v_day)::timestamp) AT TIME ZONE 'Asia/Kolkata';
      ELSE
        v_opens_at := v_prev_drop_at - make_interval(mins => v_tpl.cutoff_lead_mins);
      END IF;

      -- Guard against opens_at >= cutoff_at if two slots are very close
      IF v_opens_at >= v_cutoff_at THEN
        v_opens_at := v_cutoff_at - interval '15 minutes';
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

REVOKE ALL ON FUNCTION public.ensure_upcoming_slots(int) FROM PUBLIC, anon, authenticated;

-- 5. Sync existing future EMPTY slots: remove deactivated / weekend empty copies
DELETE FROM public.delivery_slots s
WHERE s.drop_at > now()
  AND s.verified_order_count = 0
  AND s.pending_order_count = 0
  AND (
    s.template_id IN (SELECT id FROM public.slot_templates WHERE is_active = false)
    OR EXTRACT(ISODOW FROM s.slot_date)::int IN (6, 7)
  );

-- Update min_pool_paise on existing future instances of the 4 active templates
UPDATE public.delivery_slots s
SET min_pool_paise = t.default_min_pool_paise
FROM public.slot_templates t
WHERE s.template_id = t.id
  AND s.drop_at > now()
  AND t.code IN ('6PM', '7PM', '9PM', '1130PM');

-- 6. Immediately seed the next 10 days of Mon-Fri slots
SELECT public.ensure_upcoming_slots(10);
