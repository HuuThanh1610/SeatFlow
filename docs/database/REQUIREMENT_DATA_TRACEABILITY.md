# Requirement-to-Data Traceability

| Requirement / invariant | Owning service | Main tables | Enforcement |
|---|---|---|---|
| User authentication and roles | Identity | `users`, `roles`, `user_roles`, `refresh_token_sessions` | Unique email/role assignment; hashed refresh token |
| Organizer membership | Event | `organizer_accounts`, `organizer_memberships` | Unique organizer/user membership |
| Event and show lifecycle | Event | `events`, `shows`, `show_sale_windows` | CHECK constraints and service transition rules |
| Immutable venue layout | Venue | `venue_layout_versions`, `venue_sections`, `venue_seats` | Unique version/seat identifiers; immutable-after-publication policy |
| Tier-to-section eligibility | Event | `ticket_tiers`, `tier_section_eligibility` | Composite uniqueness and service validation |
| One inventory row per physical seat per show | Reservation | `show_seats` | UNIQUE `(show_id, venue_seat_id)` |
| No double hold | Reservation | `show_seats`, `reservations`, `reservation_items` | Row locks, ownership guard and CHECK constraints |
| Atomic multi-seat hold | Reservation | `reservations`, `reservation_items`, `show_seats` | One local transaction; all-or-nothing |
| Idempotent hold request | Reservation | `reservation_idempotency` | Unique client/key scope and request hash |
| Show must be sale-ready | Reservation | `show_sale_controls` | Versioned local projection checked before seat locking |
| Price consistency | Event/Reservation/Order | `ticket_tiers`, `show_seats`, `reservation_items`, `order_items` | Price snapshots and immutable checkout amount |
| Persisted checkout workflow | Order | `orders`, `checkout_sagas`, `checkout_saga_steps` | Local transaction and idempotent step transitions |
| One logical payment intent per order | Payment | `payment_intents` | UNIQUE `order_id` |
| Payment attempt audit | Payment | `payment_attempts`, `provider_webhook_events` | Unique provider references/event IDs |
| No ticket before confirmed order | Ticket | `tickets`, `inbox_messages` | Consume `order.confirmed`; dedupe event |
| One ticket per order item | Ticket | `tickets` | UNIQUE `order_item_id` |
| One ticket per show seat | Ticket | `tickets` | UNIQUE `(show_id, venue_seat_id)` |
| QR secret not stored raw | Ticket | `ticket_qr_credentials` | Store hash only |
| Single-use check-in | Ticket | `tickets`, `check_ins` | Conditional update and UNIQUE ticket check-in |
| Reliable event publication | Each publisher | `outbox_events` | Business state + outbox in same transaction |
| Idempotent event consumption | Each consumer | `inbox_messages` | Unique message ID and local transaction |

## Items requiring product/architecture confirmation

- Per-order ticket maximum and per-tier maximum interaction.
- Exact Show sale-window rules and Event/Show publication semantics.
- `show_sale_controls` event contract, version ordering and staleness policy.
- Check-in time window and authoritative owner of that policy.
- Ticket void/reissue policy.
- Retention period for operational and audit data.
