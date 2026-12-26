-- Global admin-controlled seasonal header theme for ALL students & guests.
-- Run once in Supabase Dashboard -> SQL Editor (safe to re-run when adding themes).

ALTER TABLE public.app_settings
  ADD COLUMN IF NOT EXISTS season_theme text NOT NULL DEFAULT 'auto';

-- Drop old constraint if present so new themes are allowed
ALTER TABLE public.app_settings
  DROP CONSTRAINT IF EXISTS app_settings_season_theme_check;

ALTER TABLE public.app_settings
  ADD CONSTRAINT app_settings_season_theme_check
  CHECK (
    season_theme IN (
      'auto',
      'winterSnow',
      'monsoonRain',
      'examNight',
      'festiveGlow',
      'matchNight',
      'summerBreeze',
      'none'
    )
  );

-- Enable live Realtime updates so open student apps switch header themes instantly
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_publication WHERE pubname = 'supabase_realtime') THEN
    BEGIN
      ALTER PUBLICATION supabase_realtime ADD TABLE public.app_settings;
    EXCEPTION WHEN duplicate_object THEN
      NULL;
    END;
  END IF;
END
$$;
