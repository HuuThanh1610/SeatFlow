# SeatFlow

**Event Ticketing & High-Concurrency Seat Reservation Platform**

SeatFlow is an enterprise-style microservices portfolio project designed around a core distributed-systems challenge: **selling specific venue seats under high contention without double-booking**, while keeping multi-step checkout (`hold → reserve → pay → issue QR ticket → gate check-in`) consistent across independent bounded contexts.

> **Project Status:** Phase 1 – Repository & Architecture Foundation (`v0.2`). Application services and infrastructure configurations are currently **Planned** and tracked in the [Implementation Roadmap](docs/architecture/PROJECT_REPOSITORY_BLUEPRINT.md#12-implementation-roadmap).

---

## Architectural Highlights

- **Domain-Driven Design & Hexagonal Architecture** — 7 bounded-context microservices with strict inward dependency rules (`interfaces → application → domain ← infrastructure`), right-sized to domain complexity.
- **Database-per-Service** — 7 isolated logical PostgreSQL databases (`identity_db`, `event_db`, `venue_db`, `reservation_db`, `order_db`, `payment_db`, `ticket_db`) managed via Flyway; PostgreSQL is the sole authority for seat ownership (never Redis).
- **Distributed Reliability** — Checkout Saga, Transactional Outbox / Idempotent Inbox over Apache Kafka, and `Idempotency-Key` enforcement on unsafe retriable HTTP endpoints.
- **Contract-First Integration** — Versioned OpenAPI and AsyncAPI specifications under [`contracts/`](contracts/) act as the source of truth across backend and frontend.
- **Production-Style DevOps** — Docker Compose orchestration for MVP, Nginx reverse proxy, GitHub Actions CI/CD with GHCR digest promotion, Terraform + Ansible automation, full LGTM observability (Prometheus, Grafana, Loki, OpenTelemetry + Tempo), Trivy security scanning, and k6 contention load testing.

---

## System Landscape

| Component | Responsibility | Database | Local Port | Status |
|---|---|---|---|---|
| **API Gateway** | Routing, JWT verification, Redis rate limiting, correlation IDs (zero business logic) | — | `8080` | Planned |
| **Identity Service** | Users, roles, authentication & token issuance | `identity_db` | `8081` | Planned |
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
- **[Architecture Decision Records (ADRs)](docs/architecture/adr/README.md)** — Recorded architectural decisions and rationale.
