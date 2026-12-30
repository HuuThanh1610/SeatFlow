-- SeatFlow Order Service — order_db
CREATE EXTENSION IF NOT EXISTS pgcrypto;

CREATE TABLE orders (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL,
    show_id UUID NOT NULL,
    reservation_id UUID NOT NULL UNIQUE,
    status VARCHAR(16) NOT NULL DEFAULT 'PENDING'
        CHECK (status IN ('PENDING','CONFIRMED','FAILED','CANCELLED','COMPENSATING')),
    subtotal_amount NUMERIC(12,2) NOT NULL CHECK (subtotal_amount >= 0),
    total_amount NUMERIC(12,2) NOT NULL CHECK (total_amount >= 0),
    currency CHAR(3) NOT NULL,
    confirmed_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_orders_user_created ON orders(user_id, created_at DESC);
CREATE INDEX idx_orders_status_created ON orders(status, created_at);

CREATE TABLE order_items (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    order_id UUID NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
    reservation_item_id UUID NOT NULL,
    show_id UUID NOT NULL,
    venue_seat_id UUID NOT NULL,
    ticket_tier_id UUID NOT NULL,
    unit_price NUMERIC(12,2) NOT NULL CHECK (unit_price >= 0),
    currency CHAR(3) NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (order_id, reservation_item_id),
    UNIQUE (show_id, venue_seat_id)
);
CREATE INDEX idx_order_items_order ON order_items(order_id);

CREATE TABLE checkout_sagas (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    order_id UUID NOT NULL UNIQUE REFERENCES orders(id) ON DELETE CASCADE,
    state VARCHAR(24) NOT NULL DEFAULT 'STARTED'
        CHECK (state IN ('STARTED','RESERVATION_VALIDATED','PAYMENT_AUTHORIZED',
                         'RESERVATION_CONFIRMED','PAYMENT_CAPTURED','COMPLETED',
                         'COMPENSATING','FAILED','RECONCILIATION_REQUIRED')),
    current_step VARCHAR(60),
    version BIGINT NOT NULL DEFAULT 1 CHECK (version > 0),
    started_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    completed_at TIMESTAMPTZ,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE checkout_saga_steps (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    saga_id UUID NOT NULL REFERENCES checkout_sagas(id) ON DELETE CASCADE,
    step_name VARCHAR(60) NOT NULL,
    status VARCHAR(16) NOT NULL CHECK (status IN ('PENDING','IN_PROGRESS','SUCCEEDED','FAILED','UNKNOWN','COMPENSATED')),
    attempt_number INTEGER NOT NULL DEFAULT 1 CHECK (attempt_number > 0),
    idempotency_key VARCHAR(180),
    request_payload JSONB,
    result_payload JSONB,
    error_code VARCHAR(100),
    started_at TIMESTAMPTZ,
    completed_at TIMESTAMPTZ,
    UNIQUE (saga_id, step_name, attempt_number)
);
CREATE INDEX idx_saga_steps_status ON checkout_saga_steps(status);

CREATE TABLE order_idempotency (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL,
    idempotency_key VARCHAR(160) NOT NULL,
    request_hash CHAR(64) NOT NULL,
    order_id UUID REFERENCES orders(id) ON DELETE SET NULL,
    response_status SMALLINT,
    response_body JSONB,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    expires_at TIMESTAMPTZ NOT NULL,
    UNIQUE (user_id, idempotency_key)
);

CREATE TABLE order_history (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    order_id UUID NOT NULL REFERENCES orders(id) ON DELETE RESTRICT,
    from_status VARCHAR(16),
    to_status VARCHAR(16) NOT NULL,
    reason_code VARCHAR(80),
    occurred_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    metadata JSONB NOT NULL DEFAULT '{}'::jsonb
);
CREATE INDEX idx_order_history_order_time ON order_history(order_id, occurred_at DESC);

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
CREATE INDEX idx_order_outbox_unpublished ON outbox_events(occurred_at) WHERE published_at IS NULL;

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
CREATE INDEX idx_order_inbox_unprocessed ON inbox_messages(received_at) WHERE processed_at IS NULL;
