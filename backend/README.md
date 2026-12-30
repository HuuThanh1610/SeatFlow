# SeatFlow Backend

Local aggregator: `backend/pom.xml`. Each service also builds independently from its own `pom.xml` after `seatflow-platform` is installed.

M0 includes service skeletons, Flyway baselines from Database Design v2.1.0, correlation IDs, `Idempotency-Key`, outbox relay, inbox de-duplication, and health endpoints. Business APIs start in later milestones.

Do not copy Database Design v2.0.0 DDL into Flyway.

```bash
./scripts/dev-up.sh
cd backend && ./mvnw -DskipTests package
cd .. && ./scripts/run-local-services.sh start
./scripts/health-check.sh
```
