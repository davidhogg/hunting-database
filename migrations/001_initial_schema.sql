-- Hunting App – Initial schema (Module A)
-- Requires: PostgreSQL with PostGIS extension
-- SRID: 4326 (WGS 84)
-- v1.1: Camera–site many-to-many via camera_placement; camera has no site_id/location; image_asset has optional site_id.

-- Enable PostGIS
CREATE EXTENSION IF NOT EXISTS postgis;

-- =============================================================================
-- site
-- =============================================================================
CREATE TABLE site (
    id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name        VARCHAR(255) NOT NULL,
    type        VARCHAR(50),
    geom        GEOMETRY(POINT, 4326),
    notes       TEXT,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_site_geom ON site USING GIST (geom);

-- =============================================================================
-- camera (no fixed site or location; use camera_placement for placement over time)
-- =============================================================================
CREATE TABLE camera (
    id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name        VARCHAR(255) NOT NULL,
    description TEXT,
    metadata    JSONB,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- =============================================================================
-- camera_placement (many-to-many: camera at site from start_at to end_at)
-- =============================================================================
CREATE TABLE camera_placement (
    id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    camera_id   UUID NOT NULL REFERENCES camera(id) ON DELETE CASCADE,
    site_id     UUID NOT NULL REFERENCES site(id) ON DELETE CASCADE,
    start_at    TIMESTAMPTZ NOT NULL,
    end_at      TIMESTAMPTZ,
    location    GEOMETRY(POINT, 4326),
    notes       TEXT,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_camera_placement_camera_id ON camera_placement(camera_id);
CREATE INDEX idx_camera_placement_site_id ON camera_placement(site_id);
CREATE INDEX idx_camera_placement_camera_start ON camera_placement(camera_id, start_at);
CREATE INDEX idx_camera_placement_site_start ON camera_placement(site_id, start_at);
CREATE INDEX idx_camera_placement_location ON camera_placement USING GIST (location);

-- =============================================================================
-- image_asset (optional site_id = site where camera was when image was taken)
-- =============================================================================
CREATE TABLE image_asset (
    id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    camera_id   UUID NOT NULL REFERENCES camera(id) ON DELETE CASCADE,
    site_id     UUID REFERENCES site(id) ON DELETE SET NULL,
    file_path   VARCHAR(1024) NOT NULL,
    captured_at TIMESTAMPTZ NOT NULL,
    species     VARCHAR(50),
    sex         VARCHAR(20),
    confidence  NUMERIC(3,2),
    location    GEOMETRY(POINT, 4326),
    temperature NUMERIC(5,2),
    metadata    JSONB,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_image_asset_camera_id ON image_asset(camera_id);
CREATE INDEX idx_image_asset_site_id ON image_asset(site_id);
CREATE INDEX idx_image_asset_captured_at ON image_asset(captured_at);
CREATE INDEX idx_image_asset_species ON image_asset(species);
CREATE INDEX idx_image_asset_location ON image_asset USING GIST (location);
CREATE INDEX idx_image_asset_camera_captured ON image_asset(camera_id, captured_at);

-- =============================================================================
-- weather_observation
-- =============================================================================
CREATE TABLE weather_observation (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    site_id         UUID REFERENCES site(id) ON DELETE SET NULL,
    observed_at     TIMESTAMPTZ NOT NULL,
    temperature     NUMERIC(5,2),
    wind_speed      NUMERIC(5,2),
    wind_direction  INTEGER,
    precipitation   NUMERIC(6,2),
    metadata        JSONB,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_weather_site_id ON weather_observation(site_id);
CREATE INDEX idx_weather_observed_at ON weather_observation(observed_at);
CREATE INDEX idx_weather_site_observed ON weather_observation(site_id, observed_at);

-- =============================================================================
-- hunt
-- =============================================================================
CREATE TABLE hunt (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    site_id             UUID REFERENCES site(id) ON DELETE SET NULL,
    start_time          TIMESTAMPTZ NOT NULL,
    end_time            TIMESTAMPTZ NOT NULL,
    result              VARCHAR(50),
    species_harvested   VARCHAR(50),
    notes               TEXT,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_hunt_site_id ON hunt(site_id);
CREATE INDEX idx_hunt_start_time ON hunt(start_time);
CREATE INDEX idx_hunt_end_time ON hunt(end_time);

-- =============================================================================
-- hunt_sighting
-- =============================================================================
CREATE TABLE hunt_sighting (
    id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    hunt_id     UUID NOT NULL REFERENCES hunt(id) ON DELETE CASCADE,
    species     VARCHAR(50),
    sex         VARCHAR(20),
    count       INTEGER,
    image_id    UUID REFERENCES image_asset(id) ON DELETE SET NULL,
    geom        GEOMETRY(POINT, 4326),
    notes       TEXT,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_hunt_sighting_hunt_id ON hunt_sighting(hunt_id);
CREATE INDEX idx_hunt_sighting_image_id ON hunt_sighting(image_id);
CREATE INDEX idx_hunt_sighting_geom ON hunt_sighting USING GIST (geom);
