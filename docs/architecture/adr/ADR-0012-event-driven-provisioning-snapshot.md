# ADR-0012: Event Sends the Provisioning Snapshot to Reservation

- **Status:** Accepted
- **Date:** 2026-12-29
- **Deciders:** SeatFlow product owner
- **Amends:** [ADR-0007](ADR-0007-show-publication-and-sale-control-projection.md), points 1 and 2

## Context

ADR-0007 had Event ask Reservation to provision inventory, and Reservation then read show, tier, and layout data back from Event and Venue. That created a two-way dependency between Event and Reservation inside one process, and provisioning could stall when either service was unavailable.

## Decision

1. Event validates the organizer, show, and ticket tiers, then reads the layout version from Venue.
2. Event builds a provisioning snapshot: show ID, layout version ID, seats, section eligibility, and the tier data Reservation needs.
3. Event sends a provision command with that snapshot to Reservation. Following [ADR-0011](ADR-0011-rest-commands-and-kafka-events.md), the command uses REST with an idempotency key.
4. Reservation creates `show_seats` from the snapshot only. It does not call Event or Venue.
5. Reservation publishes the provisioning result to Kafka. Event updates readiness and publishes the sale-control event.

The sale-control projection, hold path, and check-in rules in ADR-0007 are unchanged.

## Alternatives Considered

| Option | Pros | Cons | Why not chosen |
|---|---|---|---|
| Keep the ADR-0007 API reads | Small command | Two-way synchronous dependency | Harder to recover when one service is down |
| Send the snapshot over Kafka | No synchronous call | Large messages; a command sent as an event | Conflicts with ADR-0011 |

## Consequences

- **Positive:** Event is the single orchestration point. Reservation can provision without Event or Venue being reachable.
- **Trade-offs:** The request can be large for big venues. Size limits or batching belong in the API contract.
- **Follow-up:** Define the provision endpoint and payload, the result event name, and the topic for sale-control events. `DATABASE_FLOWS.md` section 1 still describes the old flow and is updated with Database Design v2.1.0.
