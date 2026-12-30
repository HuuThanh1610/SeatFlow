-- SeatFlow Reservation Service — reservation_db
CREATE EXTENSION IF NOT EXISTS pgcrypto;

CREATE TABLE show_sale_controls (
    show_id UUID PRIMARY KEY, -- Event Service UUID; no cross-DB FK
    event_id UUID NOT NULL,
    show_status VARCHAR(24) NOT NULL
        CHECK (show_status IN ('DRAFT','PUBLISHED','SALES_CLOSED','CANCELLED','COMPLETED')),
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
    price_amount NUMERIC(12,2) NOT NULL CHECK (price_amount >= 0),
    currency CHAR(3) NOT NULL,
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
    status VARCHAR(16) NOT NULL DEFAULT 'HELD'
        CHECK (status IN ('HELD','CONFIRMED','EXPIRED','CANCELLED')),
    expires_at TIMESTAMPTZ NOT NULL,
    confirmed_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_reservations_expiry ON reservations(expires_at)
    WHERE status = 'HELD';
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
    price_amount NUMERIC(12,2) NOT NULL CHECK (price_amount >= 0),
    currency CHAR(3) NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (reservation_id, show_seat_id),
    UNIQUE (show_seat_id)
);
CREATE INDEX idx_reservation_items_reservation ON reservation_items(reservation_id);

CREATE TABLE reservation_idempotency (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL,
    idempotency_key VARCHAR(160) NOT NULL,
    request_hash CHAR(64) NOT NULL,
    reservation_id UUID REFERENCES reservations(id) ON DELETE SET NULL,
    response_status SMALLINT,
    response_body JSONB,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    expires_at TIMESTAMPTZ NOT NULL,
    UNIQUE (user_id, idempotency_key)
);
CREATE INDEX idx_reservation_idempotency_expiry ON reservation_idempotency(expires_at);

CREATE TABLE reservation_history (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    reservation_id UUID NOT NULL REFERENCES reservations(id) ON DELETE RESTRICT,
    reservation_item_id UUID REFERENCES reservation_items(id) ON DELETE SET NULL,
    from_status VARCHAR(16),
    to_status VARCHAR(16) NOT NULL,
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
