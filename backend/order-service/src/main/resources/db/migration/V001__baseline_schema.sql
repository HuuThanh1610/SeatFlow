-- SeatFlow Order Service — order_db (Database Design v2.1.0)
CREATE EXTENSION IF NOT EXISTS pgcrypto;

CREATE TABLE orders (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL,
    show_id UUID NOT NULL,
    reservation_id UUID NOT NULL UNIQUE,
    status VARCHAR(40) NOT NULL DEFAULT 'PENDING_PAYMENT'
        CHECK (status IN (
            'PENDING_PAYMENT','PAYMENT_PROCESSING','CANCEL_PENDING',
            'PAYMENT_RECONCILIATION_REQUIRED','CONFIRMED','PAYMENT_FAILED',
            'EXPIRED','CANCELLED','COMPENSATING','COMPENSATED'
        )),
    ticket_issuance_status VARCHAR(16) NOT NULL DEFAULT 'PENDING'
        CHECK (ticket_issuance_status IN ('PENDING','ISSUED','FAILED')),
    subtotal_amount BIGINT NOT NULL CHECK (subtotal_amount >= 0),
    total_amount BIGINT NOT NULL CHECK (total_amount >= 0),
    currency CHAR(3) NOT NULL DEFAULT 'VND' CHECK (currency = 'VND'),
    version BIGINT NOT NULL DEFAULT 1 CHECK (version > 0),
    confirmed_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CHECK (ticket_issuance_status = 'PENDING' OR status = 'CONFIRMED')
);
CREATE INDEX idx_orders_user_created ON orders(user_id, created_at DESC);
CREATE INDEX idx_orders_status_created ON orders(status, created_at);

CREATE TABLE order_items (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    order_id UUID NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
    reservation_item_id UUID NOT NULL,
    show_id UUID NOT NULL,
    show_seat_id UUID NOT NULL,
    venue_seat_id UUID NOT NULL,
    ticket_tier_id UUID NOT NULL,
    seat_label VARCHAR(60),
    unit_price BIGINT NOT NULL CHECK (unit_price >= 0),
    currency CHAR(3) NOT NULL DEFAULT 'VND' CHECK (currency = 'VND'),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (order_id, reservation_item_id),
    UNIQUE (order_id, show_seat_id)
);
CREATE INDEX idx_order_items_order ON order_items(order_id);

CREATE TABLE checkout_sagas (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    order_id UUID NOT NULL UNIQUE REFERENCES orders(id) ON DELETE CASCADE,
    reservation_id UUID NOT NULL,
    payment_intent_id UUID,
    current_step VARCHAR(60),
    protection_id UUID,
    cancellation_requested BOOLEAN NOT NULL DEFAULT FALSE,
    checkout_finalization VARCHAR(32) NOT NULL DEFAULT 'OPEN'
        CHECK (checkout_finalization IN (
            'OPEN','CONFIRM_COMMITTED','RELEASE_COMMITTED',
            'EXPIRE_COMMITTED','COMPENSATION_COMMITTED'
        )),
    finalization_reason VARCHAR(32)
        CHECK (finalization_reason IS NULL OR finalization_reason IN (
            'USER_CANCELLED','PAYMENT_FAILED','HOLD_DEADLINE_REACHED'
        )),
    refund_status VARCHAR(16)
        CHECK (refund_status IS NULL OR refund_status IN ('PENDING','SUCCEEDED','FAILED','UNKNOWN')),
    reservation_release_status VARCHAR(16) NOT NULL DEFAULT 'PENDING'
        CHECK (reservation_release_status IN ('PENDING','COMPLETED','PARTIAL')),
    active_payment_anomaly_id UUID,
    payment_anomaly_status VARCHAR(16) NOT NULL DEFAULT 'NONE'
        CHECK (payment_anomaly_status IN ('NONE','OPEN','RESOLVED')),
    last_permit_id UUID,
    version BIGINT NOT NULL DEFAULT 1 CHECK (version > 0),
    started_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    completed_at TIMESTAMPTZ,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CHECK (
        (checkout_finalization IN ('OPEN','CONFIRM_COMMITTED','COMPENSATION_COMMITTED') AND finalization_reason IS NULL)
        OR (checkout_finalization = 'RELEASE_COMMITTED' AND finalization_reason IN ('USER_CANCELLED','PAYMENT_FAILED'))
        OR (checkout_finalization = 'EXPIRE_COMMITTED' AND finalization_reason = 'HOLD_DEADLINE_REACHED')
    ),
    CHECK (
        (payment_anomaly_status = 'OPEN' AND active_payment_anomaly_id IS NOT NULL)
        OR (payment_anomaly_status IN ('NONE','RESOLVED') AND active_payment_anomaly_id IS NULL)
    )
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

CREATE TABLE checkout_saga_reconciliations (
    reconciliation_id UUID PRIMARY KEY,
    saga_id UUID NOT NULL REFERENCES checkout_sagas(id) ON DELETE CASCADE,
    payment_intent_id UUID NOT NULL,
    payment_attempt_id UUID NOT NULL,
    payment_operation VARCHAR(16) NOT NULL
        CHECK (payment_operation IN ('AUTHORIZE','CAPTURE','VOID','REFUND')),
    status VARCHAR(16) NOT NULL CHECK (status IN ('PENDING','RESOLVED')),
    mark_accepted BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    resolved_at TIMESTAMPTZ
);
CREATE UNIQUE INDEX uq_saga_reconciliation_pending
    ON checkout_saga_reconciliations(saga_id)
    WHERE status = 'PENDING';
CREATE INDEX idx_saga_reconciliations_attempt ON checkout_saga_reconciliations(payment_attempt_id);

CREATE TABLE anomaly_inventory_cleanups (
    anomaly_id UUID PRIMARY KEY,
    saga_id UUID NOT NULL REFERENCES checkout_sagas(id) ON DELETE CASCADE,
    order_id UUID NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
    reservation_id UUID NOT NULL,
    status VARCHAR(16) NOT NULL CHECK (status IN ('PENDING','COMPLETED','NOT_REQUIRED')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_anomaly_cleanups_order ON anomaly_inventory_cleanups(order_id, status);

CREATE TABLE order_idempotency (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    caller_id VARCHAR(80) NOT NULL,
    command_scope VARCHAR(80) NOT NULL,
    idempotency_key VARCHAR(160) NOT NULL,
    request_hash CHAR(64) NOT NULL,
    order_id UUID REFERENCES orders(id) ON DELETE SET NULL,
    response_status SMALLINT,
    response_body JSONB,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (caller_id, command_scope, idempotency_key)
);

CREATE TABLE order_history (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    order_id UUID NOT NULL REFERENCES orders(id) ON DELETE RESTRICT,
    from_status VARCHAR(40),
    to_status VARCHAR(40) NOT NULL,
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
