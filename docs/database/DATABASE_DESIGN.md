# SeatFlow Database Design

## 1. Purpose and scope

SeatFlow is an assigned-seat event ticketing system. The database design must support event publication, immutable venue layouts, per-show seat inventory, temporary seat holds, checkout, fake payment processing, QR ticket issuance and single-use check-in.

The most important correctness property is that one sellable seat for one show can be owned by at most one active reservation/order. The database must enforce this under concurrent requests.

## 2. Architecture

SeatFlow uses database-per-service with seven independently owned PostgreSQL databases:

| Service | Database | Responsibility |
|---|---|---|
| Identity | `identity_db` | Accounts, roles and refresh-token sessions |
| Event | `event_db` | Organizer membership, events, shows, ticket tiers, staff assignments and sale-control projection |
| Venue | `venue_db` | Venues, immutable layout versions, sections, physical seats and gates |
| Reservation | `reservation_db` | Show-seat inventory, reservations, reservation items, idempotency and reservation history |
| Order | `order_db` | Orders, order items, checkout Saga and step execution |
| Payment | `payment_db` | Payment intents, attempts and provider webhook/reconciliation records |
| Ticket | `ticket_db` | Tickets, hashed QR credentials, check-ins and check-in attempts |

A single PostgreSQL server/container may host these seven logical databases for local development. This does not change ownership boundaries. In a more realistic deployment, credentials and network permissions should prevent one service from reading or writing another service's database.

## 3. Ownership rules

- A service is the sole writer and schema owner for its database.
- No cross-service foreign keys, cross-database joins, shared JPA entities or direct database access.
- Cross-service identifiers are stored as UUID references and validated through APIs/events.
- Each service owns its own Flyway migration history.
- Outbox and inbox records are stored in the same database transaction as the business state they represent.

## 4. Core data model concepts

### 4.1 Physical seat vs show inventory

- `venue_seats` describes a physical seat in a specific immutable venue layout version.
- `show_seats` describes the sellable inventory for that physical seat for one particular show.
- A physical seat can appear in many shows; each show has independent inventory and ownership.
- Reservation DB enforces `UNIQUE(show_id, venue_seat_id)`.

### 4.2 Seat state and ownership

`show_seats.status` is one of `AVAILABLE`, `HELD`, `BOOKED`, `BLOCKED`.

- `AVAILABLE` and `BLOCKED` require `current_reservation_id IS NULL`.
- `HELD` and `BOOKED` require `current_reservation_id IS NOT NULL`.
- The reservation's `expires_at` is the single authoritative hold expiry timestamp. Do not duplicate it on `show_seats`.
- A hold request is all-or-nothing across all requested seats.
- Lock rows in deterministic seat-id order with `SELECT ... FOR UPDATE`.
- Use database time (`CURRENT_TIMESTAMP`/`clock_timestamp()` with a consciously chosen transaction-time policy) for expiry decisions.
- Expiry workers must release seats only when the seat still references the reservation being expired.

### 4.3 Pricing snapshot

Price is copied into show inventory when provisioned, then snapshotted again into reservation items and order items. Checkout must use the agreed snapshot, not a live mutable tier price. For MVP, freeze ticket-tier price and section eligibility once sales begin.

### 4.4 Show readiness and sale control

Reservation Service must not make remote calls while holding inventory row locks. It therefore needs a locally maintained, versioned `show_sale_controls` projection containing at least the show lifecycle/sales status and inventory readiness.

Event Service owns the authoritative Show lifecycle. It publishes versioned changes; Reservation Service consumes them idempotently and applies only newer versions. A show is reservable only when its local projection indicates `PUBLISHED`, `READY`, and within the sale window.

**OPEN DECISION:** Define exact event names, version field semantics, and acceptable propagation delay for `show_sale_controls`.

## 5. Constraints and consistency

### Reservation correctness

