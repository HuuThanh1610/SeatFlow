# Domain-to-Database Traceability v2.1.0

| Domain rule | Owner | Tables | Enforcement |
|---|---|---|---|
| OD-01 / OD-02 ticket limits | Event, Reservation, Order | `ticket_tiers.max_per_order`, reservation/order item counts | Service validation; Order max 4 |
| OD-03 Event/Show lifecycle | Event | `events.status`, `shows.status` | CHECK without `SALES_CLOSED` |
| OD-04 sale-control projection | Reservation | `show_sale_controls.source_version` | Ignore older versions |
| OD-05 check-in window | Ticket | `check_ins`, `check_in_attempts` | Service rule; timestamps UTC |
| OD-06 ticket replacement | Ticket | `tickets.replaces_ticket_id`, partial unique `ACTIVE` | Unique order item; one `ACTIVE` per Show Seat |
| OD-07 money | Event, Reservation, Order, Payment | `price_amount`, `unit_price`, `amount` as `BIGINT` | `CHECK (currency = 'VND')` |
| OD-08 retention | All | Transaction tables | No automatic delete in MVP |
| OD-09 hold and UNKNOWN | Reservation, Order, Payment | `reservations.expires_at`, protection, saga reconciliation | Worker releases only `ACTIVE` |
| CHK-01 seats stay `HELD` until Capture | Reservation | `show_seats.status` | Confirm only after Capture |
| CHK-02 expire/cancel orchestration | Order, Reservation | `orders`, `reservations`, `checkout_sagas` | Order commands; Reservation releases seats |
| CHK-03 tickets after `order.confirmed` | Ticket | `tickets`, `inbox_messages` | Consume confirmed event only |
| COM-01 REST + Kafka | All | `outbox_events`, `inbox_messages`, idempotency tables | Local transaction with business write |
| Direction B | Reservation, Order | `reservation_protections`, `checkout_sagas.protection_id` | No `expires_at` extension after reconcile |
| Protection vs reconciliation | Reservation, Order | `reservation_protections`, `reservation_reconciliations`, `checkout_saga_reconciliations` | One Protection; one `PENDING` reconciliation |
| `cancellationRequested` | Order | `checkout_sagas.cancellation_requested` | Independent of Order status |
| `checkoutFinalization` | Order | `checkout_sagas.checkout_finalization` | CHECK of reason pairing; optimistic `version` |
| CheckoutDecisionPermit | Payment, Order | `checkout_decision_permits`, `payment_intents.version`, `checkout_sagas.last_permit_id` | Permit and anomaly open serialize on Intent |
| Payment anomaly | Payment, Order | `payment_anomalies`, `payment_anomaly_remediations`, saga anomaly gate | Unique open anomaly per Intent |
| Corrective attempts | Payment | `payment_attempts.workflow_type`, `anomaly_id` | CHECK pairing; history not overwritten |
| Anomaly inventory cleanup | Order, Reservation | `anomaly_inventory_cleanups`, `reservation_cleanup_seats` | Unique `anomaly_id`; per-seat outcomes |
| Compensation complete | Order | `refund_status`, `reservation_release_status` | `COMPENSATED` only when both succeed |
| ADR-0013 identity profile | Identity, Keycloak | Identity `users`; Keycloak realm | `users.id` = `sub`; no password hash in `identity_db` |
| Idempotency scope | Each mutating service | `*_idempotency` | Unique caller + scope + key |
| Seat reuse after terminal reservation | Reservation | `reservation_items` | No `UNIQUE (show_seat_id)` |
| No double hold | Reservation | `show_seats` | Row lock, ownership CHECK, unique inventory row |
| One Ticket per Order Item | Ticket | `tickets.order_item_id` | UNIQUE |
| QR secret not stored | Ticket | `ticket_qr_credentials.token_hash` | Hash only |
| Single-use check-in | Ticket | `check_ins.ticket_id` | UNIQUE |

CHK-01, CHK-02 and CHK-03 remain CLOSED. This mapping does not reopen them.
