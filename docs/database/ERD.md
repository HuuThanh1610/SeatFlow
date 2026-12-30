# SeatFlow ERD Overview

The diagrams below show service-local relationships. Cross-service UUID references are intentionally shown as notes, not foreign-key relationships.

## Identity DB

```mermaid
erDiagram
  USERS ||--o{ USER_ROLES : has
  ROLES ||--o{ USER_ROLES : assigned
  USERS ||--o{ REFRESH_TOKEN_SESSIONS : owns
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
  SHOW_SALE_CONTROLS ||--o{ SHOW_SEATS : governs
  RESERVATIONS ||--o{ RESERVATION_HISTORY : records
  RESERVATION_ITEMS ||--o{ RESERVATION_HISTORY : may_reference
```

## Order DB

```mermaid
erDiagram
  ORDERS ||--|{ ORDER_ITEMS : contains
  ORDERS ||--o| CHECKOUT_SAGAS : coordinates
  CHECKOUT_SAGAS ||--o{ CHECKOUT_SAGA_STEPS : executes
  ORDERS ||--o{ ORDER_HISTORY : records
```

## Payment DB

```mermaid
erDiagram
  PAYMENT_INTENTS ||--o{ PAYMENT_ATTEMPTS : attempts
```

## Ticket DB

```mermaid
erDiagram
  TICKETS ||--o| TICKET_QR_CREDENTIALS : authenticates
  TICKETS ||--o| CHECK_INS : consumes
  TICKETS ||--o{ CHECK_IN_ATTEMPTS : scans
  TICKETS ||--o{ TICKET_HISTORY : records
```

## Cross-service references (not foreign keys)

- Event → Venue: `venue_id`, `venue_layout_version_id`.
- Reservation → Event/Venue: `show_id`, `ticket_tier_id`, `venue_seat_id`.
- Order → Reservation/Event: `reservation_id`, `show_id`.
- Payment → Order: `order_id`.
- Ticket → Order/Event/Venue: `order_id`, `order_item_id`, `show_id`, `venue_seat_id`.
- Ticket check-in authorization uses show/event staff and venue gate identifiers validated through service contracts.
