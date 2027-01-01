# SeatFlow Database Design v2.1.0

## 1. Purpose and scope

Schema v2.1.0 supports assigned-seat reservation, checkout, Authorize → Capture, reconciliation, anomaly remediation, ticket issuance and single-use check-in.

Baseline:

- [`PRS.md`](../../product/PRS.md) v1.2.0
- [`DECISION_LOG.md`](../../product/DECISION_LOG.md) 1.2.0
- Domain Model, Aggregate Catalog and Domain Relationships 0.2.0
- [`CHECKOUT_STATE_MACHINES.md`](../../domain/CHECKOUT_STATE_MACHINES.md) 0.14.4
- [`DOMAIN_EVENTS_AND_COMMANDS.md`](../../domain/DOMAIN_EVENTS_AND_COMMANDS.md) 0.5.0

v2.0.0 is historical. Where the two packages conflict, v2.1.0 wins.

## 2. Architecture

| Service | Database | Responsibility |
|---|---|---|
| Identity | `identity_db` | User profile keyed by Keycloak `sub`. Credentials and sessions live in Keycloak |
| Event | `event_db` | Organizer membership, events, shows, ticket tiers, staff and sale windows |
| Venue | `venue_db` | Venues, immutable layout versions, sections, physical seats and gates |
| Reservation | `reservation_db` | Show-seat inventory, reservations, protection, reconciliation records, per-seat cleanup |
| Order | `order_db` | Orders, checkout Saga, saga reconciliations, anomaly inventory cleanup |
| Payment | `payment_db` | Payment intents, attempts, anomalies, remediations, decision permits |
| Ticket | `ticket_db` | Tickets, hashed QR credentials, check-ins |

No service reads or writes another service's database. Cross-service identifiers are UUID references.

## 3. Ownership

- Reservation owns Show Seat, Reservation, Protection, Reservation reconciliation records and per-seat cleanup.
- Order owns Order, Checkout Saga, observed `reservationReleaseStatus`, anomaly gate and `AnomalyInventoryCleanup`.
- Payment owns Payment Intent, Payment Attempt, Payment reconciliation, Anomaly, Remediation and `CheckoutDecisionPermit`.
- Payment does not call Reservation. Order does not mutate Show Seat.
- Checkout Saga is a process manager persisted in `order_db`. It is not a business aggregate.

## 4. Core invariants

### 4.1 Inventory

- `UNIQUE (show_id, venue_seat_id)` on `show_seats`.
- Seat status `AVAILABLE`, `HELD`, `BOOKED`, `BLOCKED`.
- `AVAILABLE`/`BLOCKED` require `current_reservation_id IS NULL`. `HELD`/`BOOKED` require an owner.
- `expires_at` lives on Reservation only.
- `UNIQUE (reservation_id, show_seat_id)` remains. `UNIQUE (show_seat_id)` on `reservation_items` is removed so a seat can be held again after expiry or cancel.

### 4.2 Reservation states

`ACTIVE`, `CHECKOUT_PENDING`, `RECONCILIATION_REQUIRED`, `CONFIRMED`, `EXPIRED`, `CANCELLED`, `RELEASED`.

- Hold starts at 10 minutes. Checkout may extend once by up to 5 minutes. `extension_count` is 0 or 1.
- Expiry worker releases only `ACTIVE` reservations past `expires_at`.
- `RECONCILIATION_REQUIRED` means seat protection. It does not mean Payment is still `UNKNOWN`. Direction B: do not extend `expires_at` after reconciliation.

### 4.3 Protection and reconciliation

- One Protection per Reservation/checkout: `ACTIVE` → `CONFIRMED` or `RELEASED`.
- One reconciliation per Payment Attempt that went `UNKNOWN`: `PENDING` → `RESOLVED`.
- At most one `PENDING` reconciliation per Protection. Enforced by a partial unique index.
- Order creates `protectionId` and `reconciliationId`. Reservation stores them when Mark is accepted.

### 4.4 Order and Saga

Order statuses: `PENDING_PAYMENT`, `PAYMENT_PROCESSING`, `CANCEL_PENDING`, `PAYMENT_RECONCILIATION_REQUIRED`, `CONFIRMED`, `PAYMENT_FAILED`, `EXPIRED`, `CANCELLED`, `COMPENSATING`, `COMPENSATED`.

Saga stores:

- `protection_id`, `cancellation_requested`, `checkout_finalization`, `finalization_reason`
- `refund_status`, `reservation_release_status`
- `active_payment_anomaly_id`, `payment_anomaly_status`
- `last_permit_id`

`checkoutFinalization` is not an Order status. Payment command creation and finalization serialize on Order/Saga via optimistic locking (`version`).

### 4.5 Payment

Intent statuses follow Decision Log mục 1. Attempt operations: `AUTHORIZE`, `CAPTURE`, `VOID`, `REFUND`. `UNKNOWN` belongs to the Attempt. `REQUIRES_RECONCILIATION` belongs to the Intent.

Corrective Attempts use `workflow_type = ANOMALY_REMEDIATION` and `anomaly_id`. Checkout Attempts keep `anomaly_id` null. Historical Attempts are not overwritten.

One Intent has at most one Anomaly `OPEN`. Permit issuance and anomaly open serialize on the Intent `version`.

### 4.6 Tickets

- One Ticket per Order Item: `UNIQUE (order_item_id)`.
- One `ACTIVE` Ticket per Show Seat: partial unique index.
- `VOIDED` Tickets remain. Replacement stores `replaces_ticket_id`.
- One successful check-in per Ticket.

## 5. Money and identity conventions

- UUID primary keys.
- `timestamptz` in UTC.
- Money: `BIGINT` VND. OD-07.
- Currency column remains `CHAR(3)` with `CHECK (currency = 'VND')`.

## 6. Idempotency, outbox, inbox

Every mutating service stores idempotency by caller, command scope and key. Same key with a different hash is rejected. Concurrent inserts of the same key must not execute the command twice.

Every publisher owns `outbox_events`. Every consumer owns `inbox_messages`. Reservation v2.1.0 adds inbox because it consumes sale-control and provision-related events.

Delivery is at-least-once. Consumers are idempotent.

## 7. Cleanup

Compensation cleanup is per seat in `reservation_cleanup_seats`. Outcomes: `PENDING`, `RELEASED`, `ALREADY_AVAILABLE`, `OWNED_BY_OTHER`.

- Release/Expire outside compensation is atomic.
- `PARTIAL` is used only for compensation cleanup.
- When cleanup moves `PARTIAL` → `COMPLETED`, Reservation writes `reservation.cleanup-completed` to the outbox.
- Order observes `reservation_release_status`. `COMPENSATED` requires `refund_status = SUCCEEDED` and `reservation_release_status = COMPLETED`.
- `AnomalyInventoryCleanup` is `PENDING`, `COMPLETED` or `NOT_REQUIRED`. `NOT_REQUIRED` still requires `reservation_release_status = COMPLETED`.

## 8. Guardrails

- Do not add cross-database foreign keys.
- Do not use Redis as seat ownership.
- Do not call other services while Reservation holds seat row locks.
- Do not release a hold because a payment request timed out.
- Do not issue tickets from `payment.captured` alone.
- Do not copy v2.0.0 DDL into Flyway.
- Test locking against PostgreSQL.
