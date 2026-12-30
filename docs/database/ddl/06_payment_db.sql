-- SeatFlow Payment Service — payment_db
CREATE EXTENSION IF NOT EXISTS pgcrypto;

CREATE TABLE payment_intents (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    order_id UUID NOT NULL UNIQUE, -- Order Service UUID
    user_id UUID NOT NULL,
    amount NUMERIC(12,2) NOT NULL CHECK (amount >= 0),
    currency CHAR(3) NOT NULL,
    status VARCHAR(20) NOT NULL DEFAULT 'CREATED'
        CHECK (status IN ('CREATED','AUTHORIZED','CAPTURED','FAILED','VOIDED','UNKNOWN')),
    provider_name VARCHAR(80) NOT NULL DEFAULT 'FAKE',
    provider_intent_ref VARCHAR(180) UNIQUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_payment_intents_status ON payment_intents(status, updated_at);

CREATE TABLE payment_attempts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    payment_intent_id UUID NOT NULL REFERENCES payment_intents(id) ON DELETE RESTRICT,
    attempt_type VARCHAR(16) NOT NULL CHECK (attempt_type IN ('AUTHORIZE','CAPTURE','VOID')),
    status VARCHAR(16) NOT NULL CHECK (status IN ('STARTED','SUCCEEDED','FAILED','UNKNOWN')),
    attempt_number INTEGER NOT NULL CHECK (attempt_number > 0),
    idempotency_key VARCHAR(180) NOT NULL UNIQUE,
    provider_reference VARCHAR(180),
    amount NUMERIC(12,2) NOT NULL CHECK (amount >= 0),
    currency CHAR(3) NOT NULL,
    request_payload JSONB,
    response_payload JSONB,
    error_code VARCHAR(100),
    started_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    completed_at TIMESTAMPTZ,
    UNIQUE (payment_intent_id, attempt_type, attempt_number)
);
CREATE INDEX idx_payment_attempts_intent ON payment_attempts(payment_intent_id, started_at DESC);

CREATE TABLE provider_webhook_events (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    provider_name VARCHAR(80) NOT NULL,
    provider_event_id VARCHAR(180) NOT NULL,
    event_type VARCHAR(160) NOT NULL,
    payment_intent_id UUID REFERENCES payment_intents(id) ON DELETE SET NULL,
    payload JSONB NOT NULL,
    received_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    processed_at TIMESTAMPTZ,
    processing_error TEXT,
    UNIQUE (provider_name, provider_event_id)
);
CREATE INDEX idx_provider_webhooks_unprocessed ON provider_webhook_events(received_at)
    WHERE processed_at IS NULL;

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
CREATE INDEX idx_payment_outbox_unpublished ON outbox_events(occurred_at) WHERE published_at IS NULL;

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
CREATE INDEX idx_payment_inbox_unprocessed ON inbox_messages(received_at) WHERE processed_at IS NULL;
