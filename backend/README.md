# SeatFlow Backend

Local aggregator: `backend/pom.xml`. Each service also builds independently from its own `pom.xml` after `seatflow-platform` is installed.

Each domain service is a standard Maven Spring Boot module:

```text
backend/<service>/
├── pom.xml
└── src/
    ├── main/
    │   ├── java/com/seatflow/<context>/
    │   │   ├── <Context>ServiceApplication.java
    │   │   ├── domain/
    │   │   ├── application/
    │   │   ├── infrastructure/
    │   │   └── interfaces/
    │   └── resources/
    │       ├── application.properties
    │       └── db/migration/
    └── test/java/com/seatflow/<context>/
```

Package layout follows the repository blueprint: `domain`, `application`, `infrastructure`, `interfaces`. Business APIs start in later milestones.

M0 includes service skeletons, Flyway baselines from Database Design v2.1.0, correlation IDs, `Idempotency-Key`, outbox relay, inbox de-duplication, and health endpoints.

M1 adds Keycloak, JWT resource-server security, Identity profile APIs, and RBAC probes. See [ADR-0013](../docs/architecture/adr/ADR-0013-keycloak-oidc-jwt-rbac.md).

Do not copy Database Design v2.0.0 DDL into Flyway.

```bash
./scripts/dev-up.sh
cd backend && ./mvnw test
cd backend && ./mvnw -DskipTests package
cd .. && ./scripts/run-local-services.sh start
./scripts/health-check.sh
./scripts/m1-token.sh attendee Attendee_local_1
```
