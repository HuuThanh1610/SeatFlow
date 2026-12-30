# SeatFlow Data Dictionary

This dictionary lists the 46 tables in the reconstructed baseline. Column-level definitions are in the service DDL files; this document explains ownership and business meaning.

## identity_db — Identity Service (4)

| Table | Purpose |
|---|---|
| `users` | User identity and account lifecycle |
| `roles` | System-level authorization roles |
| `user_roles` | User-to-role assignments |
| `refresh_token_sessions` | Hashed refresh-token sessions and revocation/expiry state |

## event_db — Event Service (10)

| Table | Purpose |
|---|---|
| `organizer_accounts` | Organizer organization/account profile |
| `organizer_memberships` | User membership and organizer-specific role |
| `events` | Event aggregate root and public event metadata |
| `shows` | Scheduled occurrence of an event; pins a venue layout version |
| `ticket_tiers` | Price and sales tier configuration for a show |
| `tier_section_eligibility` | Sections eligible for a ticket tier |
| `event_staff_assignments` | Staff authorization for an event/show |
| `show_sale_windows` | Opens/closes sale timing and operational sale policy |
| `outbox_events` | Event Service integration event outbox |
| `inbox_messages` | Event Service consumed-message deduplication |

## venue_db — Venue Service (5)

| Table | Purpose |
|---|---|
| `venues` | Venue identity and address/metadata |
| `venue_layout_versions` | Immutable, versioned venue configuration |
| `venue_sections` | Sections within a layout version |
| `venue_seats` | Physical seats within a layout version |
| `venue_gates` | Gate/check-in locations for a venue |

## reservation_db — Reservation Service (7)

| Table | Purpose |
|---|---|
| `show_sale_controls` | Versioned local projection of show readiness and sales status |
| `show_seats` | Per-show sellable inventory and current ownership |
| `reservations` | Temporary hold/confirmed/expired/cancelled reservation root |
| `reservation_items` | Seats and price snapshots in a reservation |
| `reservation_idempotency` | Safe replay and request-hash validation |
| `reservation_history` | Append-only reservation/seat transition audit |
| `outbox_events` | Reservation Service integration event outbox |

## order_db — Order Service (8)

| Table | Purpose |
|---|---|
| `orders` | Checkout/order aggregate root |
| `order_items` | Immutable purchase item and price snapshot |
| `checkout_sagas` | Persisted checkout workflow state |
| `checkout_saga_steps` | Individual saga step attempts and outcomes |
| `order_idempotency` | Safe replay of checkout requests |
| `order_history` | Order state transition audit |
| `outbox_events` | Order Service integration event outbox |
| `inbox_messages` | Order Service consumed-message deduplication |

## payment_db — Payment Service (5)

| Table | Purpose |
|---|---|
| `payment_intents` | One logical payment intent per order |
| `payment_attempts` | Authorization/capture/void attempts and outcomes |
| `provider_webhook_events` | Deduplicated fake-provider callback records |
| `outbox_events` | Payment Service integration event outbox |
| `inbox_messages` | Payment Service consumed-message deduplication |

## ticket_db — Ticket Service (7)

| Table | Purpose |
|---|---|
| `tickets` | Issued ticket and lifecycle |
| `ticket_qr_credentials` | Hash of opaque QR credential and credential status |
| `check_ins` | Successful single-use check-in record |
| `check_in_attempts` | Accepted/rejected scan attempt audit |
| `ticket_history` | Ticket lifecycle audit |
| `outbox_events` | Ticket Service integration event outbox |
| `inbox_messages` | Ticket Service consumed-message deduplication |

## Cross-service reference semantics

The following are UUID references without cross-database foreign keys:
- `users.id` referenced as `user_id` by other services.
- `venues.id` and `venue_layout_versions.id` referenced by Event Service.
- `events.id`, `shows.id`, and `ticket_tiers.id` referenced by Reservation, Order, Payment and Ticket services as needed.
- `reservations.id` referenced by Order Service.
- `orders.id` and `order_items.id` referenced by Payment and Ticket services.
- `venue_gates.id` and event staff assignment identifiers used during check-in authorization.

## Naming and data conventions

- Primary keys: UUID.
- Timestamps: `timestamptz`, stored in UTC.
- Money: `numeric(12,2)` with explicit ISO currency code.
- JSON: reserved for provider payloads or flexible metadata, not core relational state.
- State columns: constrained with CHECK constraints in the owning database.
