# SeatFlow ERD v2.1.0

Cross-service UUID references are notes, not foreign keys.

## Identity DB

Amended by ADR-0013. Profile only.

```mermaid
erDiagram
  USERS {
    uuid id PK
    string email
    string display_name
    string status
  }
```

## Event DB

```mermaid
erDiagram
  ORGANIZER_ACCOUNTS ||--o{ ORGANIZER_MEMBERSHIPS : has
  EVENTS ||--o{ SHOWS : schedules
  SHOWS ||--o{ TICKET_TIERS : offers
  TICKET_TIERS ||--o{ TIER_SECTION_ELIGIBILITY : permits
  SHOWS ||--o{ EVENT_STAFF_ASSIGNMENTS : assigns
  SHOWS ||--o{ SHOW_SALE_WINDOWS : controls
```

## Venue DB

```mermaid
erDiagram
  VENUES ||--o{ VENUE_LAYOUT_VERSIONS : versions
  VENUE_LAYOUT_VERSIONS ||--o{ VENUE_SECTIONS : contains
  VENUE_SECTIONS ||--o{ VENUE_SEATS : contains
  VENUES ||--o{ VENUE_GATES : has
```

## Reservation DB

```mermaid
erDiagram
  RESERVATIONS ||--|{ RESERVATION_ITEMS : contains
  SHOW_SEATS ||--o{ RESERVATION_ITEMS : snapshots
  RESERVATIONS ||--o| RESERVATION_PROTECTIONS : protects
  RESERVATION_PROTECTIONS ||--o{ RESERVATION_RECONCILIATIONS : tracks
  RESERVATIONS ||--o{ RESERVATION_CLEANUP_SEATS : cleans
  SHOW_SEATS ||--o{ RESERVATION_CLEANUP_SEATS : records
  RESERVATIONS ||--o{ RESERVATION_HISTORY : records
```

`show_sale_controls.show_id` governs inventory readiness. It is not a foreign key to `show_seats`.

## Order DB

```mermaid
erDiagram
  ORDERS ||--|{ ORDER_ITEMS : contains
  ORDERS ||--o| CHECKOUT_SAGAS : coordinates
  CHECKOUT_SAGAS ||--o{ CHECKOUT_SAGA_STEPS : executes
  CHECKOUT_SAGAS ||--o{ CHECKOUT_SAGA_RECONCILIATIONS : tracks
  CHECKOUT_SAGAS ||--o{ ANOMALY_INVENTORY_CLEANUPS : observes
  ORDERS ||--o{ ORDER_HISTORY : records
```

## Payment DB

```mermaid
erDiagram
  PAYMENT_INTENTS ||--o{ PAYMENT_ATTEMPTS : attempts
  PAYMENT_INTENTS ||--o{ PAYMENT_ANOMALIES : flags
  PAYMENT_ANOMALIES ||--o| PAYMENT_ANOMALY_REMEDIATIONS : remediates
  PAYMENT_ANOMALIES ||--o{ PAYMENT_ATTEMPTS : corrective
  PAYMENT_ATTEMPTS ||--o| PAYMENT_RECONCILIATIONS : unknown
  PAYMENT_INTENTS ||--o{ CHECKOUT_DECISION_PERMITS : permits
```

## Ticket DB

```mermaid
erDiagram
  TICKETS ||--o| TICKET_QR_CREDENTIALS : authenticates
  TICKETS ||--o| CHECK_INS : consumes
  TICKETS ||--o{ CHECK_IN_ATTEMPTS : scans
  TICKETS ||--o{ TICKET_HISTORY : records
  TICKETS ||--o| TICKETS : replaces
```

## Cross-service references

- Event → Venue: `venue_id`, `venue_layout_version_id`.
- Reservation → Event/Venue: `show_id`, `ticket_tier_id`, `venue_seat_id`.
- Reservation → Order: `order_id` after checkout starts.
- Order → Reservation/Event: `reservation_id`, `show_id`.
- Payment → Order: `order_id`.
- Ticket → Order/Reservation/Event/Venue: `order_id`, `order_item_id`, `show_seat_id`, `show_id`, `venue_seat_id`.
