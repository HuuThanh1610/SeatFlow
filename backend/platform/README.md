# seatflow-platform

Technical-only library for servlet services. It holds no domain classes, DTOs, or JPA entities.

- `X-Correlation-ID` on every request
- Outbox relay to the service topic
- Inbox insert with duplicate skip
- `Idempotency-Key` store and replay when the service schema has an idempotency table
