# ADR-0011: REST Commands and Kafka Domain Events

- **Status:** Accepted
- **Date:** 2026-12-29
- **Deciders:** SeatFlow product owner
- **Amends:** [ADR-0003](ADR-0003-orchestrated-checkout-saga.md), [ADR-0008](ADR-0008-checkout-saga-steps-from-database-flows.md), [ADR-0010](ADR-0010-checkout-hold-expire-cancel-and-ticket-issue.md)

## Context

Checkout is orchestrated by Order Service, but the transport for each step was still open. ADR-0003 assumed Kafka messages for saga coordination. `DATABASE_FLOWS.md` named a Reservation API only for validation.

## Decision

COM-01: REST API for commands, Kafka for domain events.

- Order sends REST commands to Reservation to start checkout, confirm, release, or mark a reservation as requiring reconciliation. The one-time hold extension happens inside start checkout; there is no standalone extend command in the MVP.
- Order sends REST commands to Payment to authorize, capture, void, or refund.
- Reservation and Payment publish Kafka events for results and state changes. Order publishes `order.confirmed`. Ticket Service publishes `tickets.issued` or an issue-failure event.
- HTTP `202 Accepted` means the command was accepted, not that the business action finished.
- A REST timeout is not a business failure. Retry uses the same idempotency key. After a Capture timeout, Order must query or wait for the result event and must not start a second Capture.
- Events use Transactional Outbox, Inbox, `event_id`, `schema_version`, `correlation_id`, and `causation_id`.
- Kafka request-reply is not used as a substitute for REST in the MVP.
- Services do not read another service's database. Reservation does not call Payment to run checkout. Payment does not update Order.

## Alternatives Considered

| Option | Pros | Cons | Why not chosen |
|---|---|---|---|
| REST only | Direct commands, simpler local debug | Results need polling or callbacks; weak event-driven model | Does not show the event-driven saga clearly |
| Kafka only | Natural async results | Command consumers are heavier for the MVP | Harder to send and debug a direct command |

## Consequences

- OQ-27 is resolved.
- Exact REST paths and the full event catalog still belong in the domain and contract documents.
- CHK-01, CHK-02, and CHK-03 stay closed in Decision Log section 6. COM-01 does not change seat, expire, cancel, or ticket-issue rules.
