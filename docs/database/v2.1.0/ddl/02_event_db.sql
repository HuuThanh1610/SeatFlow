-- SeatFlow Event Service — event_db (Database Design v2.1.0)
CREATE EXTENSION IF NOT EXISTS pgcrypto;

CREATE TABLE organizer_accounts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name VARCHAR(200) NOT NULL,
    legal_name VARCHAR(240),
    status VARCHAR(20) NOT NULL DEFAULT 'ACTIVE'
        CHECK (status IN ('ACTIVE','SUSPENDED','CLOSED')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE organizer_memberships (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organizer_id UUID NOT NULL REFERENCES organizer_accounts(id) ON DELETE CASCADE,
    user_id UUID NOT NULL, -- Identity Service UUID; no cross-DB FK
    organizer_role VARCHAR(30) NOT NULL CHECK (organizer_role IN ('OWNER','ADMIN','EDITOR','VIEWER')),
    status VARCHAR(20) NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE','INVITED','REVOKED')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (organizer_id, user_id)
);
CREATE INDEX idx_organizer_memberships_user ON organizer_memberships(user_id);

CREATE TABLE events (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organizer_id UUID NOT NULL REFERENCES organizer_accounts(id) ON DELETE RESTRICT,
    slug VARCHAR(220) NOT NULL UNIQUE,
    title VARCHAR(240) NOT NULL,
    description TEXT,
    status VARCHAR(20) NOT NULL DEFAULT 'DRAFT'
        CHECK (status IN ('DRAFT','PUBLISHED','CANCELLED','COMPLETED')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_events_organizer_status ON events(organizer_id, status);

CREATE TABLE shows (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    event_id UUID NOT NULL REFERENCES events(id) ON DELETE RESTRICT,
    venue_id UUID NOT NULL, -- Venue Service UUID
    venue_layout_version_id UUID NOT NULL, -- immutable Venue layout version UUID
    starts_at TIMESTAMPTZ NOT NULL,
    ends_at TIMESTAMPTZ,
    status VARCHAR(24) NOT NULL DEFAULT 'DRAFT'
        CHECK (status IN ('DRAFT','PUBLISHED','CANCELLED','COMPLETED')),
    inventory_provisioning_status VARCHAR(20) NOT NULL DEFAULT 'NOT_STARTED'
        CHECK (inventory_provisioning_status IN ('NOT_STARTED','PROVISIONING','READY','FAILED')),
    sale_control_version BIGINT NOT NULL DEFAULT 1 CHECK (sale_control_version > 0),
    version BIGINT NOT NULL DEFAULT 1 CHECK (version > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CHECK (ends_at IS NULL OR ends_at > starts_at)
);
CREATE INDEX idx_shows_event_start ON shows(event_id, starts_at);
CREATE INDEX idx_shows_status_start ON shows(status, starts_at);

CREATE TABLE ticket_tiers (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    show_id UUID NOT NULL REFERENCES shows(id) ON DELETE CASCADE,
    name VARCHAR(100) NOT NULL,
    code VARCHAR(60) NOT NULL,
    price_amount BIGINT NOT NULL CHECK (price_amount >= 0),
    currency CHAR(3) NOT NULL DEFAULT 'VND' CHECK (currency = 'VND'),
    max_per_order SMALLINT NOT NULL CHECK (max_per_order BETWEEN 1 AND 4),
    total_quantity INTEGER CHECK (total_quantity IS NULL OR total_quantity >= 0),
    status VARCHAR(20) NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE','DISABLED')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (show_id, code),
    UNIQUE (id, show_id)
);

CREATE TABLE tier_section_eligibility (
    ticket_tier_id UUID NOT NULL REFERENCES ticket_tiers(id) ON DELETE CASCADE,
    section_id UUID NOT NULL, -- Venue Service section UUID
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (ticket_tier_id, section_id)
);
CREATE INDEX idx_tier_section_section ON tier_section_eligibility(section_id);

CREATE TABLE event_staff_assignments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    event_id UUID NOT NULL REFERENCES events(id) ON DELETE CASCADE,
    show_id UUID REFERENCES shows(id) ON DELETE CASCADE,
    user_id UUID NOT NULL, -- Identity Service UUID
    staff_role VARCHAR(30) NOT NULL CHECK (staff_role IN ('GATE_STAFF','SUPERVISOR','EVENT_ADMIN')),
    status VARCHAR(20) NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE','REVOKED')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (event_id, show_id, user_id, staff_role)
);
CREATE INDEX idx_event_staff_user ON event_staff_assignments(user_id, status);

CREATE TABLE show_sale_windows (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    show_id UUID NOT NULL REFERENCES shows(id) ON DELETE CASCADE,
    sales_start_at TIMESTAMPTZ NOT NULL,
    sales_end_at TIMESTAMPTZ NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CHECK (sales_end_at > sales_start_at),
    UNIQUE (show_id)
);

CREATE TABLE outbox_events (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    aggregate_type VARCHAR(100) NOT NULL,
    aggregate_id UUID NOT NULL,
    event_type VARCHAR(160) NOT NULL,
    event_version INTEGER NOT NULL DEFAULT 1 CHECK (event_version > 0),
    payload JSONB NOT NULL,
    occurred_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    published_at TIMESTAMPTZ,
    publish_attempts INTEGER NOT NULL DEFAULT 0 CHECK (publish_attempts >= 0),
    last_error TEXT
);
CREATE INDEX idx_event_outbox_unpublished ON outbox_events(occurred_at) WHERE published_at IS NULL;

CREATE TABLE inbox_messages (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    consumer_name VARCHAR(160) NOT NULL,
    message_id UUID NOT NULL,
    event_type VARCHAR(160) NOT NULL,
    received_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    processed_at TIMESTAMPTZ,
    processing_error TEXT,
    UNIQUE (consumer_name, message_id)
);
CREATE INDEX idx_event_inbox_unprocessed ON inbox_messages(received_at) WHERE processed_at IS NULL;
