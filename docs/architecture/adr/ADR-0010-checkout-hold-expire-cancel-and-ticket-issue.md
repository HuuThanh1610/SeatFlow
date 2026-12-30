# ADR-0010: Checkout Hold, Expire, Cancel, and Ticket Issue

- **Status:** Accepted; transport amended by ADR-0011
- **Date:** 2026-12-29
- **Deciders:** SeatFlow product owner
- **Amends:** [ADR-0008](ADR-0008-checkout-saga-steps-from-database-flows.md), [ADR-0009](ADR-0009-mvp-product-baseline-v1.1.md)

## Context

Three checkout points were still open after PRS v1.1.0: seat state after a successful authorize, whether expire and cancel apply to Reservation, Order, or both, and whether ticket issue needs a second confirmation.

## Decision

1. A successful authorize leaves Show Seats `HELD`. Seats become `BOOKED` only after capture succeeds.
2. A definitive capture failure releases seats only after authorization is voided. An unknown capture or an unfinished void keeps the seats held.
3. Reservation expiry and Order expiry are separate. Reservation Service releases seats. Order Service owns checkout state and does not write Reservation data.
4. Order gains `CANCEL_PENDING` and `PAYMENT_RECONCILIATION_REQUIRED`. Reservation gains `RELEASED`.
5. Order becomes `CONFIRMED` only after both `payment.captured` and `reservation.confirmed`. Ticket Service then consumes `order.confirmed` and publishes `tickets.issued`. No admin approval is required.

## Consequences

- PRS v1.2.0 is the current product baseline.
- Command and event transport is closed by ADR-0011.