- Unique `(show_id, venue_seat_id)` prevents duplicate inventory rows.
- Seat ownership/status CHECK constraint prevents invalid combinations.
- Lock all requested rows in deterministic order.
- Verify every requested seat belongs to the target show and is sellable.
- Do not commit a partial hold.
- Use idempotency key plus canonical request hash to replay safe retries and reject key reuse with a different payload.
- Reservation confirmation must be ownership-checked and idempotent.

### Checkout and payment

- Order Service persists a Saga and each step before/while progressing.
- Payment Service owns provider attempts and webhook receipts.
- `UNKNOWN` payment outcome is not a definitive failure. Reconcile with the fake provider before releasing inventory or issuing tickets.
- One logical payment intent per order for MVP; payment attempts are recorded separately.
- Ticket issuance follows `order.confirmed`, consumed through inbox deduplication.

### Tickets and check-in

- One ticket per order item.
- Unique order-item reference prevents duplicate ticket issuance.
- QR credential is an opaque random token; store only a cryptographic hash, never the raw token.
- Check-in is a conditional state transition from `ACTIVE` to `USED`, protected by a unique successful check-in per ticket.
- Failed scan attempts may be logged, but raw QR values must not be persisted.

## 6. Messaging support tables

Every service that publishes integration events owns an `outbox_events` table. Every service consuming events owns an `inbox_messages` table. They are local to the service database.

Outbox publisher:
1. Select unpublished rows in bounded batches.
2. Publish to Kafka.
3. Mark published only after broker acknowledgement.
4. Retry failures with backoff; tolerate duplicate publication.

Inbox consumer:
1. Insert message identity under a unique constraint.
2. If already processed, acknowledge without repeating side effects.
3. Apply local business changes and mark the inbox record processed in one local transaction.

This is at-least-once delivery with idempotent processing, not end-to-end exactly-once processing.

## 7. Indexing strategy

- Index every FK-like local reference used in joins.
- Add composite indexes for high-frequency access paths, especially `(show_id, status)`, `(reservation_id, status)`, `(order_id, created_at)`, and `(ticket_id, checked_in_at)`.
- Unique constraints should serve as indexes where possible; avoid duplicate indexes.
- Use partial indexes for operational queues, e.g. unpublished outbox rows and pending inbox messages.
- Validate indexes using realistic query plans and load tests rather than adding speculative indexes.

## 8. Data lifecycle and audit

- Store timestamps as `timestamptz` in UTC.
- Use `created_at` and `updated_at` consistently; append immutable history records for critical state transitions.
- Define retention periods for idempotency records, inbox/outbox records, payment webhook payloads and check-in attempts before production.
- Avoid storing card data or unnecessary personal data. Fake provider records must not imitate storage of real payment credentials.

## 9. Open decisions before implementation

1. Exact maximum tickets per order and whether the limit is global, per tier, or both.
2. Exact sale window semantics and whether Event publication automatically publishes all Shows.
3. Versioning and event contract for Reservation's `show_sale_controls` projection.
4. Check-in time-window policy and which service owns the authoritative window.
5. Whether voided tickets can ever be reissued; MVP currently does not support reissue.
6. Exact money precision/currency policy. Recommended: `numeric(12,2)` plus ISO currency code, with no floating-point arithmetic.
7. Retention/partitioning policy for high-volume event and audit tables.
8. Whether webhook payloads are stored as full JSON or redacted/minimized JSON.

## 10. Implementation guardrails

- Do not add cross-database foreign keys.
- Do not use Redis as the seat ownership source of truth.
- Do not call Event, Venue, Order, Payment or Kafka while Reservation holds seat row locks.
- Do not release a hold solely because a payment request timed out.
- Do not issue tickets based on payment authorization alone; require the order's confirmed state after the checkout Saga's required steps.
- Test concurrency against PostgreSQL using Testcontainers; an in-memory database is insufficient to prove locking behavior.
