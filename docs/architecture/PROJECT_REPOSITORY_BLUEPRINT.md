# SeatFlow – Project Repository Blueprint

| Attribute | Value |
|---|---|
| Document | Project Repository Blueprint |
| Version | 0.6 |
| Status | Product baseline PRS v1.2.0 – Database Design v2.1.0 is current; v2.0.0 is historical |
| Last updated | 2026-12-30 |
| Audience | Backend, frontend, and DevOps contributors; reviewers of the SeatFlow portfolio |
| Scope | Repository organization, service boundaries, contracts, infrastructure, CI/CD, testing, operations, and delivery roadmap |

> [`PRS.md`](../product/PRS.md) v1.2.0 and [`DECISION_LOG.md`](../product/DECISION_LOG.md) 1.2.0 are the current product baseline. Checkout State Machines 0.14.4 are Approved. Database Design v2.1.0 is the current schema. v2.0.0 remains historical and must not be copied into Flyway.
> Domain Model 0.2.0, Contract 0.5.0, and the Implementation Plan are in the repository. Checkout uses REST commands and Kafka events ([ADR-0011](./adr/ADR-0011-rest-commands-and-kafka-events.md)).

---

## Table of Contents

0. [How to Read This Document](#0-how-to-read-this-document)
1. [Project Overview](#1-project-overview)
2. [Repository Architecture](#2-repository-architecture)
3. [Backend Architecture](#3-backend-architecture)
4. [Frontend Architecture](#4-frontend-architecture)
5. [Database Architecture](#5-database-architecture)
6. [API & Messaging Contracts](#6-api--messaging-contracts)
7. [Infrastructure Architecture](#7-infrastructure-architecture)
8. [CI/CD Architecture](#8-cicd-architecture)
9. [Testing Architecture](#9-testing-architecture)
10. [Observability & Operations](#10-observability--operations)
11. [Development Workflow](#11-development-workflow)
12. [Implementation Roadmap](#12-implementation-roadmap)
13. [Architecture Decisions & Open Questions](#13-architecture-decisions--open-questions)

---

## 0. How to Read This Document

### 0.1 Status Legend

Every component, tool, and practice in this document has one of the following statuses. **No status implies that something is already built.**

| Status | Meaning |
|---|---|
| **Implemented** | Exists in the repository and has been verified (currently: Phase 1 repository foundation & ADR-0001). |
| **Planned** | Agreed architecture decision; will be built as part of the MVP. |
| **Proposed** | Recommended by this blueprint; requires approval before it becomes Planned. |
| **Future** | Intentionally out of MVP scope; possible later enhancement. |

### 0.2 Normative Language

- **MUST / MUST NOT** – mandatory rule; a violation is a defect or an architecture breach.
- **SHOULD / SHOULD NOT** – strong recommendation; any deviation must be justified in the PR or an ADR.
- **MAY** – optional.

### 0.3 Referenced Documents

The table below lists the documents this blueprint aligns with inside `docs/` (see [Section 2.3](#23-detailed-repository-tree)).

| Document | Target location | Status |
|---|---|---|
| Project README | [`README.md`](../../README.md) | Implemented |
| Documentation Index | [`docs/README.md`](../README.md) | Implemented |
| ADR Index | [`docs/architecture/adr/README.md`](./adr/README.md) | Implemented (ADRs 0001–0008) |
| Project Context | [`docs/product/PROJECT_CONTEXT.md`](../product/PROJECT_CONTEXT.md) | Uploaded (v1.0.0, Đề xuất) |
| Product Requirements Specification | [`docs/product/PRS.md`](../product/PRS.md) | Baseline v1.2.0 |
| Decision Log | [`docs/product/DECISION_LOG.md`](../product/DECISION_LOG.md) | CLOSED — DECIDED for OD-01 … OD-09 |
| Document structure | [`docs/DOCUMENT_STRUCTURE.md`](../DOCUMENT_STRUCTURE.md) | Uploaded |
| User Stories | [`docs/product/user-stories/README.md`](../product/user-stories/README.md) | Reviewed 0.1.0 |
| Use Cases | [`docs/product/use-cases/README.md`](../product/use-cases/README.md) | Reviewed 0.2.1 |
| System Architecture | [`docs/architecture/SYSTEM_ARCHITECTURE.md`](./SYSTEM_ARCHITECTURE.md) | Not found (pending upload) |
| Domain Model | [`docs/domain/DOMAIN_MODEL.md`](../domain/DOMAIN_MODEL.md) | Baseline 0.2.0 |
| Aggregate Catalog | [`docs/domain/AGGREGATE_CATALOG.md`](../domain/AGGREGATE_CATALOG.md) | Baseline 0.2.0 |
| Domain Relationships | [`docs/domain/DOMAIN_RELATIONSHIPS.md`](../domain/DOMAIN_RELATIONSHIPS.md) | Baseline 0.2.0 |
| Domain Events & Commands | [`docs/domain/DOMAIN_EVENTS_AND_COMMANDS.md`](../domain/DOMAIN_EVENTS_AND_COMMANDS.md) | Baseline 0.5.0; OpenAPI/JSON Schema not written |
| State Machine Backlog | [`docs/domain/STATE_MACHINE_BACKLOG.md`](../domain/STATE_MACHINE_BACKLOG.md) | Closed 0.2.0 |
| Checkout State Machines | [`docs/domain/CHECKOUT_STATE_MACHINES.md`](../domain/CHECKOUT_STATE_MACHINES.md) | Approved 0.14.4 |
| Database Design | [`docs/database/v2.1.0/DATABASE_DESIGN.md`](../database/v2.1.0/DATABASE_DESIGN.md) | Baseline v2.1.0; v2.0.0 historical |
| Data Dictionary | [`docs/database/v2.1.0/DATA_DICTIONARY.md`](../database/v2.1.0/DATA_DICTIONARY.md) | Baseline v2.1.0 |
| Database Flows | [`docs/database/v2.1.0/DATABASE_FLOWS.md`](../database/v2.1.0/DATABASE_FLOWS.md) | Baseline v2.1.0 |
| ERD | [`docs/database/v2.1.0/ERD.md`](../database/v2.1.0/ERD.md) | Baseline v2.1.0 |
| Domain-to-Database Traceability | [`docs/database/v2.1.0/DOMAIN_TO_DATABASE_TRACEABILITY.md`](../database/v2.1.0/DOMAIN_TO_DATABASE_TRACEABILITY.md) | Baseline v2.1.0 |
| Database Open Decisions | [`docs/database/OPEN_DECISIONS.md`](../database/OPEN_DECISIONS.md) | Historical v2.0.0; OD-01 … OD-09 closed in Decision Log |
| Database DDL | [`docs/database/v2.1.0/ddl/`](../database/v2.1.0/ddl/) | 7 scripts, 55 tables after ADR-0013 |
| DevOps Architecture & Runbooks | [`docs/devops/`](../devops/) | Planned |

If these documents already exist elsewhere, they SHOULD be placed at the locations above, or this table SHOULD be updated to point to their actual locations.

**Precedence rule:** If this blueprint conflicts with the domain, database, or product documents, **those documents win** on business scope, domain model, data ownership, and service boundaries. This blueprint wins on repository layout, tooling, and delivery process.

---

## 1. Project Overview

### 1.1 Introduction

**SeatFlow** is an event ticketing and high-concurrency reservation platform. Customers browse events, select specific seats on a venue layout, temporarily **hold** seats, complete a **simulated payment**, receive a **QR e-ticket**, and are **checked in** at the venue gate.

The hard engineering problem is **seat contention**. When many users try to reserve the same seats at the same time, the system must guarantee that:

- a seat is never sold twice;
- abandoned holds are released;
- the multi-step checkout (reserve → pay → issue ticket) stays consistent across independently owned services, even when some steps fail.

SeatFlow is a **portfolio project** for Java Backend, Full-stack, and DevOps roles (Intern / Fresher / Junior). Its goal is to demonstrate production-style engineering practices rather than feature breadth.

### 1.2 Technical Objectives

| # | Objective | How it is demonstrated |
|---|---|---|
| T1 | Correctness under concurrency | No double-booking of seats; database-backed seat ownership; load tests with k6 |
| T2 | Distributed consistency | Saga for checkout, Transactional Outbox/Inbox, idempotent consumers and APIs |
| T3 | Clear domain boundaries | Strategic DDD (7 bounded contexts), Hexagonal Architecture inside each service |
| T4 | Independent deployability | Monorepo with per-service build, test, image, and deploy |
| T5 | Operability | Metrics, logs, traces, dashboards, alerts, runbooks, backup/restore |
| T6 | Automation | CI/CD with GitHub Actions, IaC with Terraform, configuration with Ansible |
| T7 | Security hygiene | Authentication via Keycloak OIDC/JWT ([ADR-0013](./adr/ADR-0013-keycloak-oidc-jwt-rbac.md)), RBAC, rate limiting, dependency and image scanning, secrets management |

### 1.3 Architectural Principles

| # | Principle | Implication |
|---|---|---|
| P1 | **Monorepo, independent services** | One repository; each service has its own build, tests, image, and release cadence. |
| P2 | **Database-per-Service** | Each service exclusively owns one logical PostgreSQL database. No shared schema. |
| P3 | **DDD proportional to complexity** | Rich domain models where invariants are complex (e.g., seat inventory, checkout); thin layers for simple CRUD. |
| P4 | **Hexagonal Architecture** | Domain and application code do not depend on frameworks or infrastructure; adapters depend inward. |
| P5 | **No shared domain model** | Services never share entities, aggregates, or JPA classes. They integrate only through contracts (OpenAPI, event schemas). |
| P6 | **No business logic in shared libraries or the gateway** | Shared code is limited to technical concerns. The API Gateway handles routing and cross-cutting concerns only. |
| P7 | **PostgreSQL is the source of truth for seat ownership** | Redis is used only for caching and rate limiting. It never decides who owns a seat. |
| P8 | **Right integration style per interaction** | REST for synchronous queries and commands that need an immediate answer; Kafka for state-change propagation and saga steps. Kafka is not used for everything. |
| P9 | **Reliability by design** | Outbox/Inbox, idempotency keys, retries with backoff, timeouts, dead-letter handling. |
| P10 | **Contract-first integration** | API and event contracts live in `contracts/` and are reviewed before implementation. |
| P11 | **Simplicity over hype** | Docker Compose for MVP. Kubernetes, service mesh, and GitOps are Future. |
| P12 | **Evidence over claims** | A feature is "Implemented" only when the code, tests, and CI prove it. |

### 1.4 Technology Stack

#### Backend

| Area | Technology | Status |
|---|---|---|
| Language / Runtime | Java 21 LTS ([ADR-0002](./adr/ADR-0002-backend-build-and-runtime-stack.md)) | Planned |
| Framework | Spring Boot 3.4.x + Spring Cloud 2024.0.x ([ADR-0002](./adr/ADR-0002-backend-build-and-runtime-stack.md)) | Planned |
| API Gateway | Spring Cloud Gateway | Planned |
| Persistence | Spring Data JPA / Hibernate on PostgreSQL | Planned |
| Database migration | Flyway | Planned |
| Messaging | Apache Kafka | Planned |
| Cache / Rate limiting | Redis | Planned |
| Build tool | Apache Maven (`mvnw` wrapper per service, [ADR-0002](./adr/ADR-0002-backend-build-and-runtime-stack.md)) | Planned |
| Resilience (timeouts, retries, circuit breaker) | Resilience4j | Proposed |

#### Frontend

| Area | Technology | Status |
|---|---|---|
| UI library | React | Planned |
| Language | TypeScript | Planned |
| Build tool | Vite | Planned |
| Server state | TanStack Query | Planned |
| Client state | Zustand | Planned |
| Routing, testing, UI kit | Not yet decided (see [OQ-12](#133-open-questions)) | Open |

#### DevOps & Infrastructure

| Area | Technology | Status |
|---|---|---|
| OS | Ubuntu Server / Linux | Planned |
| Containerization | Docker | Planned |
| Orchestration (MVP) | Docker Compose | Planned |
| CI/CD | GitHub Actions | Planned |
| Container registry | GitHub Container Registry (GHCR) | Planned |
| Reverse proxy / TLS termination | Nginx | Planned |
| Infrastructure as Code | Terraform | Planned |
| Configuration management | Ansible | Planned |
| Metrics | Prometheus | Planned |
| Dashboards | Grafana | Planned |
| Logs | Loki | Planned |
| Tracing | OpenTelemetry + Tempo | Planned |
| Load testing | k6 | Planned |
| Security scanning | Trivy, Dependabot | Planned |

### 1.5 MVP vs Future Enhancements

| Area | MVP (Planned) | Future |
|---|---|---|
| Services | 7 data-owning services + API Gateway | Additional services only if a clear business need arises (e.g., notifications) |
| Orchestration | Docker Compose on Linux VMs | Kubernetes, Helm |
| Delivery | GitHub Actions push-based deploy via Ansible | GitOps with Argo CD |
| Networking | Nginx reverse proxy, Docker networks | Service mesh (e.g., Istio / Linkerd), mTLS between services |
| Payment | Simulated payment provider | Real payment gateway integration |
| Frontend | One React application with customer, organizer, and check-in areas | Separate deployable apps, PWA/offline check-in |
| Data | One PostgreSQL server hosting 7 logical databases (see [OQ-07](#133-open-questions)) | Separate database instances, read replicas, managed database |
| Messaging | Single-broker or small Kafka cluster | Multi-broker HA cluster, schema registry |
| Observability | Prometheus, Grafana, Loki, Tempo | SLO-based alerting, long-term metrics storage |
| Security | JWT auth, rate limiting, Trivy, Dependabot | WAF, secret vault (e.g., HashiCorp Vault), SAST/DAST |

---

## 2. Repository Architecture

### 2.1 Monorepo Rationale

| Option | Pros | Cons | Decision |
|---|---|---|---|
| **Monorepo** | One place to review architecture, contracts, and infrastructure; atomic cross-cutting changes; simpler for portfolio reviewers | Needs path-filtered CI to keep builds independent | **Planned** |
| Polyrepo (one repo per service) | Strong isolation | High overhead for a small team; contracts drift; harder to review as a portfolio | Rejected for MVP |

The monorepo **does not** mean a monolith. Each service MUST be buildable, testable, packaged, and deployable on its own (see [Section 8.3](#83-independent-service-builds)).

### 2.2 Top-Level Structure

```mermaid
flowchart TB
    root["seatflow/ (monorepo)"]
    root --> docs["docs/<br/>product, architecture, domain,<br/>database, api, engineering, devops"]
    root --> contracts["contracts/<br/>openapi, asyncapi<br/>(+ event schemas)"]
    root --> backend["backend/<br/>api-gateway + 7 flat<br/>microservices"]
    root --> frontend["frontend/<br/>React + TypeScript + Vite"]
    root --> infra["infrastructure/<br/>docker, nginx, terraform, ansible,<br/>monitoring, databases, kafka, redis"]
    root --> tests["tests/<br/>e2e, performance/k6,<br/>resilience"]
    root --> scripts["scripts/<br/>dev-up, deploy, rollback,<br/>backup, restore, health-check"]
    root --> gh[".github/<br/>workflows, dependabot,<br/>templates, CODEOWNERS"]

    contracts -. "implemented by" .-> backend
    contracts -. "consumed by" .-> frontend
    infra -. "runs" .-> backend
    infra -. "runs" .-> frontend
    gh -. "builds & deploys" .-> backend
    gh -. "builds & deploys" .-> frontend
    gh -. "applies" .-> infra
    tests -. "verify" .-> backend
```

| Directory | Responsibility | Owner (role) | Status |
|---|---|---|---|
| `docs/` | All human-readable documentation: product, architecture, domain, database, API, engineering, and DevOps | Architect / all | Implemented (foundation) |
| `contracts/` | Machine-readable OpenAPI and AsyncAPI contracts; single source of truth for integration | Service owners | Planned |
| `backend/` | Flat modules for `api-gateway` and the 7 microservices (`*-service`) | Backend | Planned |
| `frontend/` | Web client (customer, organizer, check-in areas) | Frontend | Planned |
| `infrastructure/` | Runtime & IaC configs: Docker (`compose/`, `dockerfiles/`), Nginx, Terraform, Ansible, monitoring, DB, Kafka, Redis | DevOps | Planned |
| `scripts/` | Operational CLI entrypoints (`dev-up.sh`, `deploy.sh`, `rollback.sh`, `backup.sh`, `restore.sh`, `health-check.sh`) | DevOps | Planned |
| `tests/` | Cross-service test suites: `e2e/`, `performance/k6/`, and `resilience/` | QA / all | Planned |
| `.github/` | CI/CD workflows, Dependabot config, PR templates, `CODEOWNERS` | DevOps | Implemented (templates) / Planned (workflows) |

### 2.3 Detailed Repository Tree

The tree below is the **agreed** repository layout ([ADR-0001](./adr/ADR-0001-monorepo-and-repository-layout.md)). Directories SHOULD be created only when they receive real content rather than empty placeholders.

```text
seatflow/
├── README.md                          # Project entry point: overview, architecture, links (Implemented)
├── .gitignore                         # Monorepo ignore rules (Implemented)
├── .editorconfig                      # Shared formatting rules across languages (Implemented)
├── .env.example                       # Documented local environment variables, no secrets (Implemented)
│
├── docs/
│   ├── README.md                      # Documentation index (Implemented)
│   ├── product/
│   │   ├── PROJECT_CONTEXT.md
│   │   ├── PRS.md
│   │   ├── user-stories/
│   │   └── use-cases/
│   ├── architecture/
│   │   ├── SYSTEM_ARCHITECTURE.md
│   │   ├── PROJECT_REPOSITORY_BLUEPRINT.md   # This document (Implemented)
│   │   ├── adr/                       # Architecture Decision Records (Implemented: ADR-0001)
│   │   └── diagrams/
│   ├── domain/
│   │   ├── DOMAIN_MODEL.md
│   │   ├── AGGREGATE_CATALOG.md
│   │   ├── DOMAIN_RELATIONSHIPS.md
│   │   ├── DOMAIN_EVENTS_AND_COMMANDS.md
│   │   ├── STATE_MACHINE_BACKLOG.md
│   │   └── CHECKOUT_STATE_MACHINES.md
│   ├── database/                      # Database Design v2.1.0 current; v2.0.0 historical
│   │   ├── README.md
│   │   ├── DATABASE_DESIGN.md
│   │   ├── DATA_DICTIONARY.md
│   │   ├── DATABASE_FLOWS.md
│   │   ├── REQUIREMENT_DATA_TRACEABILITY.md
│   │   ├── OPEN_DECISIONS.md
│   │   ├── ERD.md
│   │   └── ddl/                       # One reference script per service database; Flyway is the runtime source
│   ├── api/                           # REST conventions, Problem Details catalog, gateway routing docs
│   ├── engineering/
│   │   ├── LOCAL_SETUP.md
│   │   ├── CODING_STANDARDS.md
│   │   ├── TESTING_STRATEGY.md
│   │   └── CONTRIBUTING.md
│   └── devops/
│       ├── DEVOPS_ARCHITECTURE.md
│       ├── CI_CD_DESIGN.md
│       ├── DEPLOYMENT_STRATEGY.md
│       ├── NETWORK_DESIGN.md
│       ├── SECURITY_POLICY.md
│       ├── BACKUP_RESTORE.md
│       ├── MONITORING.md
│       ├── DISASTER_RECOVERY.md
│       └── RUNBOOKS/                  # One runbook per alert / incident scenario
│
├── frontend/
│   ├── README.md
│   ├── package.json
│   ├── vite.config.ts
│   ├── tsconfig.json
│   ├── .env.example
│   ├── public/
│   └── src/                           # See Section 4.2
│
├── backend/
│   ├── README.md
│   ├── pom.xml                        # Optional local Maven aggregator / BOM (see 3.6 & OQ-11)
│   ├── api-gateway/
│   │   ├── pom.xml
│   │   └── src/
│   ├── identity-service/
│   ├── event-service/
│   ├── venue-service/
│   ├── reservation-service/
│   ├── order-service/
│   ├── payment-service/
│   └── ticket-service/
│       ├── README.md                  # Service purpose, API, events, config, local run
│       ├── pom.xml
│       └── src/
│           ├── main/java/com/seatflow/ticket/...   # See Section 3.5
│           ├── main/resources/
│           │   ├── application.yml
│           │   ├── application-local.yml
│           │   └── db/migration/      # Flyway migrations owned exclusively by this service
│           └── test/java/com/seatflow/ticket/...
│
├── contracts/
│   ├── openapi/
│   │   ├── identity-service/v1/openapi.yaml
│   │   ├── event-service/v1/openapi.yaml
│   │   ├── venue-service/v1/openapi.yaml
│   │   ├── reservation-service/v1/openapi.yaml
│   │   ├── order-service/v1/openapi.yaml
│   │   ├── payment-service/v1/openapi.yaml
│   │   └── ticket-service/v1/openapi.yaml
│   └── asyncapi/
│       ├── <service>/asyncapi.yaml    # Channels (topics) and messages published by each service
│       └── schemas/
│           ├── common/
│           │   └── event-envelope.v1.json
│           └── events/
│               └── <owning-service>/<event-name>.v<major>.json
│
├── infrastructure/
│   ├── docker/
│   │   ├── compose/
│   │   │   ├── docker-compose.yml         # Base topology: networks, core services & dependencies
│   │   │   ├── docker-compose.dev.yml     # Local dev overrides: exposed ports, dev volumes, local profile
│   │   │   └── docker-compose.prod.yml    # Staging/prod overrides: GHCR digests, limits, restart policies
│   │   └── dockerfiles/                   # Multi-stage Dockerfiles (Java services, gateway, frontend)
│   ├── nginx/
│   │   ├── nginx.conf
│   │   └── conf.d/                        # Reverse proxy routes (/ → frontend, /api → api-gateway, TLS)
│   ├── terraform/
│   │   ├── modules/                       # network, compute, dns
│   │   └── environments/                  # staging/, production/
│   ├── ansible/
│   │   ├── inventory/                     # staging/, production/
│   │   ├── playbooks/                     # provision.yml, deploy.yml, rollback.yml, backup.yml
│   │   └── roles/                         # common, docker, nginx, app_deploy, monitoring, backup
│   ├── monitoring/
│   │   ├── prometheus/                    # prometheus.yml, alert/recording rules
│   │   ├── grafana/                       # provisioned datasources & JSON dashboards
│   │   ├── loki/                          # loki config & log shipping config
│   │   └── tempo/                         # tempo & OTel collector config
│   ├── databases/                         # PostgreSQL init scripts (7 logical DBs + users) & tuning
│   ├── kafka/                             # KRaft config & declarative topic bootstrap scripts
│   └── redis/                             # redis.conf & ACL/rate-limit config
│
├── scripts/
│   ├── dev-up.sh                          # Start/stop/seed local dev stack (--down, --clean, --seed)
│   ├── deploy.sh                          # Pull pinned image digests & apply Compose stack
│   ├── rollback.sh                        # Revert environment to previous release manifest
│   ├── backup.sh                          # Per-database pg_dump backup runner
│   ├── restore.sh                         # Per-database restore & verification runner
│   └── health-check.sh                    # Readiness & post-deploy smoke verification
│
├── tests/
│   ├── e2e/                               # Cross-service user journeys via API Gateway
│   ├── performance/
│   │   └── k6/                            # Seat contention, browse spike & checkout load scripts
│   └── resilience/                        # Fault-injection scenarios (broker outage, slow DB, crash)
│
└── .github/
    ├── workflows/
    │   ├── backend-ci.yml                 # Path-filtered matrix: lint, build, unit & ArchUnit tests
    │   ├── frontend-ci.yml                # Lint, type-check, unit/component tests, Vite build
    │   ├── integration-tests.yml          # Testcontainers DB/Kafka/Redis & contract verification
    │   ├── security-scan.yml              # Trivy FS/config scan, dependency review, scheduled audits
    │   ├── docker-build.yml               # Build from infrastructure/docker/dockerfiles, scan, push GHCR
    │   └── deploy-staging.yml             # Deploy digest to staging, run health-check.sh & smoke gate
    ├── dependabot.yml                     # Automated dependency updates (Implemented)
    ├── CODEOWNERS                         # Directory ownership (Implemented)
    └── pull_request_template.md           # Standard PR checklist (Implemented)
```

### 2.4 Placement Rules

| Question | Answer |
|---|---|
| Where does a new REST endpoint go? | Contract first in `contracts/openapi/<service>/`, guidelines in `docs/api/`, controller in `backend/<service>/.../interfaces/rest/`. |
| Where does a new Kafka event go? | Must first exist in `DOMAIN_EVENTS_AND_COMMANDS.md`, then its schema goes in `contracts/asyncapi/schemas/events/<owning-service>/`, then `contracts/asyncapi/<service>/asyncapi.yaml`, then code. |
| Where does a database change go? | A new Flyway migration in `backend/<service>/src/main/resources/db/migration/`. Update `docs/database/` if the design changes. |
| Where does a Dockerfile go? | Centralized in `infrastructure/docker/dockerfiles/` (built with the target service/frontend directory as build context so builds stay independent). |
| Where does runtime configuration for infra go? | `infrastructure/` (`databases/`, `kafka/`, `redis/`, `monitoring/`, `nginx/`). Service defaults live in `application.yml`; environment values come from environment variables. |
| Where does DevOps / runbook documentation go? | `docs/devops/` and `docs/devops/RUNBOOKS/`. |
| Where does a test that spans multiple services go? | `tests/` (`e2e/`, `performance/k6/`, `resilience/`). Single-service tests stay inside `backend/<service>/src/test/`. |
| Where does an architecture decision go? | `docs/architecture/adr/ADR-NNNN-<title>.md`. |

---

## 3. Backend Architecture

### 3.1 Service Catalog

| Service | Bounded context responsibility | Database | Complexity profile (Proposed) | Status |
|---|---|---|---|---|
| **Identity Service** | User profile; admin role assignment through Keycloak. Credentials and token issuance belong to Keycloak ([ADR-0013](./adr/ADR-0013-keycloak-oidc-jwt-rbac.md)) | `identity_db` | Supporting – mostly CRUD + security | Planned |
| **Event Service** | Events, shows, ticket tiers, organizers | `event_db` | Moderate – lifecycle rules (e.g., publishing) | Planned |
| **Venue Service** | Venues, layout versions, sections, seats, gates | `venue_db` | Moderate – versioned layouts | Planned |
| **Reservation Service** | Seat inventory, holds, reservations | `reservation_db` | **Core – highest concurrency and invariants** | Planned |
| **Order Service** | Orders, checkout saga | `order_db` | **Core – distributed process coordination** | Planned |
| **Payment Service** | Payment intents, payment attempts (simulated provider) | `payment_db` | Core – idempotency, state machine | Planned |
| **Ticket Service** | E-tickets, QR credentials, check-in | `ticket_db` | Core – credential integrity, check-in rules | Planned |
| **API Gateway** | Routing, authentication enforcement, rate limiting, CORS, request ID propagation | None | Technical – **no business logic** | Planned |

The "complexity profile" column is a **proposal** used only to decide how much DDD structure each service needs (see [Section 3.7](#37-right-sizing-ddd-per-service)). It does not change scope.

### 3.2 System Context

```mermaid
flowchart LR
    subgraph Clients
        web["Web App<br/>(Customer / Organizer / Check-in)"]
    end

    nginx["Nginx<br/>Reverse proxy + TLS"]
    gw["API Gateway<br/>Spring Cloud Gateway"]
    redis[("Redis<br/>cache + rate limit")]
    kafka{{"Apache Kafka"}}

    subgraph Services
        idn["Identity"]
        evt["Event"]
        ven["Venue"]
        res["Reservation"]
        ord["Order"]
        pay["Payment"]
        tkt["Ticket"]
    end

    subgraph PostgreSQL["PostgreSQL (database-per-service)"]
        idb[("identity_db")]
        edb[("event_db")]
        vdb[("venue_db")]
        rdb[("reservation_db")]
        odb[("order_db")]
        pdb[("payment_db")]
        tdb[("ticket_db")]
    end

    web --> nginx --> gw
    gw -. rate limit .-> redis
    gw --> idn & evt & ven & res & ord & pay & tkt

    idn --> idb
    evt --> edb
    ven --> vdb
    res --> rdb
    ord --> odb
    pay --> pdb
    tkt --> tdb

    res & ord & pay & tkt & evt & ven <-. "events via outbox/inbox" .-> kafka
    res -. cache only .-> redis
    evt -. cache only .-> redis
```

The diagram shows **allowed integration paths**, not a final event flow. The exact producer/consumer relationships MUST come from `DOMAIN_RELATIONSHIPS.md` and `DOMAIN_EVENTS_AND_COMMANDS.md` (pending verification).

### 3.3 Communication Model

| Style | Use when | Rules | Status |
|---|---|---|---|
| **External REST** (client → Nginx → Gateway → service) | All client requests | Versioned under `/api/v1/...`; JWT required except for public endpoints; idempotency key required on unsafe operations that can be retried by clients (e.g., hold, checkout, payment) | Planned |
| **Internal REST** (service → service) | A service sends a command, or needs a lookup/recovery query ([ADR-0011](./adr/ADR-0011-rest-commands-and-kafka-events.md)) | Direct call on the internal Docker network, **not** through the public gateway; each command has an idempotency key; `202 Accepted` means accepted, not completed; a timeout is retried with the same key and is not treated as business failure; circuit breaker; never chain more than 2 synchronous hops | Accepted for MVP commands |
| **Kafka events** | Notify other contexts that something happened; report command results; build local read models | Published only via Transactional Outbox; consumed with Inbox de-duplication; keyed by aggregate ID for ordering; at-least-once delivery assumed; `event_id`, `schema_version`, `correlation_id`, `causation_id` | Accepted for MVP results |
| **Kafka commands** | Not used for MVP checkout | Kafka request-reply does not replace REST commands ([ADR-0011](./adr/ADR-0011-rest-commands-and-kafka-events.md)) | Rejected for MVP |

**Rules of thumb**

- Queries MUST NOT be implemented over Kafka.
- A service MUST NOT depend on another service's availability to keep its own invariants. For example, Reservation alone decides seat ownership.
- Cross-service data needed frequently SHOULD be replicated as a local, read-only projection fed by events, not fetched on every request.

### 3.4 Service Boundaries & Ownership Rules

1. Each service exclusively owns its aggregates and its database. Other services reference them **by ID only** (e.g., `showId`, `seatId`). Foreign references are opaque values, not foreign keys.
2. **Seat ownership** is decided **only** by the Reservation Service inside `reservation_db`. A hold locks the requested `show_seats` rows with `SELECT ... FOR UPDATE` in deterministic order, evaluates expiry from `reservations.expires_at`, and commits all requested seats or none ([ADR-0006](./adr/ADR-0006-seat-locking-aligned-with-database-design.md)). Seat states are `AVAILABLE`, `HELD`, `BOOKED`, and `BLOCKED`. Redis MUST NOT be the authority.
3. The **checkout saga** is **orchestrated** by the Order Service. Seats stay `HELD` until capture succeeds ([ADR-0010](./adr/ADR-0010-checkout-hold-expire-cancel-and-ticket-issue.md)). Order sends REST commands; participants publish Kafka result events ([ADR-0011](./adr/ADR-0011-rest-commands-and-kafka-events.md)).
4. The **Payment Service** wraps the simulated provider behind an outbound port. Payment has authorize, capture, and void attempts. A timeout is reconciled before seats are released.
5. **Show publication:** Event reads the immutable layout from Venue and sends a provisioning snapshot to Reservation, which creates `show_seats` without calling Event or Venue ([ADR-0012](./adr/ADR-0012-event-driven-provisioning-snapshot.md)). Sale eligibility is checked against the local, versioned `show_sale_controls` projection. A hold itself does not call Event or Venue ([ADR-0007](./adr/ADR-0007-show-publication-and-sale-control-projection.md)).
6. The **API Gateway** MAY validate JWT signatures and expiry, enforce coarse route-level role checks, apply rate limits, and propagate correlation headers. It MUST NOT orchestrate calls, aggregate domain data, or contain domain rules. Fine-grained authorization (e.g., "this organizer owns this event") is enforced inside services.

**Service interactions follow Domain Relationships 0.2.0, Contract 0.5.0 and Database Design v2.1.0.** v2.0.0 remains historical.

| From | To | Interaction |
|---|---|---|
| Event | Venue, Identity | Validate venue/layout references; organizer membership is stored in `event_db` against an Identity `user_id` |
| Event | Venue | API read of the layout version before provisioning |
| Event | Reservation | REST provision command with a snapshot; later sale-control events for `show_sale_controls` ([ADR-0012](./adr/ADR-0012-event-driven-provisioning-snapshot.md)) |
| Reservation | Event | Kafka event with the provisioning result |
| Order | Reservation, Payment | REST commands for checkout actions; Kafka events return the results ([ADR-0011](./adr/ADR-0011-rest-commands-and-kafka-events.md)) |
| Order | Ticket | `order.confirmed` through the outbox; Ticket issues tickets idempotently and publishes the result |
| Ticket | Event, Venue, Identity | Check-in authorization for staff, show, and gate context |

### 3.5 Standard Service Package Structure (DDD + Hexagonal)

**Base package convention:** `com.seatflow.<context>`, where `<context>` is one of `identity`, `event`, `venue`, `reservation`, `order`, `payment`, `ticket`, or `gateway`.

The example below uses the Reservation Service. Folder names in angle brackets are placeholders. Real aggregate names MUST come from `AGGREGATE_CATALOG.md`.

```text
com.seatflow.reservation
├── ReservationServiceApplication.java
│
├── domain/                              # Pure business model – no Spring, no JPA, no Kafka
│   ├── model/
│   │   └── <aggregate>/                 # One package per aggregate
│   │       ├── <AggregateRoot>.java     # Enforces invariants; the only entry point for changes
│   │       ├── <Entity>.java
│   │       ├── <ValueObject>.java       # Immutable (Java records where suitable)
│   │       └── <AggregateRoot>Repository.java   # Repository interface (domain-facing port)
│   ├── event/                           # Domain events raised by aggregates
│   ├── service/                         # Domain services (logic spanning aggregates, no I/O)
│   ├── policy/                          # Optional: business rules / specifications
│   └── exception/                       # Domain-specific errors (invariant violations)
│
├── application/                         # Use cases – orchestrates domain, owns transactions
│   ├── port/
│   │   ├── in/                          # Use-case interfaces (driving ports)
│   │   └── out/                         # Non-repository outbound ports: publishers, clients, clock, ID generator
│   ├── command/                         # Command objects (inputs of state-changing use cases)
│   ├── query/                           # Query objects and read models
│   ├── service/                         # Use-case implementations (@Transactional boundary)
│   └── exception/                       # Application errors (not found, conflict, forbidden)
│
├── infrastructure/                      # Driven adapters – implement outbound ports
│   ├── persistence/
│   │   ├── entity/                      # JPA entities (NEVER exposed outside this package)
│   │   ├── repository/                  # Spring Data interfaces
│   │   ├── mapper/                      # Domain <-> JPA mapping
│   │   └── adapter/                     # Implementations of domain repositories / outbound ports
│   ├── messaging/
│   │   ├── outbox/                      # Outbox table writer + relay to Kafka
│   │   └── producer/                    # Kafka producer config, serialization
│   ├── client/                          # REST clients to other services (with timeouts, circuit breakers)
│   ├── cache/                           # Redis adapters (non-authoritative)
│   ├── security/                        # JWT parsing, method security config
│   └── config/                          # Spring configuration, bean wiring
│
└── interfaces/                          # Driving adapters – translate external input to use cases
    ├── rest/
    │   ├── controller/
    │   ├── dto/                         # Request/response DTOs (generated or hand-written per OpenAPI)
    │   ├── mapper/
    │   └── error/                       # @ControllerAdvice, RFC 7807 Problem Details
    ├── messaging/
    │   ├── consumer/                    # Kafka listeners → inbox check → use case
    │   └── dto/                         # Event payload DTOs per contract
    └── scheduler/                       # Scheduled triggers (e.g., expiring holds), if required
```

#### Package Responsibilities

| Layer | Responsibility | May depend on | MUST NOT depend on |
|---|---|---|---|
| `domain` | Aggregates, entities, value objects, domain events, invariants, repository interfaces | Java standard library; small, framework-free utilities | Spring, JPA, Kafka, Redis, HTTP, `application`, `infrastructure`, `interfaces` |
| `application` | Use cases, transaction boundaries, authorization checks at the use-case level, ports, mapping between commands and the domain | `domain`; Spring annotations for transactions/DI (accepted pragmatic exception) | `infrastructure`, `interfaces`, JPA entities, Kafka/HTTP types |
| `infrastructure` | Technical implementation of ports: persistence, messaging, external clients, cache, configuration | `application`, `domain`, frameworks | `interfaces` |
| `interfaces` | Protocol translation: REST controllers, Kafka consumers, schedulers; input validation; error mapping | `application` (ports and commands/queries) | `infrastructure`, direct use of `domain` repositories, JPA entities |

#### Dependency Direction

```mermaid
flowchart LR
    interfaces["interfaces<br/>(driving adapters)"] --> application
    infrastructure["infrastructure<br/>(driven adapters)"] --> application
    infrastructure --> domain
    application --> domain
    domain:::core

    classDef core fill:#fde68a,stroke:#b45309,color:#000
```

- Dependencies point **inward** toward `domain`.
- `infrastructure` implements interfaces declared in `domain` (repositories) and `application/port/out` (other outbound ports): this is dependency inversion.
- These rules SHOULD be enforced by architecture tests (ArchUnit – Proposed, see [Section 9](#9-testing-architecture)).

### 3.6 Naming Conventions

| Element | Convention | Example |
|---|---|---|
| Base package | `com.seatflow.<context>` | `com.seatflow.payment` |
| Module / artifact | `<context>-service` | `payment-service` |
| Docker image | `ghcr.io/<owner>/seatflow-<context>-service` | `ghcr.io/<owner>/seatflow-payment-service` |
| Use-case port | `<Verb><Noun>UseCase` | `<Verb><Noun>UseCase` |
| Use-case implementation | `<Verb><Noun>Service` or `<Noun>ApplicationService` | – |
| Command / Query | `<Verb><Noun>Command`, `<Get/Find><Noun>Query` | – |
| Outbound port | `<Capability>Port` | `PaymentProviderPort` |
| Adapter | `<Technology><Capability>Adapter` | `JpaReservationRepositoryAdapter` |
| JPA entity | `<Name>JpaEntity` | – |
| REST DTO | `<Name>Request`, `<Name>Response` | – |
| Kafka consumer | `<SourceContext><Event>Consumer` | – |
| Domain event class | Past tense, business language from the domain docs | – |
| Database table | `snake_case`, plural or singular as defined in `DATABASE_DESIGN.md` | – |

**Build aggregation:** An optional root `backend/pom.xml` MAY exist for local convenience. CI MUST build each service independently via its own `pom.xml` (see [Section 8.3](#83-independent-service-builds)). Services MUST NOT have compile-time dependencies on each other.

**Shared code policy:** Services sit flat under `backend/<service-name>/` with **zero compile-time dependencies on each other**. If a version-alignment BOM or technical-only starter (logging format, tracing defaults, RFC 7807 error wiring) is introduced, it MUST NOT contain domain classes, DTOs of other services, business rules, or JPA entities. Whether a technical BOM/starter is used vs fully standalone builds is [OQ-11](#133-open-questions).

### 3.7 Right-Sizing DDD per Service

| Profile | Services (Proposed) | Structure |
|---|---|---|
| **Rich domain** | Reservation, Order, Payment, Ticket | Full layout from [3.5](#35-standard-service-package-structure-ddd--hexagonal). Aggregates enforce invariants; domain events; outbox; dedicated domain unit tests. |
| **Moderate** | Event, Venue | Same top-level packages. Fewer domain services. Aggregates are kept for lifecycle and versioning rules. |
| **Thin / CRUD-leaning** | Identity | Same four top-level packages for consistency, but `domain` MAY be thin (entities + value objects). Application services MAY call repositories directly. No CQRS, no unnecessary ports. |

All services keep the same **top-level** packages so that contributors can find their way. Depth inside each package scales with complexity.

### 3.8 Reliability Patterns

| Pattern | Where | Description | Status |
|---|---|---|---|
| Transactional Outbox | Every event-publishing service | Domain change and outbox row are written in the same DB transaction; a relay publishes to Kafka and marks rows as sent. | Planned |
| Inbox / Idempotent consumer | Every event-consuming service | Processed `eventId`s are stored in an inbox table in the same transaction as the side effect; duplicates are skipped. | Planned |
| Idempotency keys (API) | Client-retriable unsafe endpoints | `Idempotency-Key` header; the stored response is replayed for duplicates; stored in the service's own DB. | Planned |
| Saga | Order Service (checkout) | Orchestrated multi-step process over Kafka with explicit compensations and timeouts ([ADR-0003](./adr/ADR-0003-orchestrated-checkout-saga.md)). | Planned |
| Seat row locks | Reservation Service | `SELECT ... FOR UPDATE` in deterministic seat-id order; all-or-nothing hold ([ADR-0006](./adr/ADR-0006-seat-locking-aligned-with-database-design.md)). | Planned |
| Hold expiry | Reservation Service | Lazy expiry check inside the hold transaction, plus a worker that releases a seat only if it still belongs to the expiring reservation. Initial hold is 10 minutes, with one extension of up to 5 minutes. A reservation in `RECONCILIATION_REQUIRED` is not released only because the hold time passed. | Planned |
| Payment reconciliation | Payment and Order | `UNKNOWN` capture outcome moves the saga to `RECONCILIATION_REQUIRED` ([ADR-0008](./adr/ADR-0008-checkout-saga-steps-from-database-flows.md)). | Planned |
| Timeouts / retries / circuit breaker | Internal REST clients | Resilience4j (Proposed); retries only on idempotent operations, with exponential backoff and jitter. | Proposed |
| Dead-letter topics | Kafka consumers | Poison messages go to `<topic>.dlt` after bounded retries; alert on DLT growth. | Proposed |
| Version column | `shows`, `checkout_sagas` | These tables already define `version`. Seat allocation does not use `@Version`. | Planned |

### 3.9 Service Port Allocation (Proposed, local development)

| Component | Port |
|---|---|
| API Gateway | 8080 |
| Identity Service | 8081 |
| Event Service | 8082 |
| Venue Service | 8083 |
| Reservation Service | 8084 |
| Order Service | 8085 |
| Payment Service | 8086 |
| Ticket Service | 8087 |
| Frontend (Vite dev server) | 5173 |

In staging and production, only Nginx (80/443) is publicly exposed. All other components stay on internal Docker networks.

---

## 4. Frontend Architecture

### 4.1 Application Strategy

| Option | Description | Decision |
|---|---|---|
| **Single app, three areas** | One Vite app with `customer`, `organizer`, and `check-in` route areas, lazy-loaded and role-guarded | **Proposed for MVP** |
| Three separate apps | Independent builds/deployments per audience | Future, only if needed (e.g., offline check-in device app) |

Rationale: one deployment, one CI pipeline, shared design system. Code splitting by area keeps bundle size reasonable.

### 4.2 Source Structure (Proposed)

```text
frontend/src/
├── main.tsx                     # Bootstraps providers and router
├── app/
│   ├── providers/               # QueryClientProvider, auth/session provider, error boundary
│   ├── router/                  # Route tree, lazy area loading, role guards
│   ├── layouts/                 # Customer / Organizer / Check-in shells
│   └── config/                  # Typed runtime config read from import.meta.env
│
├── areas/                       # Route entry points per audience (thin: compose features)
│   ├── customer/
│   ├── organizer/
│   └── checkin/
│
├── features/                    # Feature modules aligned with backend use cases
│   └── <feature>/
│       ├── api/                 # Endpoint functions + TanStack Query hooks + query keys
│       ├── components/          # Feature-specific UI
│       ├── hooks/
│       ├── store/               # Zustand slice, only if the feature has client state
│       ├── model/               # Types, mappers, validation
│       └── index.ts             # Public API of the feature (only import from here)
│
├── shared/
│   ├── api/
│   │   ├── http-client.ts       # fetch wrapper: base URL, auth header, correlation ID, error mapping
│   │   ├── problem-details.ts   # RFC 7807 error typing
│   │   └── generated/           # Types generated from contracts/openapi (tool: OQ-12)
│   ├── ui/                      # Reusable presentational components (design system)
│   ├── hooks/
│   ├── lib/                     # Utilities (date/time, money formatting)
│   └── types/
│
└── test/                        # Test setup, MSW-style mocks if adopted (OQ-12)
```

Illustrative feature modules (names are indicative and MUST map to user stories once available): authentication, event discovery, seat selection and hold, checkout and payment, my tickets (QR), event and show management, venue layout management, check-in scanning.

### 4.3 Component Organization Rules

- `areas/` compose features; they contain no data-fetching logic of their own.
- A feature MUST NOT import another feature's internal files. It MAY import another feature's `index.ts`, or the shared code SHOULD be moved to `shared/`.
- `shared/` MUST NOT import from `features/` or `areas/`.
- Presentational components (`shared/ui`) are stateless and API-agnostic.

### 4.4 API Client

- One HTTP client in `shared/api/http-client.ts` is the only place that knows the base URL, attaches the `Authorization` header, generates/forwards `X-Correlation-Id`, and converts Problem Details responses into typed errors.
- All calls go through the API Gateway (`/api/v1/...`). The frontend never calls services directly.
- Request/response types SHOULD be generated from `contracts/openapi/` so the frontend and backend cannot drift silently. The generator tool is [OQ-12](#133-open-questions).
- Unsafe, retriable operations (hold, checkout, payment) send an `Idempotency-Key` generated once per user intent.

### 4.5 State Management

| State type | Tool | Examples |
|---|---|---|
| Server state (cached remote data) | **TanStack Query** | Event listings, seat availability, orders, tickets |
| Client/UI state | **Zustand** | Auth session, currently selected seats before hold, UI preferences |
| URL state | Router search params | Filters, pagination, selected show |
| Form state | Local component state (form library: [OQ-12](#133-open-questions)) | Checkout form, event creation |

Rules:
- Server data MUST NOT be copied into Zustand. Use TanStack Query as the cache.
- Hold countdowns MUST be derived from the server-provided expiry timestamp, never from a client-only timer.
- Seat availability is **advisory** on the client. The server's response to a hold request is authoritative.
- Query keys are centralized per feature (`features/<feature>/api/keys.ts`).

### 4.6 Routing

- Route areas: `/` (customer), `/organizer/*`, `/checkin/*`.
- Areas are lazy-loaded; route guards check authentication and role claims from the JWT. This is UX only; the backend enforces authorization.
- Router library is [OQ-12](#133-open-questions).

### 4.7 Environment Configuration

| Variable | Purpose | Example |
|---|---|---|
| `VITE_API_BASE_URL` | Gateway base URL | `http://localhost:8080/api` |
| `VITE_APP_ENV` | Environment label shown in UI / telemetry | `local`, `staging`, `production` |

- Only `VITE_`-prefixed variables are exposed to the browser. **No secrets** in frontend environment variables.
- Build-time vs runtime injection: for "build once, deploy many" image promotion, a runtime config file served by Nginx (e.g., `/config.json`) is preferable to baking environment-specific values into the bundle. See [OQ-13](#133-open-questions).

### 4.8 Frontend Testing

| Level | Scope | Tool | Status |
|---|---|---|---|
| Type checking & linting | All code | `tsc --noEmit`, linter (TBD) | Planned (tools TBD) |
| Unit / component | Hooks, stores, components | TBD – see [OQ-12](#133-open-questions) | Proposed |
| API mocking | Component and integration tests | TBD | Proposed |
| E2E | Critical journeys through real backend | TBD (shared with `tests/e2e/`) | Proposed |

---

## 5. Database Architecture

### 5.1 Database-per-Service

| Logical database | Owner service | Accessed by others? | Status |
|---|---|---|---|
| `identity_db` | Identity Service | No | Planned |
| `event_db` | Event Service | No | Planned |
| `venue_db` | Venue Service | No | Planned |
| `reservation_db` | Reservation Service | No | Planned |
| `order_db` | Order Service | No | Planned |
| `payment_db` | Payment Service | No | Planned |
| `ticket_db` | Ticket Service | No | Planned |

**Physical topology (MVP, Proposed):** one PostgreSQL server hosting 7 logical databases. Each database has its **own DB user** with privileges only on that database. This gives logical isolation at low operating cost; physical separation is Future ([OQ-07](#133-open-questions)).

Table-level design is defined in [`DATABASE_DESIGN.md`](../database/DATABASE_DESIGN.md), [`DATA_DICTIONARY.md`](../database/DATA_DICTIONARY.md), [`ERD.md`](../database/ERD.md), and [`ddl/`](../database/ddl/). The baseline has 46 tables. This blueprint does not repeat column definitions.

Notable rules taken from that baseline:

- `show_seats` is per-show inventory. `venue_seats` is the physical seat in an immutable layout version.
- Price is snapshotted onto `show_seats`, `reservation_items`, and `order_items`.
- QR credentials store `token_hash` only.
- A successful check-in is unique per ticket.
- One payment intent exists per order.
- Keycloak stores credentials and refresh sessions. Identity `users.id` equals Keycloak `sub` ([ADR-0013](./adr/ADR-0013-keycloak-oidc-jwt-rbac.md)). OQ-22 is resolved.

### 5.2 Ownership Rules

1. A service MUST access **only** its own database, using its own credentials.
2. **No cross-database foreign keys.** References to other services' data are stored as opaque IDs, with no referential constraints.
3. **No direct reads** of another service's database, including "read-only reporting" queries. Use APIs or event-fed projections.
4. **No shared JPA entities** or shared persistence modules between services.
5. Data replicated from another context (projections) is **owned by the consuming service**, is read-only from a business perspective, and is rebuilt from events if lost.
6. Outbox, inbox, and idempotency tables live in the database of the service that uses them.

### 5.3 Flyway Migration Structure

```text
backend/<service>/src/main/resources/db/migration/
├── V001__baseline_schema.sql
├── V002__<short_description>.sql
├── V003__create_outbox_and_inbox.sql
└── ...
```

| Rule | Detail |
|---|---|
| Ownership | Each service runs its own migrations at startup (or as a pre-deploy step – [OQ-08](#133-open-questions)) against its own DB only. |
| Naming | `V<3-digit sequence>__<snake_case_description>.sql`. Sequence numbers are per service. |
| Immutability | An applied migration MUST NOT be edited. Fix forward with a new migration. |
| Backward compatibility | Use **expand → migrate → contract** so the previous application version keeps working during rollout and rollback. |
| Seed data | Reference data MAY be in migrations; demo data is loaded through public APIs (`scripts/dev-up.sh --seed`), not production migrations. |
| Testing | Migrations run in integration tests against real PostgreSQL (Testcontainers – Proposed). |
| Design traceability | Changes to schema MUST be reflected in `docs/database/` and [`REQUIREMENT_DATA_TRACEABILITY.md`](../database/REQUIREMENT_DATA_TRACEABILITY.md). |

`docs/database/ddl/` is the v2.0.0 **design artifact**, not a Flyway history. At runtime, Flyway migrations are the source of truth. If they diverge, the design documents must be updated. Known DDL gaps are listed in [Section 13.3](#133-open-questions) and MUST be resolved before those scripts are copied into migrations.

---

## 6. API & Messaging Contracts

### 6.1 Contract Repository Layout

```text
contracts/
├── openapi/<service>/v<major>/openapi.yaml      # One spec per service per major version
└── asyncapi/
    ├── <service>/asyncapi.yaml                  # Channels and messages a service publishes
    └── schemas/
        ├── common/event-envelope.v1.json        # Technical envelope
        └── events/<owning-service>/<event-name>.v<major>.json
```

- The **producer owns** the contract of what it publishes (API or event).
- Contract changes are reviewed in PRs like code; `CODEOWNERS` assigns the owning service's reviewers.

### 6.2 OpenAPI Conventions

| Topic | Convention |
|---|---|
| Version | OpenAPI 3.x |
| Base path | `/api/v1/<resource>` exposed via the gateway |
| Resource naming | Plural nouns, kebab-case (`/ticket-tiers`) |
| Errors | RFC 7807 Problem Details (`application/problem+json`) with a stable `type` URI and `traceId` |
| Pagination | Consistent query parameters and response metadata across services (style: [OQ-14](#133-open-questions)) |
| Idempotency | `Idempotency-Key` header documented on retriable unsafe operations |
| Concurrency | `ETag`/`If-Match` or explicit version field where lost updates matter (Proposed) |
| Security | `bearerAuth` (JWT) scheme; public endpoints explicitly marked |
| Correlation | `X-Correlation-Id` accepted and returned; W3C `traceparent` propagated |

### 6.3 Event Contracts (AsyncAPI + JSON Schema)

**This blueprint does not define the event catalog.** Checkout events, topics, and the envelope come from [`DOMAIN_EVENTS_AND_COMMANDS.md`](../domain/DOMAIN_EVENTS_AND_COMMANDS.md). Names and topics for the provisioning result and sale-control events are not final yet. This section defines only the technical conventions.

#### Event Envelope

| Field | Type | Description |
|---|---|---|
| `eventId` | UUID | Unique per event; used for inbox de-duplication |
| `eventType` | string | Fully qualified event name (see naming) |
| `schemaVersion` | string | Semantic version of the event schema, for example `"1.0.0"` |
| `occurredAt` | ISO-8601 timestamp (UTC) | When the domain fact happened |
| `producer` | string | Producing service name |
| `aggregateType` | string | Aggregate type that raised the event |
| `aggregateId` | string | Aggregate identifier |
| `aggregateVersion` | integer | Aggregate version; used to detect stale or out-of-order events |
| `correlationId` | string | Business flow correlation (e.g., one checkout) |
| `causationId` | string | ID of the command/event that caused this event |
| `payload` | object | Event-specific data, defined by its own schema |

The W3C `traceparent` is carried in Kafka **headers**, not in the payload.

#### Naming Conventions (Proposed)

| Element | Convention | Example (placeholder) |
|---|---|---|
| Event type | `<subject>.<past-tense-fact>` (lowercase, words joined with `-`) | `payment.captured` |
| Topic | `seatflow.<context>.events` – one topic per producing context | `seatflow.payment.events` |
| Dead-letter topic | `<topic>.dlt` | `seatflow.payment.events.dlt` |
| Consumer group | `<consumer-service>.<purpose>` | `<service>.<purpose>` |
| Message key | Defined per topic in the event contract | `paymentIntentId` |
| Schema file | `<event-name>.v<major>.json` | – |

Rationale: one topic per producing context keeps the number of topics small. Ordering is guaranteed only within a partition, so related events share a message key.

### 6.4 API Versioning

- REST: URI major version (`/api/v1`). Additive changes do not bump the version. Breaking changes introduce `/api/v2` alongside `v1` until all consumers migrate.
- Events: the major version is part of the topic and schema file name. Breaking changes publish to a new `v<major+1>` topic in parallel during a migration window.

### 6.5 Schema Evolution Rules

| Change | Compatible? | Action |
|---|---|---|
| Add optional field | Yes | Same version |
| Add enum value | Consumers MUST tolerate unknown values | Same version; document it |
| Remove / rename field | No | New major version |
| Change field type or meaning | No | New major version |
| Make optional field required | No | New major version |

Consumers MUST ignore unknown fields (tolerant reader). Producers MUST NOT remove fields within a major version.

Schema registry (e.g., Confluent/Apicurio) and Avro/Protobuf are **Future**. MVP uses JSON with JSON Schema in Git ([OQ-03](#133-open-questions)).

### 6.6 Contract Testing

| Check | Where | Tooling | Status |
|---|---|---|---|
| Spec linting (OpenAPI/AsyncAPI) | `contracts/` CI | Spectral or equivalent (TBD) | Proposed |
| Breaking change detection | PRs touching `contracts/` | OpenAPI diff tool (TBD) | Proposed |
| Provider verification (API) | Each service's test suite | Spring Cloud Contract **or** Pact ([OQ-16](#133-open-questions)) | Proposed |
| Event schema validation | Producer tests (serialize → validate against JSON Schema) and consumer tests (deserialize sample payloads) | JSON Schema validator | Proposed |
| Implementation vs spec | Generated OpenAPI from code compared with `contracts/` spec | springdoc-openapi + diff (Proposed) | Proposed |

---

## 7. Infrastructure Architecture

### 7.1 Environments

| Aspect | Local Development | Staging | Production-style |
|---|---|---|---|
| Purpose | Daily development and debugging | Pre-production validation, demos, load tests | Portfolio "live" deployment mirroring production practices |
| Host | Developer machine | Ubuntu VM(s) provisioned by Terraform | Ubuntu VM(s) provisioned by Terraform |
| Orchestration | `docker-compose.yml` + `docker-compose.dev.yml` (via `scripts/dev-up.sh`) | `docker-compose.yml` + `docker-compose.prod.yml` | `docker-compose.yml` + `docker-compose.prod.yml` |
| Images | Built locally via `infrastructure/docker/dockerfiles/` | GHCR, pinned by digest | **Same digest** promoted from staging |
| Configuration | `.env` from `.env.example`; `local` Spring profile | Ansible-rendered `.env` + GitHub Environment secrets | Same as staging, separate secrets |
| TLS | None | Nginx + certificate ([OQ-17](#133-open-questions)) | Nginx + certificate |
| Observability | Optional `monitoring` Compose profile | Full stack (`infrastructure/monitoring/`) | Full stack + alerting |
| Data | Disposable | Disposable, reseeded | Backed up (`scripts/backup.sh`); restore tested (`scripts/restore.sh`) |
| Deploy trigger | Manual | Automatic on merge to `main` (`deploy-staging.yml`) | Manual approval gate |
| Status | Planned | Planned | Planned |

Kubernetes is **not** part of any MVP environment.

### 7.2 Deployment Architecture (Staging / Production-style)

```mermaid
flowchart TB
    user(["User browser"])
    gha["GitHub Actions"]
    ghcr[("GHCR")]

    subgraph VM["Ubuntu VM (provisioned by Terraform, configured by Ansible)"]
        nginx["Nginx :443<br/>static frontend + /api proxy"]
        subgraph appnet["Docker network: app"]
            gw["API Gateway"]
            svcs["7 services"]
        end
        subgraph datanet["Docker network: data"]
            pg[("PostgreSQL<br/>7 databases")]
            kafka{{"Kafka"}}
            redis[("Redis")]
        end
        subgraph obsnet["Docker network: observability"]
            otel["OTel Collector"]
            prom["Prometheus"]
            loki["Loki"]
            tempo["Tempo"]
            graf["Grafana"]
            agent["Log agent"]
        end
    end

    user -->|HTTPS| nginx --> gw --> svcs
    svcs --> pg & kafka & redis
    gw --> redis
    svcs -- OTLP traces --> otel --> tempo
    prom -- scrape /actuator/prometheus --> svcs
    agent -- container logs --> loki
    graf --> prom & loki & tempo
    nginx -->|"/grafana (restricted)"| graf

    gha -->|push images| ghcr
    gha -->|ansible-playbook deploy.yml over SSH| VM
    VM -->|pull by digest| ghcr
```

Whether staging and production share one VM or use separate VMs, and how many VMs are used, is [OQ-18](#133-open-questions). The topology above applies to each environment.

### 7.3 Component Configuration Locations

| Component | Location | Notes | Status |
|---|---|---|---|
| Dockerfiles | `infrastructure/docker/dockerfiles/` | Multi-stage builds invoked per service/frontend context; non-root user; JRE-only runtime image; `HEALTHCHECK`; pinned base image digests | Planned |
| Docker Compose | `infrastructure/docker/compose/` | `docker-compose.yml` (base), `docker-compose.dev.yml` (local dev), `docker-compose.prod.yml` (staging/production overrides); combined with `-f` | Planned |
| Nginx | `infrastructure/nginx/` | `nginx.conf` + `conf.d/`: TLS termination, static frontend, `/api` → gateway, security headers; **no business routing logic** | Planned |
| PostgreSQL | `infrastructure/databases/` | Init scripts creating 7 logical DBs + per-service users; tuned config; named volume | Planned |
| Kafka | `infrastructure/kafka/` | KRaft mode (no ZooKeeper, Proposed); declarative topic definitions + init script (auto-create disabled) | Planned |
| Redis | `infrastructure/redis/` | Password-protected `redis.conf`; cache and rate-limit usage only | Planned |
| Prometheus | `infrastructure/monitoring/prometheus/` | Scrape configs, recording and alert rules | Planned |
| Grafana | `infrastructure/monitoring/grafana/` | Provisioned datasources and dashboards as code | Planned |
| Loki | `infrastructure/monitoring/loki/` | Retention and log-shipper config | Planned |
| Tempo & OTel | `infrastructure/monitoring/tempo/` | Tempo storage + OTel Collector config receiving OTLP | Planned |
| Terraform | `infrastructure/terraform/` | `modules/` + `environments/` (`staging/`, `production/`); remote state backend [OQ-19](#133-open-questions) | Planned |
| Ansible | `infrastructure/ansible/` | `inventory/`, `playbooks/`, `roles/` for OS hardening, Docker, Nginx, deploy, monitoring, backup | Planned |

### 7.4 Terraform vs Ansible Responsibilities

| Concern | Terraform | Ansible |
|---|---|---|
| VMs, networks, firewall/security groups, static IPs, DNS records | ✅ | |
| OS packages, users, SSH hardening, Docker installation | | ✅ |
| Nginx configuration and certificates | | ✅ |
| Rendering `.env` and Compose files, deploying image digests | | ✅ |
| Backup cron jobs | | ✅ |
| Outputs consumed by the other tool | Inventory (IPs/hostnames) | – |

The cloud provider for Terraform is not yet decided ([OQ-19](#133-open-questions)).

---

## 8. CI/CD Architecture

### 8.1 Pipeline Overview

```mermaid
flowchart LR
    A["Push / Pull Request"] --> B["Code Quality<br/>format, lint, static analysis"]
    B --> C["Build"]
    C --> D["Unit Tests"]
    D --> E["Integration Tests<br/>Testcontainers"]
    E --> F["Security Scan<br/>Trivy fs, dependency review"]
    F --> G["Docker Build"]
    G --> H["Image Scan<br/>Trivy image"]
    H --> I{"Branch = main?"}
    I -- "No (PR)" --> Z["Report status on PR"]
    I -- Yes --> J["Push to GHCR<br/>tag: git SHA"]
    J --> K["Deploy to Staging<br/>Ansible"]
    K --> L["Health Check"]
    L --> M["Smoke Tests"]
    M --> N{"Manual approval<br/>(GitHub Environment)"}
    N --> O["Promote same digest<br/>Deploy Production-style"]
    O --> P["Health Check + Smoke Tests"]
    P -- failure --> R["Automatic rollback<br/>to previous digest"]
```

| Stage | CI or CD | Runs on |
|---|---|---|
| Code quality → image scan | **CI** | Every PR and every push to `main` |
| Push to GHCR | CI → CD boundary | Push to `main` and release tags only |
| Deploy staging, health check, smoke test | **CD** | Push to `main` (automatic) |
| Deploy production-style | **CD** | Manual approval |

### 8.2 Workflow Structure

```text
.github/
├── workflows/
│   ├── backend-ci.yml            # Path-filtered matrix per changed service: lint, build, unit & ArchUnit tests
│   ├── frontend-ci.yml           # Lint, type-check, unit/component tests, Vite production bundle check
│   ├── integration-tests.yml     # Testcontainers (PostgreSQL/Flyway, Kafka, Redis) + contract verification
│   ├── security-scan.yml         # Trivy filesystem/config scan, dependency review, scheduled audits
│   ├── docker-build.yml          # Multi-stage build via infrastructure/docker/dockerfiles, Trivy image scan, push GHCR
│   └── deploy-staging.yml        # Deploy pinned digest via Ansible / scripts/deploy.sh, run health-check.sh & smoke tests (with production promotion job/workflow when prod host is active)
├── dependabot.yml                # Maven/Gradle, npm, Docker, GitHub Actions, Terraform (Implemented)
├── CODEOWNERS                    # Directory ownership (Implemented)
└── pull_request_template.md      # Architecture & reliability PR checklist (Implemented)
```

### 8.3 Independent Service Builds

- `backend-ci.yml`, `integration-tests.yml`, and `docker-build.yml` use **path filters** to detect which directories changed (`backend/<service>/**`, `backend/api-gateway/**`).
- A change in shared build config, `infrastructure/docker/dockerfiles/**`, or workflow definitions triggers **all** affected services.
- A change in `contracts/openapi/<service>/**` or `contracts/asyncapi/<service>/**` triggers that service's verification and frontend contract checks.
- Each service is built, tested, scanned, and packaged into its own Docker image (`docker build -f infrastructure/docker/dockerfiles/... backend/<service>`). **No service build depends on another service's build.**
- Each service produces **its own image** and can be deployed alone. Deploying one service MUST NOT require redeploying others, unless contracts make it necessary.

### 8.4 Docker Image Tagging

| Tag | When | Mutable? | Used for deploy? |
|---|---|---|---|
| `sha-<full-git-sha>` | Every push to `main` | No | Yes (resolved to digest) |
| `v<MAJOR>.<MINOR>.<PATCH>` | Release tag | No | Yes (production-style) |
| `pr-<number>` | Optional, for PR preview | Yes | No |
| `latest` | **Not used** for deployment | – | No |

Images are also labeled with OCI metadata (`org.opencontainers.image.source`, `revision`, `created`).

### 8.5 Image Promotion

1. CI builds an image **once** per commit.
2. Staging deploys it **by digest** (`image@sha256:...`).
3. After staging smoke tests and manual approval, production-style deploys the **same digest**. Optionally a `v*` tag is added to the existing digest. **Images are never rebuilt for production.**
4. The set of deployed digests per environment is recorded as a release manifest (e.g., a deployment artifact or a versioned file on the server). This manifest is the basis for rollback.

### 8.6 Deployment Gates

| Gate | Enforced by |
|---|---|
| All required CI checks pass | Branch protection on `main` |
| At least one approving review | Branch protection |
| No critical/high vulnerabilities without an accepted exception | Trivy step (fail threshold configurable) |
| Staging health check and smoke tests pass | `deploy-staging.yml` (`scripts/health-check.sh`) |
| Human approval for production-style | GitHub Environment `production` with required reviewers |
| Database migration is backward compatible | PR checklist + expand/contract rule |

### 8.7 Rollback Strategy

| Scenario | Action |
|---|---|
| Health check or smoke test fails after deploy | Automatic: `scripts/rollback.sh` / Ansible redeploys the previous digests from the release manifest |
| Problem found later | Manual trigger running `scripts/rollback.sh` (via Ansible) with a chosen release manifest |
| Bad database migration | Never roll back schema automatically. Because of expand/contract, the previous app version is compatible; fix forward with a new migration. Restore from backup only as a last resort (runbook). |
| Bad event contract | Producers keep the previous major topic during migration windows, so consumers can be rolled back independently |

### 8.8 Secret Management

| Secret type | MVP storage | Consumed by |
|---|---|---|
| GHCR push | `GITHUB_TOKEN` (packages: write) | CI |
| SSH deploy key | GitHub Environment secret per environment | CD (Ansible) |
| DB passwords, JWT signing key, Redis password, QR signing key | GitHub Environment secrets → rendered by Ansible into a root-only `.env` on the server (or Ansible Vault – [OQ-20](#133-open-questions)) | Services at runtime |
| Grafana admin credentials | Same as above | Grafana |
| Cloud provider credentials | GitHub Environment secret (OIDC federation preferred if supported) | Terraform workflow |

Rules: no secrets in Git, images, or frontend bundles; `.env.example` contains only placeholder values; secrets are rotated after any suspected exposure. Dedicated secret stores (Vault, cloud secret managers) are Future.

---

## 9. Testing Architecture

### 9.1 Test Pyramid

| Type | Scope | Location | Proposed tools | Runs in | Status |
|---|---|---|---|---|---|
| **Unit** | Domain model, application services (ports mocked) | `backend/<svc>/src/test` | JUnit 5, AssertJ, Mockito | `backend-ci.yml` (every PR) | Proposed |
| **Integration** | Adapters with real dependencies: PostgreSQL + Flyway, Kafka, Redis; REST slice tests | `backend/<svc>/src/test` (tagged) | Testcontainers, Spring Boot Test | `integration-tests.yml` (every PR) | Proposed |
| **Architecture** | Layer dependency rules, naming, no JPA in domain, no cross-service imports | `backend/<svc>/src/test` | ArchUnit | `backend-ci.yml` (every PR) | Proposed |
| **Contract** | Provider API vs OpenAPI; event payloads vs JSON Schema; consumer expectations | `backend/<svc>/src/test` + `contracts/` | Spring Cloud Contract or Pact ([OQ-16](#133-open-questions)), JSON Schema validator | `integration-tests.yml` (every PR) | Proposed |
| **Frontend unit/component** | Components, hooks, stores | `frontend/src/**` | TBD ([OQ-12](#133-open-questions)) | `frontend-ci.yml` (every PR) | Proposed |
| **E2E** | Critical user journeys across services via the gateway, including PRS scenarios AT-01 … AT-12 where they are end-to-end | `tests/e2e/` | Playwright (PRS section 9) | Staging after deploy; nightly | Planned |
| **Smoke & Health** | Readiness endpoints + minimal happy-path API calls | `scripts/health-check.sh` + `tests/e2e/` | Shell/HTTP + smoke suite | `deploy-staging.yml` (every deploy) | Planned |
| **Load / Performance** | Seat contention, browse spike, checkout throughput | `tests/performance/k6/` | **k6** | On demand / pre-release against staging | Planned |
| **Resilience** | Broker outage, slow DB, service crash during saga, duplicate message delivery | `tests/resilience/` | Toxiproxy (Testcontainers module) and/or Docker fault injection | On demand / nightly | Proposed |

### 9.2 Key Correctness Tests (must exist before claiming the feature works)

These verify the project's core claims. Their concrete scenarios MUST be derived from the use cases.

| Claim | Evidence required |
|---|---|
| No double-booking | Concurrent integration test (many threads/requests on the same seat) + k6 contention scenario showing zero conflicts in final state |
| Holds expire correctly | Integration test with a controllable clock |
| Saga compensates on failure | Integration tests for each failure branch defined in the domain docs |
| Idempotent consumers | Test that delivers the same event twice and asserts a single side effect |
| Idempotent APIs | Test that repeats a request with the same `Idempotency-Key` and asserts the same response and a single effect |
| Outbox guarantees | Test that a rolled-back transaction publishes nothing and a committed one publishes exactly the outbox entry |

### 9.3 Test Data & Environments

- Integration tests use disposable containers, never shared databases.
- E2E and performance tests create their own data through public APIs (`scripts/dev-up.sh --seed` or test fixtures).
- Load test results (`tests/performance/k6/`) SHOULD be archived as CI artifacts and summarized in `docs/devops/` as portfolio evidence.

---

## 10. Observability & Operations

### 10.1 Structured Logging

| Rule | Detail |
|---|---|
| Format | JSON to stdout in containers; human-readable in `local` profile |
| Mandatory fields | `timestamp`, `level`, `service`, `env`, `traceId`, `spanId`, `correlationId`, `logger`, `message` |
| Context propagation | MDC populated from tracing context and `X-Correlation-Id` |
| Sensitive data | No passwords, tokens, full QR payloads, or personal data in logs |
| Shipping | Container logs → log agent → Loki (agent choice: [OQ-15](#133-open-questions)) |
| Status | Planned |

### 10.2 Metrics

| Category | Source | Examples |
|---|---|---|
| RED (rate, errors, duration) | Micrometer via `/actuator/prometheus` | HTTP request rate, 5xx ratio, p95/p99 latency per endpoint |
| JVM | Micrometer | Heap, GC pauses, threads |
| Database | HikariCP metrics, `postgres_exporter` (Proposed) | Pool saturation, slow queries, connections |
| Kafka | Client metrics, Kafka exporter (Proposed) | Consumer lag per group, DLT message count |
| Redis | `redis_exporter` (Proposed) | Memory, hit ratio, rejected rate-limit requests |
| Business (Proposed) | Custom Micrometer metrics | Hold success/conflict rate, hold expirations, checkout success/compensation rate, check-in rate, outbox backlog |

Metric names follow Micrometer conventions with a `seatflow_` prefix for custom metrics, and labels limited to low-cardinality values (never user or seat IDs).

### 10.3 Distributed Tracing

- OpenTelemetry instrumentation exports OTLP to the OTel Collector, which forwards to Tempo. Instrumentation approach (OTel Java agent vs Micrometer Tracing bridge) is [OQ-15](#133-open-questions).
- W3C Trace Context (`traceparent`) is propagated over HTTP **and** Kafka headers, so a checkout can be followed from the gateway through all services and messages.
- Grafana links logs ↔ traces via `traceId` (Loki derived fields → Tempo).

### 10.4 Correlation ID vs Trace ID

| ID | Generated by | Scope | Purpose |
|---|---|---|---|
| `traceId` | OpenTelemetry (gateway or first service) | One technical request tree | Latency analysis, span-level debugging |
| `correlationId` | Gateway (if the client does not send one) / saga initiator | One business flow that may span multiple traces (e.g., async saga steps, retries) | Business-level investigation across async boundaries |

Both appear in logs, Problem Details error responses, and event envelopes.

### 10.5 Health Checks

| Endpoint | Purpose | Used by |
|---|---|---|
| `/actuator/health/liveness` | Process alive | Docker `HEALTHCHECK`, restart policy |
| `/actuator/health/readiness` | Ready to serve (DB reachable, migrations applied) | Deploy health gate, Nginx/gateway routing decisions |
| `/actuator/prometheus` | Metrics | Prometheus (internal network only) |
| `/actuator/info` | Build version, git SHA | Smoke tests, release verification |

Actuator endpoints MUST NOT be exposed through Nginx publicly.

### 10.6 Dashboards (Proposed, provisioned as code)

| Dashboard | Content |
|---|---|
| System overview | Health of all services, error rates, latency, saturation |
| Per-service RED | Requests, errors, latency by endpoint |
| Seat reservation | Hold attempts vs conflicts, active holds, expirations, reservation latency |
| Checkout saga | Started / completed / compensated, step durations, stuck sagas |
| Messaging | Consumer lag, outbox backlog, DLT counts |
| Infrastructure | Host CPU/memory/disk, PostgreSQL, Kafka, Redis |
| Load test | k6 results (optional, via Prometheus remote write) |

### 10.7 Alerting (Proposed)

| Alert | Condition (indicative) | Severity |
|---|---|---|
| Service down | Readiness failing > 2 min | Critical |
| High error rate | 5xx ratio > 5% over 5 min | High |
| Latency regression | p95 above target over 10 min | Medium |
| Consumer lag growing | Lag increasing over 10 min | High |
| Outbox backlog | Unpublished rows older than N minutes | High |
| DLT not empty | Any new DLT message | Medium |
| Disk usage | > 80% | High |
| Backup failed | Last successful backup > 26 h | High |

Alert routing tool (Grafana Alerting vs Prometheus Alertmanager) and notification channel are [OQ-21](#133-open-questions). Every alert MUST link to a runbook.

### 10.8 Backup & Restore

| Item | Approach (Proposed) |
|---|---|
| PostgreSQL | Nightly `pg_dump` **per database** (preserves service isolation), compressed, retained N days, copied off-host |
| Kafka | Not backed up in MVP; outbox tables allow re-publishing if required |
| Redis | Not backed up (non-authoritative) |
| Grafana | Dashboards are code; no backup needed |
| Restore drill | Documented in `docs/devops/BACKUP_RESTORE.md` and `docs/devops/DISASTER_RECOVERY.md`; executed via `scripts/backup.sh` & `scripts/restore.sh` on staging at least once per release cycle |
| Automation | Ansible `backup` role wrapping `scripts/backup.sh` + cron; alert on failure |

### 10.9 Incident Runbooks

Location: `docs/devops/RUNBOOKS/`. Each runbook follows: **Symptoms → Impact → Diagnosis (dashboards, queries) → Mitigation → Root cause follow-up**.

Initial runbooks (Proposed): service down, high error rate, Kafka consumer lag, outbox backlog, DLT messages, stuck checkout sagas, database connection exhaustion, disk full, failed deployment / rollback, restore from backup.

---

## 11. Development Workflow

### 11.1 Branching Strategy (Proposed)

**Trunk-based development with short-lived branches.**

| Branch | Purpose | Lifetime |
|---|---|---|
| `main` | Always deployable; auto-deploys to staging | Permanent, protected |
| `feat/<scope>-<short-desc>` | New functionality | < 3 days ideally |
| `fix/<scope>-<short-desc>` | Bug fix | Short |
| `chore/`, `docs/`, `refactor/`, `ci/`, `infra/` | Non-feature work | Short |
| Tags `v<semver>` | Releases promoted to production-style | Permanent |

GitFlow (`develop`, `release/*`) is not used: it adds overhead without benefit for continuous deployment.

### 11.2 Commit Message Convention

[Conventional Commits](https://www.conventionalcommits.org/) with the service or area as scope:

```text
<type>(<scope>): <imperative summary>

[optional body: what and why]

[optional footer: BREAKING CHANGE: ..., Refs: #123]
```

| Type | Use |
|---|---|
| `feat` | New behavior |
| `fix` | Bug fix |
| `refactor` | No behavior change |
| `test` | Tests only |
| `docs` | Documentation only |
| `build` / `ci` | Build system / pipelines |
| `chore` | Maintenance |
| `perf` | Performance |

Scopes: `identity`, `event`, `venue`, `reservation`, `order`, `payment`, `ticket`, `gateway`, `frontend`, `contracts`, `infra`, `docs`, `platform`.

### 11.3 Pull Request Conventions

- One logical change per PR; ideally < 400 changed lines (excluding generated files).
- Title follows the commit convention (used as the squash-merge message).
- **Squash merge** to keep `main` linear.
- PR template sections: *Summary*, *Linked issue / user story*, *Type of change*, *Affected services*, *Contract changes*, *DB migration*, *How it was tested*, *Screenshots (UI)*, *Rollback notes*.
- `CODEOWNERS` assigns reviewers per directory.

### 11.4 Code Review Checklist

- [ ] Change respects service boundaries; no access to another service's DB or internals.
- [ ] Domain layer has no framework/infrastructure imports.
- [ ] No business logic added to the gateway, shared technical modules, or frontend-only checks without backend enforcement.
- [ ] Contracts updated first and backward compatible (or versioned).
- [ ] Events published via outbox; consumers are idempotent.
- [ ] Retriable unsafe endpoints support idempotency keys.
- [ ] Flyway migration is new (not edited), and expand/contract-safe.
- [ ] Concurrency considered (locking, versioning, unique constraints) where state is contended.
- [ ] Timeouts and error handling on outbound calls.
- [ ] Tests at the right level; architecture tests pass.
- [ ] Logs are structured and contain no secrets or personal data; metrics have low-cardinality labels.
- [ ] Docs updated (README, ADR, domain/database docs when affected).

### 11.5 Definition of Done

A backlog item is **Done** when:

1. Acceptance criteria from the user story are met.
2. Code is merged to `main` via a reviewed PR with all checks green.
3. Unit, integration, and (where applicable) contract tests are added and pass.
4. API/event contracts and docs are updated.
5. Flyway migrations (if any) are applied successfully in staging.
6. The change is deployed to staging and smoke tests pass.
7. Relevant metrics/logs/traces are observable; alerts/runbooks are updated if new failure modes appear.
8. No new critical/high vulnerabilities.

### 11.6 Environment Configuration

| Layer | Mechanism |
|---|---|
| Defaults | `application.yml` per service (safe, non-secret defaults) |
| Local overrides | `application-local.yml` + root `.env` (copied from `.env.example`, git-ignored) |
| Staging / production | Environment variables injected by Compose from Ansible-rendered `.env` files |
| Secrets | Never in YAML or Git; see [Section 8.8](#88-secret-management) |
| Naming | `SEATFLOW_<SERVICE>_<KEY>` for custom variables; standard Spring relaxed binding for framework properties |

Configuration follows the **12-factor** principle: the same image runs in every environment, and only configuration changes.

### 11.7 Local Development Workflow (Proposed)

```mermaid
flowchart LR
    A["Clone repo"] --> B["cp .env.example .env"]
    B --> C["scripts/dev-up.sh<br/>PostgreSQL, Kafka, Redis<br/>(+ optional monitoring)"]
    C --> D["Run target service(s) in IDE<br/>profile: local"]
    C --> E["Run frontend<br/>Vite dev server"]
    D --> F["scripts/health-check.sh"]
    E --> F
    F --> G["Develop → test → PR"]
```

- Developers run only the services they actively edit from the IDE; remaining services can run via `docker-compose.yml` + `docker-compose.dev.yml`.
- `scripts/dev-up.sh --down` stops containers; `--clean` removes local volumes.

---

## 12. Implementation Roadmap

Each phase has deliverables and **exit criteria**. A phase is complete only when its exit criteria are verifiable in the repository or CI.

### Phase 1 – Repository Foundation

| Deliverables | Exit criteria | Status |
|---|---|---|
| Git repository initialized (`main`); root `README.md`, `.gitignore`, `.editorconfig`, `.env.example` | Repository initialized; README explains the project and links to docs | **Implemented** |
| `docs/README.md` index + ADR framework (`ADR-0001`); `.github/` templates (`CODEOWNERS`, `pull_request_template.md`, `dependabot.yml`) | Index and governance files present and linked | **Implemented** |
| Existing product/domain/database documents uploaded under `docs/` per [Section 2.3](#23-detailed-repository-tree); GitHub remote + branch protection configured | All referenced documents reachable via relative links; branch protection active on GitHub | Pending user upload / remote push |

### Phase 2 – Architecture & Contracts

| Deliverables | Exit criteria |
|---|---|
| This blueprint reconciled with domain/database docs; open questions triaged | No blocking open question remains for Phases 3–5 |
| ADRs for key decisions (Section 13.1 and resolved open questions) | ADRs exist in `docs/architecture/adr/` |
| OpenAPI v1 specs for all 7 services (MVP endpoints) | Specs lint clean in CI |
| Event envelope schema, event schemas, and AsyncAPI files under `contracts/asyncapi/` for events listed in `DOMAIN_EVENTS_AND_COMMANDS.md` | Every documented event has a schema; no undocumented events |

### Phase 3 – Backend Foundation

| Deliverables | Exit criteria |
|---|---|
| Service skeletons under `backend/<service>/` with the package structure from [3.5](#35-standard-service-package-structure-ddd--hexagonal) | Each service starts, exposes health endpoints, and builds independently |
| `backend/api-gateway/` with routing, JWT validation, rate limiting, correlation ID | Requests routed to all services; unauthenticated requests rejected on protected routes |
| ArchUnit rules; unit/integration test setup with Testcontainers | Architecture tests fail on a deliberate violation |
| Multi-stage Dockerfiles in `infrastructure/docker/dockerfiles/` | Images build per service and run with a non-root user |

### Phase 4 – Database & Infrastructure Foundation

| Deliverables | Exit criteria |
|---|---|
| `docker-compose.yml` + `docker-compose.dev.yml` + `infrastructure/{databases,kafka,redis}/` + `scripts/dev-up.sh` | `scripts/dev-up.sh` brings up PostgreSQL (7 DBs + users), Kafka (declared topics), and Redis cleanly |
| Flyway baseline migrations derived from the DDL, after OQ-25, OQ-26, and OQ-28 are resolved | Each service migrates its own DB on a clean start; schema matches `DATABASE_DESIGN.md` |
| Outbox/inbox/idempotency tables and technical infrastructure | Integration tests prove outbox publish and inbox de-duplication |

### Phase 5 – Core Business Implementation

| Deliverables | Exit criteria |
|---|---|
| Identity, Event, Venue use cases (MVP stories) | Contract and integration tests pass |
| Reservation: provisioning, `show_sale_controls`, holds with row locks, expiry, confirmation | Concurrent hold test against PostgreSQL proves no double-booking; a stale expiry worker does not release a newer hold |
| Order: checkout saga; Payment: authorize, capture, `UNKNOWN` reconciliation; Ticket: issuance from `order.confirmed`, hashed QR, single-use check-in | Saga states match `checkout_sagas`; a timeout does not release seats; duplicate `order.confirmed` issues one ticket per order item |
| End-to-end happy path via gateway | API-level E2E test passes locally |

### Phase 6 – Frontend Integration

| Deliverables | Exit criteria |
|---|---|
| App shell, routing, auth, HTTP client, generated API types | Frontend builds in `frontend-ci.yml`; types are regenerated from contracts without drift |
| Customer flow: browse → select seats → hold → pay → view QR ticket | Manual demo + E2E test on staging |
| Organizer flow (event/show/tier/venue management per user stories) | Covered by user story acceptance criteria |
| Check-in flow | Valid, duplicate, and invalid ticket scenarios demonstrated |

### Phase 7 – CI/CD & Deployment

| Deliverables | Exit criteria |
|---|---|
| CI workflows per [Section 8.2](#82-workflow-structure) (`backend-ci.yml`, `frontend-ci.yml`, `integration-tests.yml`, `security-scan.yml`, `docker-build.yml`) | A change to one service builds and tests only that service |
| GHCR publishing with SHA tags and OCI labels | Images visible in GHCR |
| Terraform (`infrastructure/terraform/`) + Ansible (`infrastructure/ansible/`) + operational scripts (`deploy.sh`, `rollback.sh`, `health-check.sh`) | `terraform apply` + `ansible-playbook provision.yml` produce a working host from scratch |
| `deploy-staging.yml` with health check and smoke tests; manual promotion; automated rollback | A deliberately broken deploy is rolled back automatically |

### Phase 8 – Observability, Security & Reliability

| Deliverables | Exit criteria |
|---|---|
| `infrastructure/monitoring/` (Prometheus, Grafana, Loki, Tempo) + DevOps docs in `docs/devops/` | A single checkout can be traced across services and correlated with its logs |
| Alert rules + `docs/devops/RUNBOOKS/`; `scripts/backup.sh` & `scripts/restore.sh` automation + restore drill | Test alert fires and links to a runbook; restore drill documented in `docs/devops/BACKUP_RESTORE.md` |
| Trivy (fs + image), Dependabot, `docs/devops/SECURITY_POLICY.md` review | No unaccepted critical/high findings |
| k6 load tests (`tests/performance/k6/`) and resilience tests (`tests/resilience/`) | Results published in docs (throughput, latency, zero double-booking) |

### Phase 9 – Advanced DevOps Enhancements (Future)

| Candidate | Precondition |
|---|---|
| Kubernetes + Helm charts | MVP stable on Compose; clear learning/portfolio goal |
| GitOps with Argo CD | Kubernetes in place |
| Service mesh / mTLS | Kubernetes in place; real need for traffic policy |
| Schema registry with Avro/Protobuf | Event count/evolution pain justifies it |
| Separate database instances, replicas | Measured resource contention |
| SLOs and error budgets | Sufficient metrics history |

---

## 13. Architecture Decisions & Open Questions

### 13.1 Agreed Decisions

These come from the project's agreed architecture. Each SHOULD be captured as an ADR in `docs/architecture/adr/`.

| ID | Decision | Status |
|---|---|---|
| AD-01 | Monorepo with flat `backend/<service>` layout and structured `docs/`, `contracts/`, `infrastructure/`, `scripts/`, `tests/`, `.github/` ([ADR-0001](./adr/ADR-0001-monorepo-and-repository-layout.md)) | Implemented |
| AD-02 | 7 data-owning microservices: Identity, Event, Venue, Reservation, Order, Payment, Ticket | Planned |
| AD-03 | Database-per-Service on PostgreSQL; no shared database, no cross-DB foreign keys | Planned |
| AD-04 | Spring Cloud Gateway as API Gateway with no business logic | Planned |
| AD-05 | REST for commands; Kafka for domain events and command results ([ADR-0011](./adr/ADR-0011-rest-commands-and-kafka-events.md)) | Planned |
| AD-06 | Transactional Outbox/Inbox, idempotency, and Saga for reliability | Planned |
| AD-07 | Redis for cache and rate limiting only; never the source of truth for seat ownership | Planned |
| AD-08 | DDD (strategic + proportionate tactical) and Hexagonal Architecture inside services | Planned |
| AD-09 | No shared library containing business logic; no shared domain model or JPA entities | Planned |
| AD-10 | Frontend: React, TypeScript, Vite, TanStack Query, Zustand | Planned |
| AD-11 | Docker Compose for MVP; Kubernetes, Helm, GitOps, service mesh are Future | Planned |
| AD-12 | GitHub Actions + GHCR; Terraform + Ansible; Nginx | Planned |
| AD-13 | Prometheus, Grafana, Loki, OpenTelemetry + Tempo for observability | Planned |
| AD-14 | k6 for load testing; Trivy and Dependabot for security scanning; Flyway for migrations | Planned |
| AD-15 | Backend build & runtime: **Maven + Java 21 LTS + Spring Boot 3.4.x / Spring Cloud 2024.0.x** ([ADR-0002](./adr/ADR-0002-backend-build-and-runtime-stack.md)) | Planned |
| AD-16 | **Orchestrated Checkout Saga** in `order-service` ([ADR-0003](./adr/ADR-0003-orchestrated-checkout-saga.md)); seats stay held until capture ([ADR-0010](./adr/ADR-0010-checkout-hold-expire-cancel-and-ticket-issue.md)); REST commands and Kafka events ([ADR-0011](./adr/ADR-0011-rest-commands-and-kafka-events.md)) | Planned |
| AD-17 | **Seat concurrency**: `SELECT ... FOR UPDATE` in deterministic order, database-time expiry, ownership-checked release ([ADR-0006](./adr/ADR-0006-seat-locking-aligned-with-database-design.md)). Supersedes the earlier `@Version` proposal. | Planned |
| AD-18 | **Show provisioning and sale-control projection** ([ADR-0007](./adr/ADR-0007-show-publication-and-sale-control-projection.md), amended by [ADR-0012](./adr/ADR-0012-event-driven-provisioning-snapshot.md)). Event sends the snapshot; Reservation does not call back. | Planned |
| AD-19 | **Database Design v2.1.0** is the current schema baseline: 7 databases, 55 tables after ADR-0013, no cross-database foreign keys. v2.0.0 is historical | Identity Flyway V001 exists; V002 applies ADR-0013 |

### 13.2 Decisions Proposed by This Blueprint (require approval)

| ID | Proposal | Section |
|---|---|---|
| PD-01 | Package layout `domain / application / infrastructure / interfaces`, with driving adapters in `interfaces` and driven adapters in `infrastructure` | 3.5 |
| PD-02 | Base package `com.seatflow.<context>` and naming conventions | 3.6 |
| PD-03 | Single frontend app with three route areas | 4.1 |
| PD-04 | One PostgreSQL server with 7 logical DBs and per-service users for MVP | 5.1 |
| PD-05 | Flyway naming `V<NNN>__<desc>.sql`, expand/contract migrations | 5.3 |
| PD-06 | Topic per producing context `seatflow.<context>.events`, technical event envelope, JSON Schema in Git | 6.3 |
| PD-07 | URI-based API versioning `/api/v1` | 6.4 |
| PD-08 | Trunk-based development, Conventional Commits, squash merge | 11 |
| PD-09 | Image tags by git SHA, deploy by digest, promotion without rebuild | 8.4–8.5 |
| PD-10 | Kafka in KRaft mode | 7.3 |
| PD-11 | Internal service-to-service REST bypasses the public gateway | 3.3 |

### 13.3 Open Questions

| ID | Question | Impact | Blocks phase |
|---|---|---|---|
| **OQ-01** | Product context, PRS v1.0.0, and Database Design v2.0.0 are uploaded. **Still missing:** user stories, use cases, `SYSTEM_ARCHITECTURE.md`, and the domain documents. Hold TTL is still not stated in the PRS. | Event names and remaining product rules | 2 |
| OQ-02 | Final list of aggregates per service (from `AGGREGATE_CATALOG.md`)? | Package structure, schemas | 3 |
| OQ-03 | Event serialization: JSON + JSON Schema (proposed) vs Avro/Protobuf + schema registry? | Contracts, tooling | 2 |
| ~~OQ-04~~ | **Resolved for orchestration ownership ([ADR-0003](./adr/ADR-0003-orchestrated-checkout-saga.md), [ADR-0008](./adr/ADR-0008-checkout-saga-steps-from-database-flows.md)).** Transport is REST commands plus Kafka events ([ADR-0011](./adr/ADR-0011-rest-commands-and-kafka-events.md)). Exact timeout values and remaining event names still need the domain catalog. | — | Resolved |
| ~~OQ-05~~ | **Resolved ([ADR-0006](./adr/ADR-0006-seat-locking-aligned-with-database-design.md)):** Pessimistic row locks per the database baseline. ADR-0004 is superseded. Hold TTL is still undefined. | — | Resolved |
| ~~OQ-06~~ | **Resolved ([ADR-0007](./adr/ADR-0007-show-publication-and-sale-control-projection.md), [ADR-0012](./adr/ADR-0012-event-driven-provisioning-snapshot.md)):** Event sends a provisioning snapshot to Reservation; holds use the local sale-control projection. Organizer membership lives in `event_db`. ADR-0005 is superseded. | — | Resolved |
| OQ-07 | Physical database topology for staging/production: one PostgreSQL server (proposed) vs one per service? | Infra cost, isolation | 4 |
| OQ-08 | Run Flyway at application startup vs as a separate pre-deploy step/job? | Deploy pipeline, rollback | 4 |
| ~~OQ-09~~ | **Resolved ([ADR-0002](./adr/ADR-0002-backend-build-and-runtime-stack.md)):** Apache Maven with standalone service `pom.xml` builds. | — | Resolved |
| ~~OQ-10~~ | **Resolved ([ADR-0002](./adr/ADR-0002-backend-build-and-runtime-stack.md)):** Java 21 LTS + Spring Boot 3.4.x / Spring Cloud 2024.0.x. | — | Resolved |
| OQ-11 | Allow a technical-only BOM/starter (logging, tracing, outbox infrastructure) vs keep each `backend/<service>` 100% standalone to avoid coupling? | Coupling vs duplication | 3 |
| OQ-12 | PRS section 9 names Playwright for end-to-end tests. Still open: router, unit/component test runner, API mocking, form library, UI component library, OpenAPI type generator, linter/formatter | Frontend structure, CI | 6 |
| OQ-13 | Frontend runtime configuration: build-time `VITE_*` per environment vs runtime config file (needed for "build once, promote" images)? | Frontend image promotion | 6–7 |
| OQ-14 | Pagination style (offset vs cursor) and standard list response shape? | Contracts | 2 |
| OQ-15 | Telemetry agents: OTel Java agent vs Micrometer Tracing; log shipper (Grafana Alloy vs Promtail vs Docker Loki driver)? | Observability setup | 8 |
| OQ-16 | Contract testing tool: Spring Cloud Contract vs Pact? | Test architecture | 3 |
| OQ-17 | Domain name and TLS certificate source (Let's Encrypt via Certbot, cloud-managed)? | Nginx, Ansible | 7 |
| OQ-18 | Staging and production-style: separate VMs or a shared VM? How many VMs and what size? | Terraform, cost | 7 |
| OQ-19 | Cloud provider for Terraform and remote state backend? | Terraform modules | 7 |
| OQ-20 | Server-side secrets: GitHub Environment secrets rendered by Ansible vs Ansible Vault vs both? | CD, security | 7 |
| OQ-21 | Alerting: Grafana Alerting vs Prometheus Alertmanager; notification channel (email, Discord, Telegram, Slack)? | Operations | 8 |
| ~~OQ-22~~ | **Resolved by [ADR-0013](./adr/ADR-0013-keycloak-oidc-jwt-rbac.md):** Keycloak issues JWT; Gateway and services both validate; refresh stays in Keycloak. | — | Resolved |
| ~~OQ-23~~ | **Resolved by the database baseline:** the QR value is an opaque random token; `ticket_qr_credentials` stores only `token_hash`. Offline verification is not described and stays out of this decision. | — | Resolved |
| OQ-24 | Performance targets (concurrent users, holds/second, p95 latency) to define load test pass criteria? | Load testing, capacity | 8 |
| OQ-25 | `reservation_db` has `outbox_events` but no `inbox_messages`, while Reservation consumes sale-control events. Add an inbox table before Flyway? | Idempotent consumption | 4 |
| ~~OQ-26~~ | **Resolved by Decision Log:** a seat may be held again after expiry or cancellation. v2.1.0 must drop `UNIQUE (reservation_items.show_seat_id)` and enforce one `ACTIVE` ticket per show seat with a partial unique index. The v2.0.0 DDL is not updated yet. | — | Resolved |
| ~~OQ-27~~ | **Resolved ([ADR-0011](./adr/ADR-0011-rest-commands-and-kafka-events.md)):** REST commands from Order to Reservation and Payment; Kafka events for results. Kafka request-reply is not used in the MVP. | — | Resolved |
| OQ-28 | `event_staff_assignments` uses `UNIQUE (event_id, show_id, user_id, staff_role)` while `show_id` is nullable. In PostgreSQL, NULL values do not collide, so an event-wide assignment can be inserted twice. Use `UNIQUE NULLS NOT DISTINCT` or split the constraint? | Staff authorization data | 4 |
| ~~OQ-29~~ | **Resolved:** OD-01 … OD-09 are CLOSED in the Decision Log. DB-OD items that conflict with those decisions are superseded until DDL v2.1.0. | — | Resolved |
| ~~OQ-30~~ | **Resolved:** Reservation `ACTIVE` and Show Seat `HELD` are different states. | — | Resolved |
| ~~OQ-31~~ | **Resolved:** Order uses `PENDING_PAYMENT`, `PAYMENT_PROCESSING`, `CONFIRMED`, `PAYMENT_FAILED`, `EXPIRED`, `CANCELLED`, `COMPENSATING`, `COMPENSATED`. | — | Resolved |
| ~~OQ-32~~ | **Resolved:** Payment Intent and Payment Attempt have separate state sets. `UNKNOWN` belongs to the attempt; `REQUIRES_RECONCILIATION` belongs to the intent. | — | Resolved |
| ~~OQ-33~~ | **Resolved:** hold 10 minutes, one extension of up to 5 minutes. | — | Resolved |
| ~~OQ-34~~ | **Resolved:** seats stay `HELD` after authorize until capture succeeds; expire and cancel update Reservation and Order separately; Order becomes `CONFIRMED` only after `payment.captured` and `reservation.confirmed`, then Ticket Service consumes `order.confirmed`. See Decision Log section 6. | — | Resolved |

### 13.4 Architecture Risks

| ID | Risk | Likelihood | Impact | Mitigation |
|---|---|---|---|---|
| R-01 | Implementation has not started; OpenAPI and JSON Schema are still missing | Medium | High | Accept the Implementation Plan, then generate contracts during M0–M1 |
| R-12 | v2.0.0 unique constraints still block resale of an expired seat | High | Critical | Generate Flyway only from v2.1.0 DDL |
| R-02 | Scope too large for a solo/portfolio timeline (7 services + full DevOps stack) | High | High | Strict phase exit criteria; deliver a vertical slice (customer happy path) early; keep Phase 9 optional |
| R-03 | Distributed monolith: excessive synchronous REST chains between services | Medium | High | Max 2 synchronous hops; event-fed projections; review call graph in ADRs |
| R-04 | Double-booking under load due to incorrect locking or relying on cache | Medium | Critical | ADR-0006 row locks; PostgreSQL concurrency tests and a k6 contention scenario as release gates |
| R-11 | Flyway copied from the v2.0.0 DDL before OQ-25, OQ-26, and OQ-28 are fixed | High | High | Resolve those items, then create migrations; do not treat the DDL scripts as the migration history |
| R-05 | Accidental introduction of a shared business library across `backend/*` services | Medium | Medium | Code ownership + review checklist + ArchUnit rule banning cross-service/shared domain packages |
| R-06 | Resource limits: 7 JVMs + Kafka + PostgreSQL + observability on small VMs | High | Medium | JVM memory tuning, container limits, right-sized VM (OQ-18), optional observability profile locally |
| R-07 | Contract drift between frontend, services, and specs | Medium | Medium | Contract-first, generated types, CI diff checks |
| R-08 | Saga stuck states (lost messages, timeouts) | Medium | High | Outbox/inbox, saga timeouts, stuck-saga dashboard and runbook |
| R-09 | Secrets leaked via Git or images | Low | High | `.gitignore`, Trivy secret scanning, GitHub push protection, review checklist |
| R-10 | Over-engineering simple services (Identity) with full DDD ceremony | Medium | Low | Right-sizing table (Section 3.7) |

---

*End of document. Changes to this blueprint MUST be made via pull request, and significant decisions MUST be recorded as ADRs.*
