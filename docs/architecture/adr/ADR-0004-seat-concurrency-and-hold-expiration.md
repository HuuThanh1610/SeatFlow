# ADR-0004: Seat Concurrency Control and Hold Expiration Strategy

- **Status:** Superseded by [ADR-0006](ADR-0006-seat-locking-aligned-with-database-design.md)
- **Date:** 2026-12-25
- **Deciders:** SeatFlow Architecture / Engineering

## Context

Wait-free browsing followed by high-contention seat selection is SeatFlow's defining engineering challenge. Hundreds of concurrent requests may target the exact same `(showId, seatId)` within milliseconds. The system MUST guarantee zero double-booking while ensuring abandoned temporary holds automatically return to available inventory.

## Decision

1. **PostgreSQL (`reservation_db`) is the sole authority** for seat state (`AVAILABLE`, `HELD`, `RESERVED`). Redis MAY cache read-only seat availability views with short TTL or event invalidation, and enforce gateway rate limits, but MUST NEVER decide seat ownership.
2. **Optimistic Concurrency Control + Database Invariants:**
   - Seat inventory records carry a monotonically increasing `@Version` column; concurrent state transitions execute atomic conditional updates (`WHERE id = ? AND version = ?`) or enforce partial unique / state constraints in `reservation_db`.
   - Losing concurrent callers fail fast with an HTTP `409 Conflict` Problem Details response without blocking DB connections on row locks.
   - Multi-seat hold requests sort target seat IDs deterministically before updating within one transaction to prevent deadlocks.
3. **Dual Hold Expiration (Lazy Check + Scheduled Sweep):**
   - **Lazy evaluation:** Read/hold queries treat a `HELD` seat whose `holdExpiresAt <= now()` as expired/available for acquisition within the transaction, so correctness never depends on scheduler lag.
   - **Scheduled background sweep:** A bounded batch job in `reservation-service` periodically transitions expired holds to `EXPIRED`, releases inventory rows, and writes outbox events so downstream read models and metrics stay fresh.

*(Exact table/column names and hold TTL duration MUST match `docs/database/DATABASE_DESIGN.md` and `docs/product/PRD.md` once uploaded.)*

## Alternatives Considered

| Option | Pros | Cons | Why not chosen |
|---|---|---|---|
| Pessimistic `SELECT ... FOR UPDATE` as primary mechanism | Intuitive | Contended hot seats serialize or queue DB connections under flash-sale spikes unless carefully combined with `NOWAIT` | Optimistic `@Version` + DB constraints fail fast with minimal lock hold time |
| Redis distributed locks (`Redlock` / `SET NX`) as authority | Fast in-memory check | Lock expiry / failover race conditions can violate safety unless backed by DB anyway | Violates Principle P7 (PostgreSQL is the source of truth) |
| Scheduler-only hold expiration | Simple | Scheduler delay leaves expired seats temporarily unbookable | Adding lazy check guarantees immediate availability at exact TTL boundary |

## Consequences

- **Positive:** Provable safety in PostgreSQL, fast conflict rejection under contention, zero reliance on Redis correctness, deterministic expiry behavior testable with a controllable `Clock`.
- **Negative / Trade-offs:** High contention produces `409 Conflict` responses by design (expected domain outcome in seat selection); clients must handle conflicts gracefully.
- **Follow-up actions:** Verify with concurrent Testcontainers integration tests and `tests/performance/k6/` contention scenarios.
