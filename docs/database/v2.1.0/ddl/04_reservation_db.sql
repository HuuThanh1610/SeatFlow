-- SeatFlow Reservation Service — reservation_db (Database Design v2.1.0)
CREATE EXTENSION IF NOT EXISTS pgcrypto;

CREATE TABLE show_sale_controls (
    show_id UUID PRIMARY KEY, -- Event Service UUID; no cross-DB FK
    event_id UUID NOT NULL,
    show_status VARCHAR(24) NOT NULL
        CHECK (show_status IN ('DRAFT','PUBLISHED','CANCELLED','COMPLETED')),
    inventory_status VARCHAR(20) NOT NULL
        CHECK (inventory_status IN ('NOT_STARTED','PROVISIONING','READY','FAILED')),
    sales_start_at TIMESTAMPTZ,
    sales_end_at TIMESTAMPTZ,
    source_version BIGINT NOT NULL CHECK (source_version > 0),
    source_updated_at TIMESTAMPTZ NOT NULL,
    projected_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CHECK (sales_end_at IS NULL OR sales_start_at IS NULL OR sales_end_at > sales_start_at)
);
CREATE INDEX idx_show_sale_controls_status ON show_sale_controls(show_status, inventory_status);

CREATE TABLE show_seats (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    show_id UUID NOT NULL,
    venue_id UUID NOT NULL,
    venue_layout_version_id UUID NOT NULL,
    venue_seat_id UUID NOT NULL,
    section_id UUID NOT NULL,
    ticket_tier_id UUID, -- Event Service UUID; null only for blocked/non-sellable seats
    status VARCHAR(12) NOT NULL DEFAULT 'AVAILABLE'
        CHECK (status IN ('AVAILABLE','HELD','BOOKED','BLOCKED')),
    current_reservation_id UUID,
    price_amount BIGINT NOT NULL CHECK (price_amount >= 0),
    currency CHAR(3) NOT NULL DEFAULT 'VND' CHECK (currency = 'VND'),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (show_id, venue_seat_id),
    CHECK (
      (status IN ('AVAILABLE','BLOCKED') AND current_reservation_id IS NULL)
      OR (status IN ('HELD','BOOKED') AND current_reservation_id IS NOT NULL)
    ),
    CHECK ((status = 'BLOCKED' AND ticket_tier_id IS NULL) OR
           (status <> 'BLOCKED' AND ticket_tier_id IS NOT NULL))
);
CREATE INDEX idx_show_seats_show_status ON show_seats(show_id, status);
CREATE INDEX idx_show_seats_reservation ON show_seats(current_reservation_id)
    WHERE current_reservation_id IS NOT NULL;
CREATE INDEX idx_show_seats_tier ON show_seats(show_id, ticket_tier_id);

CREATE TABLE reservations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    show_id UUID NOT NULL,
    user_id UUID NOT NULL,
    order_id UUID, -- Order Service UUID; set when checkout starts
    status VARCHAR(32) NOT NULL DEFAULT 'ACTIVE'
        CHECK (status IN ('ACTIVE','CHECKOUT_PENDING','RECONCILIATION_REQUIRED','CONFIRMED','EXPIRED','CANCELLED','RELEASED')),
    expires_at TIMESTAMPTZ NOT NULL,
    extension_count SMALLINT NOT NULL DEFAULT 0 CHECK (extension_count BETWEEN 0 AND 1),
    version BIGINT NOT NULL DEFAULT 1 CHECK (version > 0),
    confirmed_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CHECK (status <> 'ACTIVE' OR order_id IS NULL)
);
CREATE UNIQUE INDEX uq_reservations_order_id ON reservations(order_id) WHERE order_id IS NOT NULL;
CREATE INDEX idx_reservations_expiry ON reservations(expires_at)
    WHERE status = 'ACTIVE';
CREATE INDEX idx_reservations_user_created ON reservations(user_id, created_at DESC);
CREATE INDEX idx_reservations_show_status ON reservations(show_id, status);

ALTER TABLE show_seats
    ADD CONSTRAINT fk_show_seats_current_reservation
    FOREIGN KEY (current_reservation_id) REFERENCES reservations(id) DEFERRABLE INITIALLY DEFERRED;

