-- Soft-delete support for image recoverability.
ALTER TABLE image_asset
    ADD COLUMN IF NOT EXISTS deleted_at TIMESTAMPTZ;

CREATE INDEX IF NOT EXISTS idx_image_asset_deleted_at ON image_asset(deleted_at);
