-- SeatFlow Payment Service — payment_db (Database Design v2.1.0)
CREATE EXTENSION IF NOT EXISTS pgcrypto;

CREATE TABLE payment_intents (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    order_id UUID NOT NULL UNIQUE, -- Order Service UUID
    user_id UUID NOT NULL,
    amount BIGINT NOT NULL CHECK (amount >= 0),
    currency CHAR(3) NOT NULL DEFAULT 'VND' CHECK (currency = 'VND'),
    status VARCHAR(32) NOT NULL DEFAULT 'CREATED'
        CHECK (status IN (
            'CREATED','PROCESSING','AUTHORIZED','CAPTURE_PROCESSING','CAPTURED',
            'FAILED','CANCELLED','VOID_PENDING','VOIDED','REQUIRES_RECONCILIATION',
            'REFUND_PENDING','REFUNDED'
        )),
    version BIGINT NOT NULL DEFAULT 1 CHECK (version > 0),
    provider_name VARCHAR(80) NOT NULL DEFAULT 'FAKE',
    provider_intent_ref VARCHAR(180) UNIQUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_payment_intents_status ON payment_intents(status, updated_at);

CREATE TABLE payment_anomalies (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    payment_intent_id UUID NOT NULL REFERENCES payment_intents(id) ON DELETE RESTRICT,
    payment_attempt_id UUID,
    status VARCHAR(16) NOT NULL CHECK (status IN ('OPEN','RESOLVED')),
    reason_code VARCHAR(80) NOT NULL,
    opened_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    resolved_at TIMESTAMPTZ,
    CHECK ((status = 'OPEN' AND resolved_at IS NULL) OR (status = 'RESOLVED' AND resolved_at IS NOT NULL))
);
CREATE UNIQUE INDEX uq_payment_anomaly_open
    ON payment_anomalies(payment_intent_id)
    WHERE status = 'OPEN';

CREATE TABLE payment_attempts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    payment_intent_id UUID NOT NULL REFERENCES payment_intents(id) ON DELETE RESTRICT,
    operation VARCHAR(16) NOT NULL CHECK (operation IN ('AUTHORIZE','CAPTURE','VOID','REFUND')),
    status VARCHAR(16) NOT NULL
        CHECK (status IN ('CREATED','PROCESSING','SUCCEEDED','FAILED','UNKNOWN','CANCELLED')),
    attempt_number INTEGER NOT NULL CHECK (attempt_number > 0),
    workflow_type VARCHAR(32) NOT NULL DEFAULT 'CHECKOUT'
        CHECK (workflow_type IN ('CHECKOUT','ANOMALY_REMEDIATION')),
    anomaly_id UUID REFERENCES payment_anomalies(id) ON DELETE RESTRICT,
    idempotency_key VARCHAR(180) NOT NULL,
    provider_transaction_id VARCHAR(180),
    amount BIGINT NOT NULL CHECK (amount >= 0),
    currency CHAR(3) NOT NULL DEFAULT 'VND' CHECK (currency = 'VND'),
    request_payload JSONB,
    response_payload JSONB,
    error_code VARCHAR(100),
    requested_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    completed_at TIMESTAMPTZ,
    UNIQUE (payment_intent_id, operation, attempt_number),
    UNIQUE (idempotency_key),
    CHECK (
        (workflow_type = 'CHECKOUT' AND anomaly_id IS NULL)
        OR (workflow_type = 'ANOMALY_REMEDIATION' AND anomaly_id IS NOT NULL)
    )
);
CREATE INDEX idx_payment_attempts_intent ON payment_attempts(payment_intent_id, requested_at DESC);
CREATE INDEX idx_payment_attempts_anomaly ON payment_attempts(anomaly_id)
    WHERE anomaly_id IS NOT NULL;

ALTER TABLE payment_anomalies
    ADD CONSTRAINT fk_payment_anomalies_attempt
    FOREIGN KEY (payment_attempt_id) REFERENCES payment_attempts(id) DEFERRABLE INITIALLY DEFERRED;

CREATE TABLE payment_reconciliations (
    reconciliation_id UUID PRIMARY KEY,
    payment_intent_id UUID NOT NULL REFERENCES payment_intents(id) ON DELETE RESTRICT,
    payment_attempt_id UUID NOT NULL UNIQUE REFERENCES payment_attempts(id) ON DELETE RESTRICT,
    operation VARCHAR(16) NOT NULL CHECK (operation IN ('AUTHORIZE','CAPTURE','VOID','REFUND')),
    status VARCHAR(16) NOT NULL CHECK (status IN ('PENDING','RESOLVED')),
    resolved_attempt_status VARCHAR(16)
        CHECK (resolved_attempt_status IS NULL OR resolved_attempt_status IN ('SUCCEEDED','FAILED')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    resolved_at TIMESTAMPTZ,
    CHECK ((status = 'PENDING' AND resolved_at IS NULL) OR (status = 'RESOLVED' AND resolved_at IS NOT NULL))
);

CREATE TABLE payment_anomaly_remediations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    anomaly_id UUID NOT NULL UNIQUE REFERENCES payment_anomalies(id) ON DELETE RESTRICT,
    payment_intent_id UUID NOT NULL REFERENCES payment_intents(id) ON DELETE RESTRICT,
    status VARCHAR(32) NOT NULL
        CHECK (status IN ('OPEN','IN_PROGRESS','REQUIRES_RECONCILIATION','COMPLETED','MANUAL_REVIEW')),
    current_corrective_attempt_id UUID REFERENCES payment_attempts(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE checkout_decision_permits (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    payment_intent_id UUID NOT NULL REFERENCES payment_intents(id) ON DELETE RESTRICT,
    order_id UUID NOT NULL,
    decision VARCHAR(16) NOT NULL CHECK (decision IN ('CONFIRM','RELEASE','EXPIRE')),
    intent_version BIGINT NOT NULL CHECK (intent_version > 0),
    caller_id VARCHAR(80) NOT NULL,
    idempotency_key VARCHAR(160) NOT NULL,
    request_hash CHAR(64) NOT NULL,
    issued_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    expires_at TIMESTAMPTZ NOT NULL,
    UNIQUE (caller_id, idempotency_key)
);
CREATE INDEX idx_checkout_decision_permits_intent
    ON checkout_decision_permits(payment_intent_id, issued_at DESC);

CREATE TABLE payment_idempotency (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    caller_id VARCHAR(80) NOT NULL,
    command_scope VARCHAR(80) NOT NULL,
    idempotency_key VARCHAR(160) NOT NULL,
    request_hash CHAR(64) NOT NULL,
    payment_intent_id UUID REFERENCES payment_intents(id) ON DELETE SET NULL,
    response_status SMALLINT,
    response_body JSONB,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (caller_id, command_scope, idempotency_key)
);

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
