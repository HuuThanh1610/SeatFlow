# SeatFlow Database Flows v2.1.0

These flows describe local writes. REST commands and Kafka events follow Contract 0.5.0. Checkout order is Authorize, then Capture, then Confirm. ADR-0010 and State Machine 0.14.4 supersede the confirm-before-capture sequence in Database Design v2.0.0 flows.

## 1. Show publication and inventory provisioning

1. Event validates Organizer, Show and Ticket Tiers, then reads Layout Version from Venue.
2. Event sends a provision command with the snapshot. Reservation does not call Event or Venue.
3. Reservation creates `show_seats` from the snapshot and returns the result through the outbox.
4. Event updates readiness and publishes a versioned sale-control event.
5. Reservation inbox applies the projection only when `source_version` is newer.

A Show is reservable only when the local projection is `PUBLISHED`, inventory `READY`, and inside the sale window.

## 2. Seat hold

1. Validate `show_sale_controls` before locking seats.
2. Lock requested `show_seats` in ID order.
3. Create Reservation `ACTIVE` and items. Seats become `HELD`. `expires_at` is database time plus 10 minutes.
4. Write outbox and idempotency in the same transaction.

Do not call other services while inventory rows are locked. A Show Seat may be held again after the previous Reservation ends.

## 3. Start checkout

1. Order creates `PENDING_PAYMENT` and a Saga with `checkout_finalization = OPEN`.
2. Order sends RSV-CMD-02.
3. Reservation stores `order_id`, moves to `CHECKOUT_PENDING`, and may extend once. Seats stay `HELD`.

## 4. Happy-path checkout

1. Payment creates Intent `CREATED`.
2. Order writes Authorize to the outbox only while finalization is `OPEN`, cancel is false, and anomaly is not `OPEN`.
3. Authorize success leaves seats `HELD`. Intent `AUTHORIZED`.
4. Capture success sets Intent `CAPTURED`. Seats stay `HELD`.
5. Order requests `CheckoutDecisionPermit` for `CONFIRM`. Without a permit, Order does not commit Confirm.
6. Order commits `CONFIRM_COMMITTED` and writes Confirm to the outbox.
7. Reservation Confirm is all-or-nothing: Reservation `CONFIRMED`, seats `BOOKED`.
8. Order `CONFIRMED` after `payment.captured` and `reservation.confirmed`. Outbox writes `order.confirmed`.
9. Ticket inbox creates all Tickets of the Order in one transaction.

## 5. Reconciliation and Direction B

1. Attempt `UNKNOWN` creates `payment_reconciliations` and a Saga reconciliation row.
2. For Authorize, Capture or Void `UNKNOWN` that must protect seats, Order sends Mark with `protectionId` and `reconciliationId`.
3. Reservation stores Protection `ACTIVE` and reconciliation `PENDING`. Reservation `RECONCILIATION_REQUIRED`. Seats stay `HELD`. Expiry does not release them.
4. After provider reconciliation, if another Payment operation is still needed, Order sends `CONTINUE_PROTECTED`.
5. If seats still belong to the Reservation, Order continues Capture and Confirm. `expires_at` is not extended.
6. Final Resolve `CONFIRM` or `RELEASE` uses `protectionId` and `expectedReconciliationId` when a reconciliation is still `PENDING`.

Refund `UNKNOWN` is tracked on Order and Payment. It does not default to Mark.

## 6. Cancel, expire, release

- Cancel while finalization is `OPEN` sets `cancellation_requested`.
- After `CONFIRM_COMMITTED`, cancel is rejected with `CANCEL_REJECTED_FINALIZATION_COMMITTED`.
- `CHECKOUT_PENDING` past deadline emits `reservation.hold-deadline-reached`. Order expires only after Payment is safe and cancel is false.
- Release/Expire outside compensation updates every remaining owned seat in one Reservation transaction.
- Order reaches `CANCELLED`, `PAYMENT_FAILED` or `EXPIRED` only after Reservation confirms seat handling.

## 7. Compensation and per-seat cleanup

1. Capture after cancel, or Capture without confirmable seats, requires compensation.
2. Order commits `COMPENSATION_COMMITTED` and writes checkout Refund to the outbox.
3. After Refund succeeds, Order sends Release or Resolve `RELEASE`.
4. Compensation cleanup writes one `reservation_cleanup_seats` row per seat.
5. `PARTIAL` remains until remaining owned seats are cleaned. Reservation then emits `reservation.cleanup-completed`.
6. Order sets `COMPENSATED` only when `refund_status = SUCCEEDED` and `reservation_release_status = COMPLETED`.

## 8. Anomaly remediation

1. Conflicting provider result opens `payment_anomalies` and blocks ordinary Payment commands.
2. Payment issues no `CheckoutDecisionPermit` while the Anomaly is `OPEN`.
3. Corrective Void/Refund creates a new Attempt with `anomaly_id`. This does not go through Checkout Saga outbox.
4. Late Capture success always corrective-refunds. Inventory only decides cleanup.
5. If Saga is still `OPEN` after that refund, Order commits `COMPENSATION_COMMITTED`, then `COMPENSATING` / `COMPENSATED`.
6. If Reservation or Order is already `CONFIRMED`, MVP uses manual review. No Release.

## 9. Check-in

1. Ticket verifies QR hash, check-in window, staff assignment and gate before opening a transaction.
2. In one transaction, Ticket moves `ACTIVE` to `USED` and inserts `check_ins`.
3. Unique `check_ins.ticket_id` prevents a second successful check-in.
