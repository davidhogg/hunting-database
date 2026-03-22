-- Weather daily columns (ECCC/ClimateData.ca style) and upsert uniqueness
-- Run after 002_camera_site_many_to_many.sql

ALTER TABLE weather_observation
  ADD COLUMN IF NOT EXISTS temp_max_c NUMERIC(5,2),
  ADD COLUMN IF NOT EXISTS temp_min_c NUMERIC(5,2),
  ADD COLUMN IF NOT EXISTS total_precip_mm NUMERIC(6,2),
  ADD COLUMN IF NOT EXISTS snow_on_ground_cm NUMERIC(6,2),
  ADD COLUMN IF NOT EXISTS max_gust_speed_kmh NUMERIC(5,2),
  ADD COLUMN IF NOT EXISTS max_gust_direction_deg INTEGER;

-- Allow idempotent upsert on (site_id, observed_at). NULL site_id: multiple rows allowed per observed_at.
CREATE UNIQUE INDEX IF NOT EXISTS uq_weather_site_observed
  ON weather_observation (site_id, observed_at)
  WHERE site_id IS NOT NULL;
