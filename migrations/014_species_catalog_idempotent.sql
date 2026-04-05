-- Idempotent species catalog migration (safe to re-run on RDS after a failed 013).
--
-- Use when: connection dropped mid-script, or statements were re-run from the middle and
-- the database is in an inconsistent state — but public.image_asset and public.hunt_animal
-- still have the legacy `species` column OR already have a completed `species_id` migration.
--
-- If BOTH `species` and `species_id` are missing on image_asset (or hunt_animal), stop:
-- restore from an RDS snapshot / backup taken before the migration, then run this file (or 013).
--
-- Run with: psql ... -v ON_ERROR_STOP=1 -f 014_species_catalog_idempotent.sql

-- -----------------------------------------------------------------------------
-- Fail fast if a table lost both legacy and new columns (needs restore, not SQL).
-- -----------------------------------------------------------------------------
DO $$
DECLARE
  ia_species boolean;
  ia_sid boolean;
  ha_species boolean;
  ha_sid boolean;
BEGIN
  SELECT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'image_asset' AND column_name = 'species'
  ) INTO ia_species;
  SELECT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'image_asset' AND column_name = 'species_id'
  ) INTO ia_sid;
  SELECT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'hunt_animal' AND column_name = 'species'
  ) INTO ha_species;
  SELECT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'hunt_animal' AND column_name = 'species_id'
  ) INTO ha_sid;

  IF NOT ia_species AND NOT ia_sid THEN
    RAISE EXCEPTION 'public.image_asset has neither species nor species_id; restore from backup/snapshot then retry.';
  END IF;
  IF NOT ha_species AND NOT ha_sid THEN
    RAISE EXCEPTION 'public.hunt_animal has neither species nor species_id; restore from backup/snapshot then retry.';
  END IF;
END $$;

CREATE TABLE IF NOT EXISTS species (
    id UUID PRIMARY KEY,
    code TEXT NOT NULL UNIQUE,
    display_name TEXT NOT NULL,
    category TEXT NOT NULL CHECK (category IN ('mammal', 'bird', 'other')),
    sort_order INTEGER NOT NULL DEFAULT 0,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

INSERT INTO species (id, code, display_name, category, sort_order) VALUES
    ('b1111111-1111-4111-8111-111111110001'::uuid, 'deer', 'Deer', 'mammal', 10),
    ('b1111111-1111-4111-8111-111111110002'::uuid, 'moose', 'Moose', 'mammal', 20),
    ('b1111111-1111-4111-8111-111111110003'::uuid, 'bear', 'Bear', 'mammal', 30),
    ('b1111111-1111-4111-8111-111111110004'::uuid, 'wolf', 'Wolf', 'mammal', 40),
    ('b1111111-1111-4111-8111-111111110005'::uuid, 'coyote', 'Coyote', 'mammal', 50),
    ('b1111111-1111-4111-8111-111111110006'::uuid, 'fox', 'Fox', 'mammal', 60),
    ('b1111111-1111-4111-8111-111111110007'::uuid, 'fisher', 'Fisher', 'mammal', 70),
    ('b1111111-1111-4111-8111-111111110008'::uuid, 'raccoon', 'Raccoon', 'mammal', 80),
    ('b1111111-1111-4111-8111-111111110009'::uuid, 'porcupine', 'Porcupine', 'mammal', 90),
    ('b1111111-1111-4111-8111-111111110010'::uuid, 'squirrel', 'Squirrel', 'mammal', 100),
    ('b1111111-1111-4111-8111-111111110011'::uuid, 'turkey', 'Turkey', 'bird', 200),
    ('b1111111-1111-4111-8111-111111110012'::uuid, 'quail', 'Quail', 'bird', 210),
    ('b1111111-1111-4111-8111-111111110013'::uuid, 'duck', 'Duck', 'bird', 220),
    ('b1111111-1111-4111-8111-111111110014'::uuid, 'blue_jay', 'Blue Jay', 'bird', 230),
    ('b1111111-1111-4111-8111-111111110099'::uuid, 'other', 'Other', 'other', 99999)
ON CONFLICT (code) DO NOTHING;

ALTER TABLE image_asset ADD COLUMN IF NOT EXISTS species_id UUID;
ALTER TABLE hunt_animal ADD COLUMN IF NOT EXISTS species_id UUID;

DO $$
BEGIN
  ALTER TABLE image_asset
    ADD CONSTRAINT image_asset_species_id_fkey FOREIGN KEY (species_id) REFERENCES species(id) ON DELETE RESTRICT;
EXCEPTION
  WHEN duplicate_object THEN NULL;
END $$;

DO $$
BEGIN
  ALTER TABLE hunt_animal
    ADD CONSTRAINT hunt_animal_species_id_fkey FOREIGN KEY (species_id) REFERENCES species(id) ON DELETE RESTRICT;
EXCEPTION
  WHEN duplicate_object THEN NULL;
END $$;

-- Typo legacy → raccoon (only if legacy column still present)
DO $$
BEGIN
  IF EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'image_asset' AND column_name = 'species'
  ) THEN
    UPDATE image_asset ia
    SET species_id = (SELECT id FROM species WHERE code = 'raccoon')
    WHERE ia.species IS NOT NULL
      AND LOWER(REPLACE(TRIM(ia.species), ' ', '_')) = 'racoon';
  END IF;
END $$;

DO $$
BEGIN
  IF EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'hunt_animal' AND column_name = 'species'
  ) THEN
    UPDATE hunt_animal ha
    SET species_id = (SELECT id FROM species WHERE code = 'raccoon')
    WHERE ha.species IS NOT NULL
      AND LOWER(REPLACE(TRIM(ha.species), ' ', '_')) = 'racoon';
  END IF;
END $$;

DO $$
BEGIN
  IF EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'image_asset' AND column_name = 'species'
  ) THEN
    UPDATE image_asset ia
    SET species_id = s.id
    FROM species s
    WHERE ia.species_id IS NULL
      AND LOWER(REPLACE(TRIM(COALESCE(ia.species, '')), ' ', '_')) = s.code;
  END IF;
END $$;

DO $$
BEGIN
  IF EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'hunt_animal' AND column_name = 'species'
  ) THEN
    UPDATE hunt_animal ha
    SET species_id = s.id
    FROM species s
    WHERE ha.species_id IS NULL
      AND ha.species IS NOT NULL
      AND LOWER(REPLACE(TRIM(ha.species), ' ', '_')) = s.code;
  END IF;
END $$;

UPDATE image_asset
SET species_id = (SELECT id FROM species WHERE code = 'other')
WHERE species_id IS NULL;

UPDATE hunt_animal
SET species_id = (SELECT id FROM species WHERE code = 'other')
WHERE species_id IS NULL;

ALTER TABLE image_asset ALTER COLUMN species_id SET NOT NULL;
ALTER TABLE hunt_animal ALTER COLUMN species_id SET NOT NULL;

ALTER TABLE image_asset DROP COLUMN IF EXISTS species;
ALTER TABLE hunt_animal DROP COLUMN IF EXISTS species;

CREATE INDEX IF NOT EXISTS idx_image_asset_species_id ON image_asset(species_id);

ALTER TABLE species ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS species_select_all ON species;
CREATE POLICY species_select_all ON species FOR SELECT USING (true);
