-- Mirror of database/migrations/011_hunt_animal_weather.sql for hunting-database repo.
-- Requires hunt / hunt_sighting owner_id (multi-user migration) when using INSERT backfill.

-- 1) Kind column
ALTER TABLE hunt_sighting
    ADD COLUMN IF NOT EXISTS kind VARCHAR(20) NOT NULL DEFAULT 'sighting';

ALTER TABLE hunt_sighting DROP CONSTRAINT IF EXISTS hunt_sighting_kind_check;
ALTER TABLE hunt_sighting
    ADD CONSTRAINT hunt_sighting_kind_check CHECK (kind IN ('sighting', 'harvest'));

-- 2) Backfill harvest (requires hunt.owner_id and species_harvested — skip if column missing)
INSERT INTO hunt_sighting (hunt_id, species, sex, count, image_id, notes, owner_id, kind)
SELECT h.id, h.species_harvested, NULL, 1, NULL, NULL, h.owner_id, 'harvest'
FROM hunt h
WHERE h.species_harvested IS NOT NULL AND trim(h.species_harvested) <> '';

ALTER TABLE hunt DROP COLUMN IF EXISTS species_harvested;

ALTER TABLE hunt
    ADD COLUMN IF NOT EXISTS weather_observation_start_id UUID REFERENCES weather_observation(id) ON DELETE SET NULL,
    ADD COLUMN IF NOT EXISTS weather_observation_end_id UUID REFERENCES weather_observation(id) ON DELETE SET NULL;

CREATE INDEX IF NOT EXISTS idx_hunt_weather_obs_start ON hunt(weather_observation_start_id);
CREATE INDEX IF NOT EXISTS idx_hunt_weather_obs_end ON hunt(weather_observation_end_id);

ALTER TABLE hunt_sighting RENAME TO hunt_animal;

ALTER INDEX idx_hunt_sighting_hunt_id RENAME TO idx_hunt_animal_hunt_id;
ALTER INDEX idx_hunt_sighting_image_id RENAME TO idx_hunt_animal_image_id;
ALTER INDEX idx_hunt_sighting_geom RENAME TO idx_hunt_animal_geom;

ALTER TABLE hunt_animal RENAME CONSTRAINT hunt_sighting_kind_check TO hunt_animal_kind_check;
