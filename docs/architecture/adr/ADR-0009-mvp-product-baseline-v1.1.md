# ADR-0009: MVP Product Baseline after PRS v1.1.0

- **Status:** Accepted
- **Date:** 2026-12-28
- **Deciders:** SeatFlow product owner
- **Amends:** [ADR-0006](ADR-0006-seat-locking-aligned-with-database-design.md), [ADR-0007](ADR-0007-show-publication-and-sale-control-projection.md), [ADR-0008](ADR-0008-checkout-saga-steps-from-database-flows.md)

## Context

PRS v1.0.0 and Database Design v2.0.0 used different state names, and several product decisions were still open. The product owner closed those decisions in [`DECISION_LOG.md`](../../product/DECISION_LOG.md) and updated the PRS to v1.1.0. Where v2.0.0 conflicts with that baseline, the baseline wins. Final DDL is deferred to Database Design v2.1.0.

## Decision

1. Reservation status and Show Seat status are separate. An active hold is Reservation `ACTIVE` and Show Seat `HELD`.
2. Order states are `PENDING_PAYMENT`, `PAYMENT_PROCESSING`, `CONFIRMED`, `PAYMENT_FAILED`, `EXPIRED`, `CANCELLED`, `COMPENSATING`, and `COMPENSATED`.
3. Payment uses Authorize then Capture. Attempt result `UNKNOWN` is distinct from intent status `REQUIRES_RECONCILIATION`.
4. A hold lasts 10 minutes and may be extended once by 5 minutes. A reservation in `RECONCILIATION_REQUIRED` is not released only because time passed.
5. Money is integer VND. An order has at most 4 tickets, further limited by each tier's `max_per_order`.
6. Show lifecycle no longer includes `SALES_CLOSED`. Sale availability comes from show status, the sale window, and inventory provisioning.
7. A seat may be held again after the previous reservation expires or is cancelled. The v2.1.0 schema must not keep `UNIQUE (reservation_items.show_seat_id)`.
8. Row locking from ADR-0006 remains the seat-allocation mechanism. Sale-control version checks from ADR-0007 remain, and a hold request must send the `control_version` the client read.

## Consequences

- User stories, use cases, and the domain model are written against PRS v1.1.0 before DDL v2.1.0.
- Flyway migrations must not be generated from the v2.0.0 scripts.
