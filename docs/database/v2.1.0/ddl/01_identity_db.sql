-- SeatFlow Identity Service — identity_db
-- v2.1.0 baseline amended by ADR-0013 (2027-01-01).
-- Flyway V001 created the original four tables. V002 drops credential/role/session tables.
-- users.id equals Keycloak sub. Keycloak owns passwords, sessions, and realm roles.
CREATE EXTENSION IF NOT EXISTS pgcrypto;

CREATE TABLE users (
    id UUID PRIMARY KEY,
    email VARCHAR(320) NOT NULL,
    display_name VARCHAR(160) NOT NULL,
    status VARCHAR(20) NOT NULL DEFAULT 'ACTIVE'
        CHECK (status IN ('ACTIVE','LOCKED','DISABLED','PENDING_VERIFICATION')),
    email_verified_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT uq_users_email UNIQUE (email)
);
