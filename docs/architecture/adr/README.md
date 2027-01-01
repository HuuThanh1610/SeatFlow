# Architecture Decision Records (ADRs)

Significant architectural choices in **SeatFlow** are recorded as Markdown files in this folder using [`ADR-0000-template.md`](ADR-0000-template.md). A superseded ADR stays in the folder; the replacement records the new decision.

## Index

| ADR | Title | Status | Date |
|---|---|---|---|
| [ADR-0001](ADR-0001-monorepo-and-repository-layout.md) | Monorepo Strategy and Standard Repository Layout | Accepted | 2026-12-25 |
| [ADR-0002](ADR-0002-backend-build-and-runtime-stack.md) | Backend Build System and Java Runtime Stack (Maven + Java 21 + Spring Boot 3.4) | Accepted | 2026-12-25 |
| [ADR-0003](ADR-0003-orchestrated-checkout-saga.md) | Orchestrated Checkout Saga in Order Service | Accepted; amended by ADR-0008 and ADR-0011 | 2026-12-25 |
| [ADR-0004](ADR-0004-seat-concurrency-and-hold-expiration.md) | Seat Concurrency Control and Hold Expiration Strategy | Superseded by ADR-0006 | 2026-12-25 |
| [ADR-0005](ADR-0005-event-driven-context-snapshots-and-projections.md) | Event-Driven Context Snapshots and Local Read Projections | Superseded by ADR-0007 | 2026-12-25 |
| [ADR-0006](ADR-0006-seat-locking-aligned-with-database-design.md) | Pessimistic Seat Locking Aligned with Database Design v2.0.0 | Accepted | 2026-12-28 |
| [ADR-0007](ADR-0007-show-publication-and-sale-control-projection.md) | Show Publication, Inventory Provisioning, and Sale-Control Projection | Accepted; amended by ADR-0012 | 2026-12-28 |
| [ADR-0008](ADR-0008-checkout-saga-steps-from-database-flows.md) | Checkout Saga Steps and Payment Uncertainty | Accepted; amended by ADR-0009, ADR-0010, and ADR-0011 | 2026-12-28 |
| [ADR-0009](ADR-0009-mvp-product-baseline-v1.1.md) | MVP Product Baseline after PRS v1.1.0 | Accepted; amended by ADR-0010 | 2026-12-28 |
| [ADR-0010](ADR-0010-checkout-hold-expire-cancel-and-ticket-issue.md) | Checkout Hold, Expire, Cancel, and Ticket Issue | Accepted; amended by ADR-0011 | 2026-12-29 |
| [ADR-0011](ADR-0011-rest-commands-and-kafka-events.md) | REST Commands and Kafka Domain Events | Accepted | 2026-12-29 |
| [ADR-0012](ADR-0012-event-driven-provisioning-snapshot.md) | Event Sends the Provisioning Snapshot to Reservation | Accepted | 2026-12-29 |
| [ADR-0013](ADR-0013-keycloak-oidc-jwt-rbac.md) | Keycloak as Identity Provider with OIDC, JWT, and RBAC | Accepted | 2027-01-01 |
