-- Current weather (one row per site) and forecast weather (one row per site per timestep)
-- Run after 003_weather_daily_columns.sql

-- Current: latest conditions per site (overwritten on each fetch)
CREATE TABLE IF NOT EXISTS weather_current (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    site_id         UUID NOT NULL REFERENCES site(id) ON DELETE CASCADE,
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
    temperature     NUMERIC(5,2),
    precipitation   NUMERIC(6,2),
    weather_code    INTEGER,
    wind_speed_kmh  NUMERIC(5,2),
    wind_direction  INTEGER,
    wind_gusts_kmh  NUMERIC(5,2),
    metadata        JSONB,
    UNIQUE (site_id)
);

CREATE INDEX IF NOT EXISTS idx_weather_current_site_id ON weather_current(site_id);

-- Forecast: one row per site per forecast day
CREATE TABLE IF NOT EXISTS weather_forecast (
    id                        UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    site_id                   UUID NOT NULL REFERENCES site(id) ON DELETE CASCADE,
    forecast_for              TIMESTAMPTZ NOT NULL,
    temperature_max_c         NUMERIC(5,2),
    temperature_min_c        NUMERIC(5,2),
    precipitation_probability INTEGER,
    precipitation_sum_mm      NUMERIC(6,2),
    weather_code              INTEGER,
    wind_speed_kmh_max        NUMERIC(5,2),
    wind_direction_dominant   INTEGER,
    metadata                  JSONB,
    UNIQUE (site_id, forecast_for)
);

CREATE INDEX IF NOT EXISTS idx_weather_forecast_site_id ON weather_forecast(site_id);
CREATE INDEX IF NOT EXISTS idx_weather_forecast_site_forecast_for ON weather_forecast(site_id, forecast_for);
