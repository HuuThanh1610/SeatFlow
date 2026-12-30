# ADR-0003: Orchestrated Checkout Saga in Order Service

- **Status:** Accepted; step order and payment uncertainty amended by [ADR-0008](ADR-0008-checkout-saga-steps-from-database-flows.md); transport amended by [ADR-0011](ADR-0011-rest-commands-and-kafka-events.md)
- **Date:** 2026-12-25
- **Deciders:** SeatFlow Architecture / Engineering

## Context

Completing a ticket purchase spans four bounded contexts (`order-service`, `reservation-service`, `payment-service`, and `ticket-service`), each owning an isolated PostgreSQL database. Distributed two-phase commit (2PC/XA) across microservices and Kafka is unsuitable for availability and scalability. Any step can fail or time out (hold expired, payment declined, duplicate delivery), requiring deterministic forward recovery or compensating actions.

## Decision

We implement the **Checkout Saga** using **centralized Saga Orchestration owned by `order-service`**. Transport follows [ADR-0011](ADR-0011-rest-commands-and-kafka-events.md): REST commands and Kafka result events, with Transactional Outbox and Idempotent Inbox.

1. `order-service` persists saga state in `order_db` alongside outbox messages in a single local transaction.
2. `order-service` sends REST commands to `reservation-service` and `payment-service`, then waits for Kafka result events. `ticket-service` consumes `order.confirmed` and publishes the issue result.
3. Every participating service records processed message IDs in its local inbox table and emits outcome events via its local outbox table.
4. Saga timeout handling in `order-service` triggers explicit compensations if a step exceeds its deadline.

*(Exact command/event names, topic mappings, and timeout durations MUST align with `docs/domain/DOMAIN_EVENTS_AND_COMMANDS.md` once reconciled.)*

## Alternatives Considered

| Option | Pros | Cons | Why not chosen |
|---|---|---|---|
| Pure Event Choreography | No central coordinator | Workflow state is scattered across 4 services; cyclic dependencies, timeout handling, and stuck-saga observability become hard to reason about | Checkout has a clear owner (`order-service`) and multiple failure/compensation branches |
| Synchronous REST orchestration | Simpler mental model | Temporal coupling: slow payment or downstream hiccup blocks threads and leaves partial states on network timeouts | Violates resilience goals under load |

## Consequences

- **Positive:** Single source of truth for checkout progress and stuck-saga monitoring in `order_db`; explicit compensation paths; decoupled participants.
- **Negative / Trade-offs:** Requires outbox/inbox plumbing in each saga participant and careful correlation ID propagation.
- **Follow-up actions:** Reconcile exact saga state machine and message schemas against `DOMAIN_EVENTS_AND_COMMANDS.md` during Phase 2.
