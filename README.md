# SeatFlow

**Event Ticketing & High-Concurrency Seat Reservation Platform**

SeatFlow is an enterprise-style microservices portfolio project designed around a core distributed-systems challenge: **selling specific venue seats under high contention without double-booking**, while keeping multi-step checkout (`hold → reserve → pay → issue QR ticket → gate check-in`) consistent across independent bounded contexts.

> **Project Status:** Product baseline is [`docs/product/PRS.md`](docs/product/PRS.md) v1.2.0 plus [`docs/product/DECISION_LOG.md`](docs/product/DECISION_LOG.md) 1.3.0. Checkout State Machines 0.14.4 are Approved. Database Design v2.1.0 is the current schema; identity profile tables are amended by [ADR-0013](docs/architecture/adr/ADR-0013-keycloak-oidc-jwt-rbac.md). [Implementation Plan](docs/engineering/IMPLEMENTATION_PLAN.md) 0.2.0 is Accepted. M1 uses Keycloak, OIDC, JWT, Spring Security, and RBAC.

---

## Architectural Highlights

- **Domain-Driven Design & Hexagonal Architecture** — 7 bounded-context microservices with strict inward dependency rules (`interfaces → application → domain ← infrastructure`), right-sized to domain complexity.
- **Database-per-Service** — 7 isolated logical PostgreSQL databases (`identity_db`, `event_db`, `venue_db`, `reservation_db`, `order_db`, `payment_db`, `ticket_db`) managed via Flyway; PostgreSQL is the sole authority for seat ownership (never Redis).
- **Distributed Reliability** — Checkout Saga, Transactional Outbox / Idempotent Inbox over Apache Kafka, and `Idempotency-Key` enforcement on unsafe retriable HTTP endpoints.
- **Contract-First Integration** — Versioned OpenAPI and AsyncAPI specifications under [`contracts/`](contracts/) act as the source of truth across backend and frontend.
- **Production-Style DevOps** — Docker Compose orchestration for MVP, Nginx reverse proxy, GitHub Actions CI/CD with GHCR digest promotion, Terraform + Ansible automation, full LGTM observability (Prometheus, Grafana, Loki, OpenTelemetry + Tempo), Trivy security scanning, and k6 contention load testing.

---

## System Landscape

```mermaid
flowchart TB
    web["Web Frontend<br/>React + TypeScript"] --> nginx["Nginx"] --> gw["API Gateway"]

    gw --> idn["Identity"] & evt["Event"] & ven["Venue"] & res["Reservation"] & ord["Order"] & pay["Payment"] & tkt["Ticket"]

    evt -->|read layout| ven
    evt -->|provision snapshot| res
    ord -->|REST commands| res
    ord -->|REST commands| pay
    tkt -->|check staff| evt
    tkt -->|check gate| ven

    kafka{{"Apache Kafka"}}
    evt <-.-> kafka
    res <-.-> kafka
    ord <-.-> kafka
    pay <-.-> kafka
    tkt <-.-> kafka
```

