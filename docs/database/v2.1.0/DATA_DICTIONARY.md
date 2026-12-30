# SeatFlow Data Dictionary v2.1.0

Column-level CHECK lists are in the DDL. This dictionary records ownership and meaning.

## identity_db — 4

| Table | Purpose |
|---|---|
| `users` | User identity and account lifecycle |
| `roles` | Platform roles |
| `user_roles` | User-to-role assignments |
| `refresh_token_sessions` | Hashed refresh-token sessions |

## event_db — 10

| Table | Purpose |
|---|---|
| `organizer_accounts` | Organizer profile |
| `organizer_memberships` | Membership and organizer role |
| `events` | Event root. Status includes `COMPLETED` |
| `shows` | Show root. Lifecycle `DRAFT`, `PUBLISHED`, `CANCELLED`, `COMPLETED`. No `SALES_CLOSED` |
| `ticket_tiers` | Price `BIGINT` VND. `max_per_order` 1–4 |
| `tier_section_eligibility` | Sections eligible for a tier |
| `event_staff_assignments` | Gate staff authorization |
| `show_sale_windows` | Sale open/close timestamps |
| `outbox_events` | Event outbox |
| `inbox_messages` | Event inbox |

## venue_db — 5

| Table | Purpose |
|---|---|
| `venues` | Venue identity |
| `venue_layout_versions` | Immutable layout versions |
| `venue_sections` | Sections in a layout version |
| `venue_seats` | Physical seats |
| `venue_gates` | Check-in gates |

## reservation_db — 11

| Table | Purpose |
|---|---|
| `show_sale_controls` | Versioned sale-control projection. `SALES_CLOSED` is not a Show lifecycle state |
| `show_seats` | Per-show inventory, owner and `BIGINT` price |
| `reservations` | Reservation root. Status includes checkout, reconciliation and `RELEASED`. `order_id` is set at Start checkout. `extension_count` is 0 or 1 |
| `reservation_items` | Seat and price snapshot. No `UNIQUE (show_seat_id)` |
| `reservation_protections` | One Protection per Reservation. `ACTIVE`, `CONFIRMED`, `RELEASED` |
| `reservation_reconciliations` | One record per accepted Mark. At most one `PENDING` per Protection |
| `reservation_cleanup_seats` | Per-seat compensation cleanup. Reservation owns this record |
| `reservation_idempotency` | Unique `(caller_id, command_scope, idempotency_key)` |
| `reservation_history` | Append-only reservation transitions |
| `outbox_events` | Reservation outbox |
| `inbox_messages` | Reservation inbox for sale-control and related events |

## order_db — 10

| Table | Purpose |
|---|---|
| `orders` | Order root. Statuses from Decision Log. `ticket_issuance_status` is `PENDING`, `ISSUED` or `FAILED` |
| `order_items` | Immutable purchase snapshot, including `show_seat_id` |
| `checkout_sagas` | Process-manager state: protection, cancellation, finalization, refund, release observation, anomaly gate, last permit |
| `checkout_saga_steps` | Saga step attempts |
| `checkout_saga_reconciliations` | Order-created `reconciliationId` values, including Refund `UNKNOWN` that is not Marked on Reservation |
| `anomaly_inventory_cleanups` | Order-side cleanup after corrective Refund. Keyed by `anomaly_id` |
| `order_idempotency` | Unique caller + scope + key |
| `order_history` | Order transitions |
| `outbox_events` | Order outbox, including checkout Payment commands |
| `inbox_messages` | Inbox for Reservation, Payment and Ticket events |

### `checkout_sagas` fields

| Column | Meaning |
|---|---|
| `cancellation_requested` | Independent of Order status. Not cleared when leaving `CANCEL_PENDING` |
| `checkout_finalization` | `OPEN`, `CONFIRM_COMMITTED`, `RELEASE_COMMITTED`, `EXPIRE_COMMITTED`, `COMPENSATION_COMMITTED` |
| `finalization_reason` | `USER_CANCELLED`, `PAYMENT_FAILED`, `HOLD_DEADLINE_REACHED`, or null for Confirm/Compensation |
| `refund_status` | Compensation refund observation |
| `reservation_release_status` | `PENDING`, `COMPLETED`, `PARTIAL`. Observation only |
| `active_payment_anomaly_id` | Current open anomaly, if any |
| `payment_anomaly_status` | `NONE`, `OPEN`, `RESOLVED` |
| `last_permit_id` | Last accepted `CheckoutDecisionPermit` |

## payment_db — 10

| Table | Purpose |
|---|---|
| `payment_intents` | One Intent per Order. Status follows Decision Log. `version` fences permits and anomaly open |
| `payment_attempts` | Historical attempts. `workflow_type` distinguishes Checkout from corrective operations. `anomaly_id` required for remediation |
| `payment_anomalies` | Financial anomaly. At most one `OPEN` per Intent |
| `payment_anomaly_remediations` | Independent corrective workflow for one anomaly |
| `payment_reconciliations` | One reconciliation per Attempt that entered `UNKNOWN` |
| `checkout_decision_permits` | Permit serialized with anomaly open. Retry uses the same idempotency key |
| `payment_idempotency` | Unique caller + scope + key |
| `provider_webhook_events` | Deduplicated fake-provider callbacks |
| `outbox_events` | Payment outbox |
| `inbox_messages` | Payment inbox |

## ticket_db — 8

| Table | Purpose |
|---|---|
| `tickets` | One Ticket per Order Item. `show_seat_id` stored. Partial unique index for one `ACTIVE` Ticket per Show Seat. `replaces_ticket_id` for replacement |
| `ticket_qr_credentials` | Hash only |
| `check_ins` | One successful check-in per Ticket |
| `check_in_attempts` | Scan audit. No raw QR |
| `ticket_history` | Ticket lifecycle audit |
| `ticket_idempotency` | Unique caller + scope + key for replacement and similar commands |
| `outbox_events` | Ticket outbox |
| `inbox_messages` | Ticket inbox for `order.confirmed` |

## Conventions

- UUID primary keys.
- `timestamptz` UTC.
- Money `BIGINT` VND.
- Cross-service IDs are UUID references, not foreign keys.
