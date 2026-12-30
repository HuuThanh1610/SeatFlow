# api-gateway

M0 skeleton. Routes `/api/v1/*` to local services, propagates `X-Correlation-ID`, requires `Idempotency-Key` on mutating `/api/**` requests, and exposes health. JWT validation and rate limiting come after Identity.
