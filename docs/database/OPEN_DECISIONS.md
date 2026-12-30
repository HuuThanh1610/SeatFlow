# Open Decisions — Database Design v2.0.0

These decisions are intentionally not silently assumed to be finalized.

| ID | Decision | Current recommendation | Must resolve before |
|---|---|---|---|
| DB-OD-01 | Max tickets per order vs per-tier limit | Enforce both: order-wide cap and each tier's cap; exact values in PRD | Reservation/checkout implementation |
| DB-OD-02 | Show sale-control projection event contract | Versioned `show.sale-control.updated`; reject stale versions | Event/Reservation integration |
| DB-OD-03 | Projection staleness policy | Fail closed when projection missing or not READY; define max staleness | Reservation implementation |
| DB-OD-04 | Check-in time window | Define allowed early/late interval and authoritative owner | Ticket/check-in implementation |
| DB-OD-05 | Ticket reissue after VOIDED | Excluded from MVP; keep unique order item constraint | Ticket implementation |
| DB-OD-06 | Currency and price rounding | `numeric(12,2)` plus ISO 4217 code; define supported currencies | Payment implementation |
| DB-OD-07 | Webhook payload retention | Store minimized/redacted payload; define retention | Payment implementation |
| DB-OD-08 | Idempotency retention | Define retention longer than client retry window and operational replay window | API implementation |
| DB-OD-09 | Event vs Show publication | Decide whether event discovery requires at least one READY published show | Event implementation |
| DB-OD-10 | Layout immutability enforcement | Enforce in Venue Service application/domain layer and migration policy | Venue implementation |

## Technical review caveats

- `show_seats.current_reservation_id` references `reservations` in the same database. The DDL uses a deferrable FK because the reservation and seat ownership are created in one transaction.
- A unique `reservation_items.show_seat_id` ensures one reservation item per inventory row over the lifetime of the row. If historical re-reservation is needed, this constraint must be replaced by a partial/current-ownership model; the current schema treats reservation items as one-to-one with a show-seat inventory row and therefore needs careful review before implementation.
- The DDL is a baseline, not a complete Flyway migration strategy. Add operational roles, grants, migration ownership, and environment-specific configuration.
- DDL does not by itself implement state-machine rules, Saga orchestration, event version handling, expiry worker ownership checks, or QR hashing. Those require application logic and integration tests.
