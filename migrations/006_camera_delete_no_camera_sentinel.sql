-- Legacy/schema mirror: prevent image row cascade when deleting camera.
DO $$
DECLARE
    fk_name text;
BEGIN
    SELECT tc.constraint_name
      INTO fk_name
      FROM information_schema.table_constraints tc
      JOIN information_schema.key_column_usage kcu
        ON tc.constraint_name = kcu.constraint_name
       AND tc.table_schema = kcu.table_schema
     WHERE tc.table_name = 'image_asset'
       AND tc.constraint_type = 'FOREIGN KEY'
       AND kcu.column_name = 'camera_id'
     LIMIT 1;

    IF fk_name IS NOT NULL THEN
        EXECUTE format('ALTER TABLE image_asset DROP CONSTRAINT %I', fk_name);
    END IF;
END $$;

ALTER TABLE image_asset
    ADD CONSTRAINT image_asset_camera_id_fkey
    FOREIGN KEY (camera_id) REFERENCES camera(id) ON DELETE RESTRICT;