CREATE TABLE reservation_items (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    reservation_id UUID NOT NULL REFERENCES reservations(id) ON DELETE CASCADE,
    show_seat_id UUID NOT NULL REFERENCES show_seats(id) ON DELETE RESTRICT,
    venue_seat_id UUID NOT NULL,
    ticket_tier_id UUID NOT NULL,
    seat_label VARCHAR(60),
    price_amount BIGINT NOT NULL CHECK (price_amount >= 0),
    currency CHAR(3) NOT NULL DEFAULT 'VND' CHECK (currency = 'VND'),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (reservation_id, show_seat_id)
    -- No UNIQUE(show_seat_id): a seat may be reserved again after the previous reservation ends.
);
CREATE INDEX idx_reservation_items_reservation ON reservation_items(reservation_id);
CREATE INDEX idx_reservation_items_show_seat ON reservation_items(show_seat_id);

CREATE TABLE reservation_protections (
    protection_id UUID PRIMARY KEY,
    reservation_id UUID NOT NULL UNIQUE REFERENCES reservations(id) ON DELETE RESTRICT,
    order_id UUID NOT NULL,
    status VARCHAR(16) NOT NULL CHECK (status IN ('ACTIVE','CONFIRMED','RELEASED')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    finalized_at TIMESTAMPTZ,
    CHECK ((status = 'ACTIVE' AND finalized_at IS NULL) OR (status <> 'ACTIVE' AND finalized_at IS NOT NULL))
);

CREATE TABLE reservation_reconciliations (
    reconciliation_id UUID PRIMARY KEY,
    protection_id UUID NOT NULL REFERENCES reservation_protections(protection_id) ON DELETE RESTRICT,
    reservation_id UUID NOT NULL REFERENCES reservations(id) ON DELETE RESTRICT,
    order_id UUID NOT NULL,
    payment_intent_id UUID NOT NULL,
    payment_attempt_id UUID NOT NULL,
    payment_operation VARCHAR(16) NOT NULL
        CHECK (payment_operation IN ('AUTHORIZE','CAPTURE','VOID','REFUND')),
    status VARCHAR(16) NOT NULL CHECK (status IN ('PENDING','RESOLVED')),
    resolution VARCHAR(24) CHECK (resolution IS NULL OR resolution IN ('CONTINUE_PROTECTED','CONFIRM','RELEASE')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    resolved_at TIMESTAMPTZ,
    CHECK ((status = 'PENDING' AND resolved_at IS NULL AND resolution IS NULL)
        OR (status = 'RESOLVED' AND resolved_at IS NOT NULL AND resolution IS NOT NULL))
);
CREATE UNIQUE INDEX uq_reservation_reconciliation_pending
    ON reservation_reconciliations(protection_id)
    WHERE status = 'PENDING';
CREATE INDEX idx_reservation_reconciliations_reservation
    ON reservation_reconciliations(reservation_id, created_at DESC);

CREATE TABLE reservation_cleanup_seats (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    reservation_id UUID NOT NULL REFERENCES reservations(id) ON DELETE RESTRICT,
    show_seat_id UUID NOT NULL REFERENCES show_seats(id) ON DELETE RESTRICT,
    order_id UUID,
    outcome VARCHAR(24) NOT NULL
        CHECK (outcome IN ('PENDING','RELEASED','ALREADY_AVAILABLE','OWNED_BY_OTHER')),
    observed_owner_reservation_id UUID,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (reservation_id, show_seat_id)
);
CREATE INDEX idx_reservation_cleanup_pending
    ON reservation_cleanup_seats(reservation_id)
    WHERE outcome = 'PENDING';

CREATE TABLE reservation_idempotency (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    caller_id VARCHAR(80) NOT NULL,
    command_scope VARCHAR(80) NOT NULL,
    idempotency_key VARCHAR(160) NOT NULL,
    request_hash CHAR(64) NOT NULL,
    reservation_id UUID REFERENCES reservations(id) ON DELETE SET NULL,
    response_status SMALLINT,
    response_body JSONB,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (caller_id, command_scope, idempotency_key)
);

CREATE TABLE reservation_history (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    reservation_id UUID NOT NULL REFERENCES reservations(id) ON DELETE RESTRICT,
    reservation_item_id UUID REFERENCES reservation_items(id) ON DELETE SET NULL,
    from_status VARCHAR(32),
    to_status VARCHAR(32) NOT NULL,
    reason_code VARCHAR(80),
    actor_user_id UUID,
    occurred_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    metadata JSONB NOT NULL DEFAULT '{}'::jsonb
);
CREATE INDEX idx_reservation_history_reservation_time
    ON reservation_history(reservation_id, occurred_at DESC);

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
CREATE INDEX idx_reservation_outbox_unpublished ON outbox_events(occurred_at) WHERE published_at IS NULL;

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
CREATE INDEX idx_reservation_inbox_unprocessed ON inbox_messages(received_at) WHERE processed_at IS NULL;
