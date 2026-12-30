# ADR-0005: Event-Driven Context Snapshots and Local Read Projections

- **Status:** Superseded by [ADR-0007](ADR-0007-show-publication-and-sale-control-projection.md)
- **Date:** 2026-12-25
- **Deciders:** SeatFlow Architecture / Engineering

## Context

Hot-path operations — holding seats in `reservation-service` and validating QR check-ins at gates in `ticket-service` — require context owned by `event-service` (shows, ticket tiers, pricing/sales windows) and `venue-service` (versioned seat layouts, sections, seats, gates). Querying upstream services synchronously over REST on every hold or gate scan introduces latency, availability coupling, and risk of layout mutation mid-sale.

## Decision

We propagate cross-context reference data asynchronously via **Apache Kafka domain events** into **local snapshots / read-only projections**:

1. **Show Seat Inventory Initialization:** When a show is published/opened for sale (anchored to an immutable `VenueLayoutVersion`), `reservation-service` consumes the corresponding domain event(s) and materializes show-scoped seat inventory and tier/price context inside `reservation_db`. Holding a seat executes **100% locally** inside `reservation-service` with zero synchronous calls to `event-service` or `venue-service`.
2. **Gate & Show Projection for Check-in:** `ticket-service` maintains lightweight local read projections of relevant show/gate metadata fed by events from `venue-service` / `event-service`, enabling low-latency check-in validation inside `ticket_db`.
3. **Immutable Layout Versioning:** Once a show references a `VenueLayoutVersion`, that layout version is immutable in `venue-service`, guaranteeing snapshot consistency.

*(Exact upstream/downstream relationships and event payloads MUST be verified against `docs/domain/DOMAIN_RELATIONSHIPS.md` and `docs/domain/DOMAIN_EVENTS_AND_COMMANDS.md` once uploaded.)*

## Alternatives Considered

| Option | Pros | Cons | Why not chosen |
|---|---|---|---|
| Runtime synchronous REST lookups on hold / check-in | No local projection storage | High latency on hot path; `venue-service` or `event-service` outage breaks seat reservation and gate check-in | Creates a distributed monolith on critical user paths |

## Consequences

- **Positive:** High autonomy and sub-millisecond local DB lookups on hot paths (`reservation-service`, `ticket-service`); immunity to upstream service restarts.
- **Negative / Trade-offs:** Eventual consistency window (~milliseconds to seconds) between publishing a show/venue update and inventory readiness; handled cleanly via explicit show readiness state.
- **Follow-up actions:** Map projection tables to source events when reconciling `DATABASE_DESIGN.md` and `DOMAIN_TO_DATABASE_TRACEABILITY.md`.
