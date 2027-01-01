# api-gateway

Spring Cloud Gateway module. Routes `/api/v1/*` to local services, propagates `X-Correlation-ID`, requires `Idempotency-Key` on mutating `/api/**` requests, validates Keycloak JWT, and exposes health. Rate limiting comes after M1.

```text
src/main/java/com/seatflow/gateway/
├── ApiGatewayApplication.java
├── config/
└── filter/
```
