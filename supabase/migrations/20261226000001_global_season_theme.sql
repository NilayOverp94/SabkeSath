-- Global admin-controlled seasonal header theme for ALL students & guests.
-- Run once in Supabase Dashboard -> SQL Editor.

ALTER TABLE public.app_settings
  ADD COLUMN IF NOT EXISTS season_theme text NOT NULL DEFAULT 'auto';

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conname = 'app_settings_season_theme_check'
  ) THEN
    ALTER TABLE public.app_settings
      ADD CONSTRAINT app_settings_season_theme_check
      CHECK (season_theme IN ('auto', 'winterSnow', 'monsoonRain', 'examNight', 'none'));
  END IF;
END
$$;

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