Each service owns its own PostgreSQL database. Solid arrows are REST calls and dotted arrows are Kafka events. See the [Domain Model](docs/domain/DOMAIN_MODEL.md) for the context map and the [checkout sequence diagrams](docs/domain/DOMAIN_EVENTS_AND_COMMANDS.md#9-trình-tự-saga).

| Component | Responsibility | Database | Local Port | Status |
|---|---|---|---|---|
| **API Gateway** | Routing, JWT verification, Redis rate limiting, correlation IDs (zero business logic) | — | `8080` | M1 |
| **Keycloak** | Identity Provider: login, sessions, realm roles, JWT issuance | `keycloak_db` | `8180` | M1 |
| **Identity Service** | User profile keyed by Keycloak `sub`; admin role assignment via Keycloak Admin API | `identity_db` | `8081` | M1 |
| **Event Service** | Events, shows, ticket tiers, organizers | `event_db` | `8082` | Planned |
| **Venue Service** | Venues, versioned seat layouts, sections, seats, gates | `venue_db` | `8083` | Planned |
| **Reservation Service** | Seat inventory, temporary holds, hold expiry, reservations | `reservation_db` | `8084` | Planned |
| **Order Service** | Orders & checkout saga coordination | `order_db` | `8085` | Planned |
| **Payment Service** | Payment intents & attempts (simulated payment provider) | `payment_db` | `8086` | Planned |
| **Ticket Service** | E-tickets, signed QR credentials, gate check-in | `ticket_db` | `8087` | Planned |
| **Web Frontend** | Customer, Organizer, and Check-in route areas (React + TypeScript + Vite) | — | `5173` | Planned |

---

## Technology Stack

| Layer | Technologies |
|---|---|
| **Backend** | Java 21 LTS, Spring Boot 3.4, Spring Cloud Gateway, Apache Maven, Spring Data JPA, Flyway, Resilience4j |
| **Data & Messaging** | PostgreSQL (Database-per-Service), Apache Kafka (KRaft), Redis (cache & rate limiting) |
| **Frontend** | React, TypeScript, Vite, TanStack Query, Zustand |
| **Infrastructure & IaC** | Linux (Ubuntu Server), Docker, Docker Compose, Nginx, Terraform, Ansible |
| **CI/CD & Security** | GitHub Actions, GitHub Container Registry (GHCR), Trivy, Dependabot |
| **Observability & Testing** | OpenTelemetry, Prometheus, Grafana, Loki, Tempo, JUnit 5, Testcontainers, ArchUnit, k6 |

*(Kubernetes, Helm, Argo CD, and Service Mesh are intentionally deferred to post-MVP enhancements.)*

---

## Repository Structure

```text
seatflow/
├── docs/                  # Product, architecture, domain, database, API, engineering & DevOps docs
│   ├── product/
│   ├── architecture/      # System architecture, Repository Blueprint, ADRs
│   ├── domain/
│   ├── database/
│   ├── api/
│   ├── engineering/
│   └── devops/            # Architecture, CI/CD, deployment, network, security, DR, runbooks
├── frontend/              # React + TypeScript + Vite web application
├── backend/               # Spring Cloud Gateway + 7 DDD/Hexagonal microservices
│   ├── api-gateway/
│   ├── platform/
│   ├── identity-service/
│   ├── event-service/
│   ├── venue-service/
│   ├── reservation-service/
│   ├── order-service/
│   ├── payment-service/
│   └── ticket-service/
├── contracts/             # OpenAPI & AsyncAPI specifications + event JSON schemas
│   ├── openapi/
│   └── asyncapi/
├── infrastructure/        # Docker Compose, Dockerfiles, Nginx, Terraform, Ansible, Monitoring, DB/Kafka/Redis
├── scripts/               # Automation: dev-up, deploy, rollback, backup, restore, health-check
├── tests/                 # Cross-service E2E, k6 performance, and resilience suites
└── .github/               # GitHub Actions CI/CD workflows, Dependabot, PR templates, CODEOWNERS
```

---

## Documentation

Start with the [Documentation Index](docs/README.md):

- **[Project Repository Blueprint](docs/architecture/PROJECT_REPOSITORY_BLUEPRINT.md)** — Master guide to repository structure, service internals, contracts, CI/CD, observability, and roadmap.
- **[PRS v1.2.0](docs/product/PRS.md)** and **[Decision Log](docs/product/DECISION_LOG.md)** — closed MVP rules.
- **[User Stories](docs/product/user-stories/README.md)** — reviewed stories and acceptance criteria.
- **[Use Cases](docs/product/use-cases/README.md)** — reviewed use case specification.
- **[Checkout State Machines 0.14.4](docs/domain/CHECKOUT_STATE_MACHINES.md)** — approved checkout baseline.
- **[Database Design v2.1.0](docs/database/v2.1.0/README.md)** — current schema; [v2.0.0](docs/database/README.md) is historical.
- **[Implementation Plan](docs/engineering/IMPLEMENTATION_PLAN.md)** — milestones; M1 is Keycloak + OIDC + JWT + RBAC.
- **[ADR-0013](docs/architecture/adr/ADR-0013-keycloak-oidc-jwt-rbac.md)** — Keycloak as Identity Provider.
- **[Architecture Decision Records (ADRs)](docs/architecture/adr/README.md)** — Recorded architectural decisions and rationale.
