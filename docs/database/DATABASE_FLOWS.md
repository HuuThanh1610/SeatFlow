# SeatFlow Database Flows

## 1. Show publication and inventory provisioning

1. Organizer submits show publication through Event Service.
2. Event Service validates organizer membership and venue/layout references through service APIs.
3. Event Service commits the Show provisioning state and `show.inventory.provision.requested` to its outbox.
4. Reservation Service consumes the event with inbox deduplication.
5. Reservation Service retrieves the immutable show/tier configuration and venue layout through APIs.
6. Reservation Service creates one `show_seats` row per physical seat for the show; unavailable seats become `BLOCKED`.
7. Reservation Service emits provisioned/failed result through its outbox.
8. Event Service consumes the result and changes Show readiness. Only a fully provisioned Show can become bookable.

A partially provisioned Show must never be exposed as bookable.

## 2. Seat hold

1. Client sends `POST /reservations` with an `Idempotency-Key` and requested seat IDs.
2. Reservation Service checks/replays idempotency using the canonical request hash.
3. It validates the local `show_sale_controls` projection before inventory mutation.
4. Start a short local transaction.
5. Lock all requested `show_seats` rows in deterministic order.
6. Evaluate expired holds using database time and ownership checks.
7. Validate every seat and applicable ticket-tier/order limit.
8. If any seat is unavailable, roll back the whole request and return a deterministic conflict.
9. Otherwise create reservation/items, set seats to `HELD`, append history, write outbox and idempotency response.
10. Commit once.

No remote calls or Kafka operations occur while inventory rows are locked.

## 3. Checkout Saga

1. Order Service creates a `PENDING` order and persisted Saga state in one local transaction.
2. It validates reservation ownership/state and price snapshot through Reservation API.
3. Payment Service creates/uses the order's payment intent and authorizes with the Fake Payment Provider.
4. Order Saga asks Reservation Service to confirm the reservation for the same order.
5. Reservation Service ownership-checks and changes reservation to confirmed; associated seats change `HELD` to `BOOKED`.
6. Payment Service captures the payment.
7. Order Service marks the order `CONFIRMED` and writes `order.confirmed` to outbox.
8. Ticket Service consumes the event idempotently and issues one ticket per order item.

Compensation must be ownership-checked. If capture outcome is `UNKNOWN`, reconcile with the provider before releasing seats or issuing tickets.

## 4. Payment uncertainty

- `SUCCEEDED`: continue the Saga according to the persisted step state.
- Definitive `FAILED`: execute the documented compensation path.
- `UNKNOWN`/timeout: do not assume failure; query/reconcile provider state.
- Duplicate webhook: deduplicate by provider event ID and process idempotently.
- A retry must not create a second logical PaymentIntent for the same order.

## 5. Check-in

1. Gate staff authenticates and submits QR token, show and gate context.
2. Ticket Service hashes the token and finds the credential.
3. It validates ticket state and required show/staff/gate context through service-owned data or APIs before the local state transition.
4. In one local transaction, conditionally transition `ACTIVE` to `USED`, insert unique `check_ins`, append history and write outbox.
5. Concurrent later scans return `ALREADY_USED`; failed attempts may be audited without storing the raw token.

## 6. Hold expiry

1. Worker selects reservations whose `expires_at` has passed and whose state is still `HELD`.
2. It locks reservation and relevant inventory rows in deterministic order.
3. It checks each seat still points to the expiring reservation.
4. Only matching ownership is released to `AVAILABLE`.
5. Reservation state/history/outbox are updated in the same transaction.

A stale worker must never release a seat now owned by a newer reservation.
