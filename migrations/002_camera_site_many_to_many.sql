-- Hunting App – Migrate from v1.0 to v1.1 (camera–site many-to-many)
-- Run this ONLY if you already applied 001_initial_schema.sql with the OLD schema (camera had site_id and location).
-- New installs should use the updated 001_initial_schema.sql only.

-- Add camera_placement table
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

-- Migrate existing camera data: one placement per camera that had a site_id (use first image or created_at as start_at)
INSERT INTO camera_placement (id, camera_id, site_id, start_at, end_at, location, created_at, updated_at)
SELECT
    gen_random_uuid(),
    c.id,
    c.site_id,
    COALESCE(
        (SELECT MIN(i.captured_at) FROM image_asset i WHERE i.camera_id = c.id),
        c.created_at
    ),
    NULL,
    c.location,
    now(),
    now()
FROM camera c
WHERE c.site_id IS NOT NULL;

-- Add site_id to image_asset
ALTER TABLE image_asset ADD COLUMN IF NOT EXISTS site_id UUID REFERENCES site(id) ON DELETE SET NULL;
CREATE INDEX IF NOT EXISTS idx_image_asset_site_id ON image_asset(site_id);

-- Backfill image_asset.site_id from camera's current site (placement that covers captured_at)
UPDATE image_asset i
SET site_id = (
    SELECT cp.site_id
    FROM camera_placement cp
    WHERE cp.camera_id = i.camera_id
      AND cp.start_at <= i.captured_at
      AND (cp.end_at IS NULL OR cp.end_at >= i.captured_at)
    ORDER BY cp.start_at DESC
    LIMIT 1
)
WHERE i.site_id IS NULL;

-- Drop camera.site_id and camera.location
ALTER TABLE camera DROP CONSTRAINT IF EXISTS camera_site_id_fkey;
DROP INDEX IF EXISTS idx_camera_site_id;
DROP INDEX IF EXISTS idx_camera_location;
ALTER TABLE camera DROP COLUMN IF EXISTS site_id;
ALTER TABLE camera DROP COLUMN IF EXISTS location;
