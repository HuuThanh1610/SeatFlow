# ADR-0008: Checkout Saga Steps and Payment Uncertainty

- **Status:** Accepted; step order amended by ADR-0010; transport amended by ADR-0011. Confirm-before-capture in this ADR is historical. Current order is Authorize → Capture → Confirm.
- **Date:** 2026-12-28
- **Deciders:** SeatFlow Architecture / Engineering
- **Amends:** [ADR-0003](ADR-0003-orchestrated-checkout-saga.md)

## Context

[ADR-0003](ADR-0003-orchestrated-checkout-saga.md) kept orchestration in Order Service, but it did not define the step order. [`DATABASE_FLOWS.md`](../../database/DATABASE_FLOWS.md) and `order_db` now define persisted saga states: `STARTED`, `RESERVATION_VALIDATED`, `PAYMENT_AUTHORIZED`, `RESERVATION_CONFIRMED`, `PAYMENT_CAPTURED`, `COMPLETED`, plus `COMPENSATING`, `FAILED`, and `RECONCILIATION_REQUIRED`.

## Decision

Order Service remains the saga orchestrator. The happy path follows the database flow:

1. Create a `PENDING` order and the saga row in one local transaction.
2. Validate reservation ownership, state, and the price snapshot.
3. Authorize payment with the fake provider. There is one logical payment intent per order.
4. Ask Reservation Service to confirm the reservation. Seats move from `HELD` to `BOOKED`.
5. Capture payment.
6. Mark the order `CONFIRMED` and write `order.confirmed` to the outbox.
7. Ticket Service consumes `order.confirmed` idempotently and issues one ticket per order item.

Compensation is ownership-checked. A payment outcome of `UNKNOWN` or a timeout is not a failure: the saga moves to `RECONCILIATION_REQUIRED`, and seats are not released and tickets are not issued until the provider is reconciled. Tickets are issued only after the order is confirmed.

Transport for these steps is [ADR-0011](ADR-0011-rest-commands-and-kafka-events.md): REST commands, then Kafka result events. Seat confirmation happens only after capture succeeds ([ADR-0010](ADR-0010-checkout-hold-expire-cancel-and-ticket-issue.md)).

## Alternatives Considered

| Option | Pros | Cons | Why not chosen |
|---|---|---|---|
| Capture before confirming the reservation | Money is taken before seats are booked | A failed confirmation leaves a captured payment | The documented flow confirms seats, then captures |
| Treat payment timeout as failure | Simpler saga | Can release seats after a successful charge | The baseline forbids this |

## Consequences

- **Positive:** Saga states in code can match `checkout_sagas.state` and `checkout_saga_steps`.
- **Trade-offs:** Reconciliation is required before the saga can finish. Provider webhook deduplication uses `(provider_name, provider_event_id)`.
- **Follow-up:** Decide saga transport and timeouts after the domain event catalog is available.
