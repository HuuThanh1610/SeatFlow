# SeatFlow Database Design v2.1.0

**Status:** Baseline schema for MVP. Aligns with [`PRS.md`](../../product/PRS.md) v1.2.0, [`DECISION_LOG.md`](../../product/DECISION_LOG.md) 1.3.0, Domain Model 0.2.1, Checkout State Machines 0.14.4, Contract 0.5.0 and ADR-0013.  
**Database engine:** PostgreSQL  
**Architecture:** Database-per-service, 7 logical databases. Keycloak uses a separate `keycloak_db`.

v2.0.0 remains in [`docs/database/`](../README.md) as a historical snapshot. Do not copy v2.0.0 DDL into Flyway.

## Package contents

- [`DATABASE_DESIGN.md`](DATABASE_DESIGN.md) — ownership, invariants and decisions.
- [`DATA_DICTIONARY.md`](DATA_DICTIONARY.md) — tables and column semantics.
- [`DATABASE_FLOWS.md`](DATABASE_FLOWS.md) — hold, checkout, reconciliation, anomaly and check-in flows.
- [`DOMAIN_TO_DATABASE_TRACEABILITY.md`](DOMAIN_TO_DATABASE_TRACEABILITY.md) — domain decisions mapped to tables and constraints.
- [`ERD.md`](ERD.md) — Mermaid ERD by bounded context.
- [`ddl/`](ddl/) — seven PostgreSQL DDL scripts.

## Database inventory

| Database | Owner | Tables |
|---|---|---:|
| `identity_db` | Identity Service | 1 (ADR-0013) |
| `event_db` | Event Service | 10 |
| `venue_db` | Venue Service | 5 |
| `reservation_db` | Reservation Service | 11 |
| `order_db` | Order Service | 10 |
| `payment_db` | Payment Service | 10 |
| `ticket_db` | Ticket Service | 8 |
| **Total** | | **55** |

## Implementation notes

1. Run each DDL file against its own database. No cross-service foreign keys.
2. Money is `BIGINT` VND. OD-07.
3. A Show Seat may be reserved again after the previous Reservation ends. Do not restore `UNIQUE (reservation_items.show_seat_id)`.
4. One `ACTIVE` ticket per Show Seat uses a partial unique index.
5. Idempotency is unique on `(caller_id, command_scope, idempotency_key)`.
6. Flyway migrations, not these design scripts, are the runtime schema history.
7. Identity Flyway `V001` is the original four-table baseline. `V002` applies ADR-0013 and leaves `users` as the profile table.
