# ADR-0007: Show Publication, Inventory Provisioning, and Sale-Control Projection

- **Status:** Accepted; points 1 and 2 amended by [ADR-0012](ADR-0012-event-driven-provisioning-snapshot.md)
- **Date:** 2026-12-28
- **Deciders:** SeatFlow Architecture / Engineering
- **Supersedes:** [ADR-0005](ADR-0005-event-driven-context-snapshots-and-projections.md)

## Context

[ADR-0005](ADR-0005-event-driven-context-snapshots-and-projections.md) assumed that publishing a show would push a full seat snapshot over Kafka, and that Ticket Service would keep local gate and show projections. [`DATABASE_FLOWS.md`](../../database/DATABASE_FLOWS.md) describes a different publication flow, and the ticket DDL has no gate or show projection tables.

## Decision

1. **Publication.** Event Service validates organizer membership and venue/layout references, then commits show provisioning state together with `show.inventory.provision.requested` in its outbox.
2. **Provisioning.** Reservation Service consumes that message with inbox deduplication, reads the immutable show, tier, and layout data through service APIs, and creates one `show_seats` row per physical seat. Non-sellable seats become `BLOCKED`. The result is published through the reservation outbox. A partially provisioned show is never bookable.
3. **Sale control.** Event Service owns the show lifecycle and publishes versioned sale-control changes. Reservation Service stores them in `show_sale_controls` and applies only newer `source_version` values. A show is reservable only when the local projection says the show is `PUBLISHED`, inventory is `READY`, and the current time is inside the sale window. If the projection is missing, Reservation fails closed.
4. **Hold path.** After provisioning, a hold uses only local `reservation_db` data. Reservation does not call Event or Venue while deciding seat ownership.
5. **Check-in.** Ticket Service validates staff and gate context through service-owned data or APIs, as stated in `DATABASE_FLOWS.md`. No gate projection table is added until the domain documents require one.

Exact event payloads, version semantics, and the maximum acceptable projection delay remain open ([DB-OD-02](../../database/OPEN_DECISIONS.md), [DB-OD-03](../../database/OPEN_DECISIONS.md)).

## Alternatives Considered

| Option | Pros | Cons | Why not chosen |
|---|---|---|---|
| Full layout snapshot inside the publication event | Reservation needs no API read | Large messages; the uploaded flow uses API reads during provisioning | Conflicts with `DATABASE_FLOWS.md` |
| Synchronous Event/Venue lookup on every hold | Always fresh | Hold path depends on two other services | The baseline requires a local projection before inventory mutation |

## Consequences

- **Positive:** Hold latency does not depend on Event or Venue. Provisioning stays consistent with the immutable layout version pinned on the show.
- **Trade-offs:** Provisioning depends on Event and Venue being reachable. Reservation currently has an outbox but no `inbox_messages` table, although it consumes events. That gap is [OQ-25](../PROJECT_REPOSITORY_BLUEPRINT.md#133-open-questions).
- **Follow-up:** Define the sale-control event contract before Event and Reservation integration.
