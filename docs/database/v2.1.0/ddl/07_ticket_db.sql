-- SeatFlow Ticket Service — ticket_db (Database Design v2.1.0)
CREATE EXTENSION IF NOT EXISTS pgcrypto;

CREATE TABLE tickets (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    order_id UUID NOT NULL, -- Order Service UUID
    order_item_id UUID NOT NULL UNIQUE, -- one ticket per order item
    user_id UUID NOT NULL,
    event_id UUID NOT NULL,
    show_id UUID NOT NULL,
    show_seat_id UUID NOT NULL, -- Reservation Service UUID; no cross-DB FK
    venue_seat_id UUID NOT NULL,
    ticket_tier_id UUID NOT NULL,
    status VARCHAR(16) NOT NULL DEFAULT 'ACTIVE'
        CHECK (status IN ('ACTIVE','USED','VOIDED')),
    replaces_ticket_id UUID REFERENCES tickets(id) ON DELETE RESTRICT,
    issued_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    used_at TIMESTAMPTZ,
    voided_at TIMESTAMPTZ,
    CHECK ((status = 'USED' AND used_at IS NOT NULL) OR status <> 'USED'),
    CHECK ((status = 'VOIDED' AND voided_at IS NOT NULL) OR status <> 'VOIDED')
);
CREATE UNIQUE INDEX uq_active_ticket_per_show_seat
    ON tickets (show_seat_id)
    WHERE status = 'ACTIVE';
CREATE INDEX idx_tickets_user_issued ON tickets(user_id, issued_at DESC);
CREATE INDEX idx_tickets_show_status ON tickets(show_id, status);

CREATE TABLE ticket_qr_credentials (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    ticket_id UUID NOT NULL UNIQUE REFERENCES tickets(id) ON DELETE CASCADE,
    token_hash CHAR(64) NOT NULL UNIQUE,
    status VARCHAR(16) NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE','REVOKED')),
    issued_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    revoked_at TIMESTAMPTZ
);

CREATE TABLE check_ins (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    ticket_id UUID NOT NULL UNIQUE REFERENCES tickets(id) ON DELETE RESTRICT,
    show_id UUID NOT NULL,
    venue_gate_id UUID NOT NULL, -- Venue Service UUID
    staff_user_id UUID NOT NULL, -- Identity Service UUID
    checked_in_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    result VARCHAR(16) NOT NULL DEFAULT 'ACCEPTED' CHECK (result = 'ACCEPTED')
);
CREATE UNIQUE INDEX uq_successful_checkin_per_ticket ON check_ins (ticket_id);
CREATE INDEX idx_checkins_show_time ON check_ins(show_id, checked_in_at);

CREATE TABLE check_in_attempts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    ticket_id UUID REFERENCES tickets(id) ON DELETE SET NULL,
    show_id UUID NOT NULL,
    venue_gate_id UUID,
    staff_user_id UUID NOT NULL,
    outcome VARCHAR(24) NOT NULL
        CHECK (outcome IN ('ACCEPTED','ALREADY_USED','INVALID_TOKEN','VOIDED','WRONG_SHOW','UNAUTHORIZED','OUTSIDE_WINDOW')),
    attempted_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    request_id UUID
);
CREATE INDEX idx_checkin_attempts_show_time ON check_in_attempts(show_id, attempted_at DESC);

CREATE TABLE ticket_history (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    ticket_id UUID NOT NULL REFERENCES tickets(id) ON DELETE RESTRICT,
    from_status VARCHAR(16),
    to_status VARCHAR(16) NOT NULL,
    reason_code VARCHAR(80),
    actor_user_id UUID,
    occurred_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    metadata JSONB NOT NULL DEFAULT '{}'::jsonb
);
CREATE INDEX idx_ticket_history_ticket_time ON ticket_history(ticket_id, occurred_at DESC);

CREATE TABLE ticket_idempotency (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    caller_id VARCHAR(80) NOT NULL,
    command_scope VARCHAR(80) NOT NULL,
    idempotency_key VARCHAR(160) NOT NULL,
    request_hash CHAR(64) NOT NULL,
    ticket_id UUID REFERENCES tickets(id) ON DELETE SET NULL,
    response_status SMALLINT,
    response_body JSONB,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (caller_id, command_scope, idempotency_key)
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
CREATE INDEX idx_ticket_outbox_unpublished ON outbox_events(occurred_at) WHERE published_at IS NULL;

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
CREATE INDEX idx_ticket_inbox_unprocessed ON inbox_messages(received_at) WHERE processed_at IS NULL;
