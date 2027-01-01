-- ADR-0013: Keycloak owns credentials, sessions, and realm roles.
DROP TABLE IF EXISTS refresh_token_sessions;
DROP TABLE IF EXISTS user_roles;
DROP TABLE IF EXISTS roles;

ALTER TABLE users DROP COLUMN IF EXISTS password_hash;
ALTER TABLE users ALTER COLUMN id DROP DEFAULT;
