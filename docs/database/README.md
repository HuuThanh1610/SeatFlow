# SeatFlow Database Design v2.0.0

**Status:** Historical v2.0.0 baseline — superseded where it conflicts with [`PRS.md`](../product/PRS.md) v1.2.0 and [`DECISION_LOG.md`](../product/DECISION_LOG.md). Database Design v2.1.0 has not been written. Do not copy this DDL into Flyway.  
**Database engine:** PostgreSQL  
**Architecture:** Database-per-service, 7 logical databases

This package consolidates the currently agreed SeatFlow product and architecture decisions into a coherent database design baseline. It is a reconstruction from the project decisions available in the conversation, not a byte-for-byte recovery of earlier SQL files.

## Package contents

- `DATABASE_DESIGN.md` — database architecture, ownership, invariants and decisions.
- `DATA_DICTIONARY.md` — table-level dictionary and important column semantics.
- `DATABASE_FLOWS.md` — publication, reservation, checkout, payment reconciliation and check-in flows.
- `REQUIREMENT_DATA_TRACEABILITY.md` — business requirements mapped to owning tables and constraints.
- `ERD.md` — Mermaid ERD overview by bounded context and cross-service references.
- `ddl/` — seven PostgreSQL DDL scripts, one per service database.

## Database inventory

| Database | Owner | Tables |
|---|---|---:|
| `identity_db` | Identity Service | 4 |
| `event_db` | Event Service | 10 |
| `venue_db` | Venue Service | 5 |
| `reservation_db` | Reservation Service | 7 |
| `order_db` | Order Service | 8 |
| `payment_db` | Payment Service | 5 |
| `ticket_db` | Ticket Service | 7 |
| **Total** | | **46** |

## Important implementation notes

1. Run each DDL file against its own database. These scripts intentionally do not create cross-service foreign keys.
2. Each service owns its schema, migrations, credentials and persistence lifecycle.
3. UUID references to other services are integration references, not relational foreign keys.
4. Reservation Service is the source of truth for per-show seat ownership and state.
5. PostgreSQL row locks and constraints—not Redis—protect seat allocation correctness.
6. Outbox/inbox tables are local to each service. Kafka delivery is treated as at-least-once; consumers must be idempotent.
7. Review every item marked **OPEN DECISION** before production-like implementation.

## Suggested application order

1. Review `DATABASE_DESIGN.md` and `ERD.md`.
2. Review open decisions and reconcile with the PRD/domain model.
3. Create the seven logical databases and run the corresponding DDL independently.
4. Add Flyway migrations per service; do not maintain one shared migration history.
5. Add integration tests for constraints and concurrency invariants, especially in Reservation Service.
