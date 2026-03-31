-- Mirror of database/migrations/012_hunt_animal_weather_recovery.sql for hunting-database repo.
--
-- Recovery / idempotent completion for migration 011 (hunt_animal + hunt weather FKs).
--
-- Use on AWS RDS (or any DB) if 011 partially applied — e.g. session dropped so you ended up with
-- `hunt_animal` but no `kind` column, failed harvest INSERT, and failed constraint rename.
--
-- Safe to run on a DB that already fully applied 011 (most steps no-op).
-- Run in psql as a single file; for large tables consider: SET lock_timeout = '30s'; SET statement_timeout = '10min';

-- -----------------------------------------------------------------------------
-- 1) Ensure child table is named hunt_animal and has `kind`
-- -----------------------------------------------------------------------------
DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM information_schema.tables
        WHERE table_schema = 'public' AND table_name = 'hunt_animal'
    ) THEN
        IF NOT EXISTS (
            SELECT 1 FROM information_schema.columns
            WHERE table_schema = 'public' AND table_name = 'hunt_animal' AND column_name = 'kind'
        ) THEN
            ALTER TABLE hunt_animal
                ADD COLUMN kind VARCHAR(20) NOT NULL DEFAULT 'sighting';
        END IF;
    ELSIF EXISTS (
        SELECT 1 FROM information_schema.tables
        WHERE table_schema = 'public' AND table_name = 'hunt_sighting'
    ) THEN
        IF NOT EXISTS (
            SELECT 1 FROM information_schema.columns
            WHERE table_schema = 'public' AND table_name = 'hunt_sighting' AND column_name = 'kind'
        ) THEN
            ALTER TABLE hunt_sighting
                ADD COLUMN kind VARCHAR(20) NOT NULL DEFAULT 'sighting';
        END IF;
    ELSE
        RAISE EXCEPTION 'Recovery: neither public.hunt_animal nor public.hunt_sighting exists';
    END IF;
END $$;

-- Rename legacy table if the rename step never ran
ALTER TABLE IF EXISTS hunt_sighting RENAME TO hunt_animal;

-- Indexes: rename only if old names still exist (after rename, table is hunt_animal)
ALTER INDEX IF EXISTS idx_hunt_sighting_hunt_id RENAME TO idx_hunt_animal_hunt_id;
ALTER INDEX IF EXISTS idx_hunt_sighting_image_id RENAME TO idx_hunt_animal_image_id;
ALTER INDEX IF EXISTS idx_hunt_sighting_geom RENAME TO idx_hunt_animal_geom;
ALTER INDEX IF EXISTS idx_hunt_sighting_owner_id RENAME TO idx_hunt_animal_owner_id;

-- Check constraint (idempotent)
ALTER TABLE hunt_animal DROP CONSTRAINT IF EXISTS hunt_sighting_kind_check;
ALTER TABLE hunt_animal DROP CONSTRAINT IF EXISTS hunt_animal_kind_check;
ALTER TABLE hunt_animal
    ADD CONSTRAINT hunt_animal_kind_check CHECK (kind IN ('sighting', 'harvest'));

-- -----------------------------------------------------------------------------
-- 2) Backfill harvest rows from legacy hunt.species_harvested, then drop column
-- -----------------------------------------------------------------------------
DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM information_schema.columns
        WHERE table_schema = 'public'
          AND table_name = 'hunt'
          AND column_name = 'species_harvested'
    ) THEN
        INSERT INTO hunt_animal (hunt_id, species, sex, count, image_id, notes, owner_id, kind)
        SELECT h.id,
               h.species_harvested,
               NULL,
               1,
               NULL,
               NULL,
               h.owner_id,
               'harvest'
        FROM hunt h
        WHERE h.species_harvested IS NOT NULL
          AND btrim(h.species_harvested) <> ''
          AND NOT EXISTS (
              SELECT 1
              FROM hunt_animal ha
              WHERE ha.hunt_id = h.id
                AND ha.kind = 'harvest'
                AND ha.species IS NOT DISTINCT FROM h.species_harvested
          );

        ALTER TABLE hunt DROP COLUMN species_harvested;
    END IF;
END $$;

-- -----------------------------------------------------------------------------
-- 3) Weather FKs on hunt (no-op if already present)
-- -----------------------------------------------------------------------------
ALTER TABLE hunt
    ADD COLUMN IF NOT EXISTS weather_observation_start_id UUID REFERENCES weather_observation (id) ON DELETE SET NULL,
    ADD COLUMN IF NOT EXISTS weather_observation_end_id UUID REFERENCES weather_observation (id) ON DELETE SET NULL;

CREATE INDEX IF NOT EXISTS idx_hunt_weather_obs_start ON hunt (weather_observation_start_id);
CREATE INDEX IF NOT EXISTS idx_hunt_weather_obs_end ON hunt (weather_observation_end_id);
