# ADR-0001: Monorepo Strategy and Standard Repository Layout

- **Status:** Accepted
- **Date:** 2026-12-25
- **Deciders:** SeatFlow Architecture / Engineering

## Context

SeatFlow consists of an API Gateway, 7 domain microservices (`identity`, `event`, `venue`, `reservation`, `order`, `payment`, `ticket`), a React/TypeScript web frontend, OpenAPI/AsyncAPI contracts, Docker/Terraform/Ansible/monitoring infrastructure, operational scripts, and cross-service test suites. As an engineering portfolio project, reviewers and contributors need to inspect system boundaries, contracts, code, and DevOps automation coherently without losing independent per-service build and deployment capabilities.

## Decision

We adopt a **single Git monorepo** with a flat service layout under `backend/` and clear separation of concerns at the top level:

- `docs/` — split into `product/`, `architecture/`, `domain/`, `database/`, `api/`, `engineering/`, and `devops/` (including `RUNBOOKS/`).
- `frontend/` — single React + TypeScript + Vite web workspace covering Customer, Organizer, and Check-in areas.
- `backend/` — flat directories for `api-gateway` and each of the 7 microservices (`identity-service`, `event-service`, `venue-service`, `reservation-service`, `order-service`, `payment-service`, `ticket-service`), with no shared business-logic module.
- `contracts/` — `openapi/` and `asyncapi/` specifications acting as the integration source of truth.
- `infrastructure/` — `docker/` (`compose/` and `dockerfiles/`), `nginx/`, `terraform/`, `ansible/`, `monitoring/` (`prometheus/`, `grafana/`, `loki/`, `tempo/`), `databases/`, `kafka/`, and `redis/`.
- `scripts/` — operational entrypoints (`dev-up.sh`, `deploy.sh`, `rollback.sh`, `backup.sh`, `restore.sh`, `health-check.sh`).
- `tests/` — cross-service `e2e/`, `performance/k6/`, and `resilience/` suites.
- `.github/workflows/` — dedicated pipelines (`backend-ci.yml`, `frontend-ci.yml`, `integration-tests.yml`, `security-scan.yml`, `docker-build.yml`, `deploy-staging.yml`) using path filtering so each service builds, tests, and packages independently.

## Alternatives Considered

| Option | Pros | Cons | Why not chosen |
|---|---|---|---|
| Polyrepo (one repo per service + infra repo) | Hard repository isolation | High maintenance overhead, cross-repo contract drift, fragmented portfolio review | Disproportionate operational friction for MVP |
| Deeply nested `backend/services/<svc>` + split infra folders | Separates gateway from services | Deeper paths, diverges from preferred flat layout | Flat `backend/<service>` is cleaner and easier to navigate |

## Consequences

- **Positive:** Atomic contract + implementation reviews, unified documentation and DevOps visibility, straightforward navigation for reviewers.
- **Negative / Trade-offs:** CI workflows MUST enforce path filtering and ArchUnit boundaries to prevent accidental cross-service coupling.
- **Follow-up actions:** Enforce independent per-service builds in `.github/workflows/backend-ci.yml` and `docker-build.yml`.
