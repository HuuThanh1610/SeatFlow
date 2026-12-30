# ADR-0006: Pessimistic Seat Locking Aligned with Database Design v2.0.0

- **Status:** Accepted
- **Date:** 2026-12-28
- **Deciders:** SeatFlow Architecture / Engineering
- **Supersedes:** [ADR-0004](ADR-0004-seat-concurrency-and-hold-expiration.md)

## Context

[ADR-0004](ADR-0004-seat-concurrency-and-hold-expiration.md) chose optimistic locking (`@Version`) for seat inventory. The uploaded database baseline ([`DATABASE_DESIGN.md`](../../database/DATABASE_DESIGN.md), [`DATABASE_FLOWS.md`](../../database/DATABASE_FLOWS.md), [`ddl/04_reservation_db.sql`](../../database/ddl/04_reservation_db.sql)) specifies a different mechanism. Database documents take precedence on data design, so the concurrency decision must follow them.

The baseline defines:

- `show_seats.status` in `AVAILABLE`, `HELD`, `BOOKED`, `BLOCKED`, with a CHECK that ownership is null only for `AVAILABLE` and `BLOCKED`.
- `UNIQUE (show_id, venue_seat_id)` and a deferrable FK from `show_seats.current_reservation_id` to `reservations`.
- Hold expiry stored only on `reservations.expires_at`.
- No `@Version` column on `show_seats`.

## Decision

1. PostgreSQL (`reservation_db`) remains the sole authority for seat ownership. Redis is never the authority.
2. A multi-seat hold runs in one short local transaction:
   - lock the requested `show_seats` rows with `SELECT ... FOR UPDATE`, in deterministic seat-id order;
   - treat a `HELD` seat as expired when its reservation's `expires_at` is in the past, using database time;
   - if any seat is unavailable, roll back the whole request and return a conflict;
   - otherwise create the reservation and items, set seats to `HELD`, and write history, outbox, and the idempotency record before commit.
3. No remote call and no Kafka publish happens while inventory rows are locked.
4. The expiry worker locks the reservation and its seats in the same deterministic order, and releases a seat only when `current_reservation_id` still points at the reservation being expired.
5. Confirmation changes reservation `HELD` to `CONFIRMED` and seats `HELD` to `BOOKED`, with an ownership check, and is idempotent.
6. JPA `@Version` MAY still be used on other aggregates that already carry a `version` column (`shows`, `checkout_sagas`). It is not the seat-allocation mechanism.

## Alternatives Considered

| Option | Pros | Cons | Why not chosen |
|---|---|---|---|
| Keep ADR-0004 (`@Version` on seat rows) | Fail-fast under contention | Requires a schema column the baseline does not define; diverges from the reviewed DDL | Database baseline takes precedence |
| Redis locks as authority | Fast | Failover and expiry races | Violates the rule that PostgreSQL owns seat state |

## Consequences

- **Positive:** One documented lock order, all-or-nothing holds, and a stale worker cannot release a seat owned by a newer reservation.
- **Trade-offs:** Hot seats serialize inside PostgreSQL. Lock wait time must be bounded (timeout policy still open). Contention behavior must be measured with Testcontainers and k6.
- **Follow-up:** Resolve whether an expired or cancelled seat can be reserved again. The current DDL has `UNIQUE (reservation_items.show_seat_id)`, which blocks a second reservation item for the same inventory row. This is recorded as [OQ-26](../PROJECT_REPOSITORY_BLUEPRINT.md#133-open-questions).
