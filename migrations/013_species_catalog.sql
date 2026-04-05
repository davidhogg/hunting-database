-- Global species reference table; image_asset and hunt_animal use species_id FK.
-- Curation via new migrations / seed only (no app CRUD).
-- If this script was interrupted (e.g. RDS disconnect), use 014_species_catalog_idempotent.sql instead of re-running 013.

CREATE TABLE species (
    id UUID PRIMARY KEY,
    code TEXT NOT NULL UNIQUE,
    display_name TEXT NOT NULL,
    category TEXT NOT NULL CHECK (category IN ('mammal', 'bird', 'other')),
    sort_order INTEGER NOT NULL DEFAULT 0,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Fixed UUIDs for reproducible backfills and tests.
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
    ('b1111111-1111-4111-8111-111111110099'::uuid, 'other', 'Other', 'other', 99999);

ALTER TABLE image_asset ADD COLUMN species_id UUID REFERENCES species(id) ON DELETE RESTRICT;
ALTER TABLE hunt_animal ADD COLUMN species_id UUID REFERENCES species(id) ON DELETE RESTRICT;

UPDATE image_asset ia
SET species_id = (SELECT id FROM species WHERE code = 'raccoon')
WHERE ia.species IS NOT NULL
  AND LOWER(REPLACE(TRIM(ia.species), ' ', '_')) = 'racoon';

UPDATE hunt_animal ha
SET species_id = (SELECT id FROM species WHERE code = 'raccoon')
WHERE ha.species IS NOT NULL
  AND LOWER(REPLACE(TRIM(ha.species), ' ', '_')) = 'racoon';

UPDATE image_asset ia
SET species_id = s.id
FROM species s
WHERE ia.species_id IS NULL
  AND LOWER(REPLACE(TRIM(COALESCE(ia.species, '')), ' ', '_')) = s.code;

UPDATE hunt_animal ha
SET species_id = s.id
FROM species s
WHERE ha.species_id IS NULL
  AND ha.species IS NOT NULL
  AND LOWER(REPLACE(TRIM(ha.species), ' ', '_')) = s.code;

UPDATE image_asset
SET species_id = (SELECT id FROM species WHERE code = 'other')
WHERE species_id IS NULL;

UPDATE hunt_animal
SET species_id = (SELECT id FROM species WHERE code = 'other')
WHERE species_id IS NULL;

ALTER TABLE image_asset ALTER COLUMN species_id SET NOT NULL;
ALTER TABLE hunt_animal ALTER COLUMN species_id SET NOT NULL;

ALTER TABLE image_asset DROP COLUMN species;
ALTER TABLE hunt_animal DROP COLUMN species;

CREATE INDEX idx_image_asset_species_id ON image_asset(species_id);

ALTER TABLE species ENABLE ROW LEVEL SECURITY;
CREATE POLICY species_select_all ON species FOR SELECT USING (true);
