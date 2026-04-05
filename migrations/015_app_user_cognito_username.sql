-- Cognito admin APIs (AdminDeleteUser, AdminUpdateUserAttributes) use the pool
-- "Username" identifier, which may differ from the JWT `sub` claim. Store both.
ALTER TABLE app_user ADD COLUMN IF NOT EXISTS cognito_username VARCHAR(255);

UPDATE app_user
SET cognito_username = cognito_sub
WHERE cognito_username IS NULL AND cognito_sub IS NOT NULL AND cognito_sub <> '';

CREATE UNIQUE INDEX IF NOT EXISTS uq_app_user_cognito_username
  ON app_user (cognito_username)
  WHERE cognito_username IS NOT NULL;
