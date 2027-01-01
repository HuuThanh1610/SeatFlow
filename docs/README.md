# SeatFlow Documentation Index

This directory is the central knowledge base for **SeatFlow**. Every document carries an explicit lifecycle status (`Implemented`, `Planned`, `Proposed`, or `Future`) so reviewers can distinguish verified implementation from planned design.

---

## Directory Map

| Area | Directory | Scope |
|---|---|---|
| **Product** | `docs/product/` | PRD, user stories, and use cases |
| **Architecture** | `docs/architecture/` | System architecture, repository blueprint, ADRs, and diagrams |
| **Domain** | `docs/domain/` | Strategic/tactical DDD models, aggregate catalog, context relationships, events & commands |
| **Database** | `docs/database/` | Database-per-service design, ERDs, domain-to-DB traceability, reference DDL |
| **API** | `docs/api/` | REST/gateway conventions, error catalog, pagination, idempotency guidelines |
| **Engineering** | `docs/engineering/` | Local setup, coding standards, testing strategy, contribution workflow |
| **DevOps** | `docs/devops/` | DevOps architecture, CI/CD, deployment, networking, security, backup/DR, monitoring, runbooks |

---

## Document Catalog & Status

### Architecture (`docs/architecture/`)

| Document | Path | Status |
|---|---|---|
| Project Repository Blueprint | [`architecture/PROJECT_REPOSITORY_BLUEPRINT.md`](architecture/PROJECT_REPOSITORY_BLUEPRINT.md) | Implemented (v0.5) |
| Architecture Decision Records | [`architecture/adr/README.md`](architecture/adr/README.md) | Implemented (ADRs 0001–0013) |
| System Architecture | `architecture/SYSTEM_ARCHITECTURE.md` | Pending upload / Planned |

### Product (`docs/product/`)

| Document | Path | Status |
|---|---|---|
| Project Context | [`product/PROJECT_CONTEXT.md`](product/PROJECT_CONTEXT.md) | Uploaded (v1.0.0, Đề xuất) |
| Product Requirements Specification | [`product/PRS.md`](product/PRS.md) | Baseline v1.2.0 |
| Decision Log | [`product/DECISION_LOG.md`](product/DECISION_LOG.md) | 1.3.0; OD, checkout, COM-01, SM 0.14.4, and ADR-0013 auth closed |
| Document structure | [`DOCUMENT_STRUCTURE.md`](DOCUMENT_STRUCTURE.md) | Uploaded |
| User Stories | [`product/user-stories/README.md`](product/user-stories/README.md) | Reviewed 0.1.0 |
| Use Cases | [`product/use-cases/README.md`](product/use-cases/README.md) | Reviewed 0.2.1 |

### Domain (`docs/domain/`)

| Document | Path | Status |
|---|---|---|
| Domain Model | [`domain/DOMAIN_MODEL.md`](domain/DOMAIN_MODEL.md) | Baseline 0.2.1 |
| Aggregate Catalog | [`domain/AGGREGATE_CATALOG.md`](domain/AGGREGATE_CATALOG.md) | Baseline 0.2.1 |
| Domain Relationships | [`domain/DOMAIN_RELATIONSHIPS.md`](domain/DOMAIN_RELATIONSHIPS.md) | Baseline 0.2.0 |
| Domain Events & Commands | [`domain/DOMAIN_EVENTS_AND_COMMANDS.md`](domain/DOMAIN_EVENTS_AND_COMMANDS.md) | Baseline 0.5.0; OpenAPI/JSON Schema not written |
| State Machine Backlog | [`domain/STATE_MACHINE_BACKLOG.md`](domain/STATE_MACHINE_BACKLOG.md) | Closed 0.2.0 against SM 0.14.4 |
| Checkout State Machines | [`domain/CHECKOUT_STATE_MACHINES.md`](domain/CHECKOUT_STATE_MACHINES.md) | Approved 0.14.4 |
| Design Consistency Review | [`domain/DESIGN_CONSISTENCY_REVIEW.md`](domain/DESIGN_CONSISTENCY_REVIEW.md) | 2026-12-30 |

### Database (`docs/database/`)

| Document | Path | Status |
|---|---|---|
| Database package index | [`database/README.md`](database/README.md) | Current v2.1.0; v2.0.0 historical |
| Database Design v2.1.0 | [`database/v2.1.0/DATABASE_DESIGN.md`](database/v2.1.0/DATABASE_DESIGN.md) | Baseline |
| Data Dictionary v2.1.0 | [`database/v2.1.0/DATA_DICTIONARY.md`](database/v2.1.0/DATA_DICTIONARY.md) | Baseline |
| Database Flows v2.1.0 | [`database/v2.1.0/DATABASE_FLOWS.md`](database/v2.1.0/DATABASE_FLOWS.md) | Baseline |
| Domain-to-Database Traceability | [`database/v2.1.0/DOMAIN_TO_DATABASE_TRACEABILITY.md`](database/v2.1.0/DOMAIN_TO_DATABASE_TRACEABILITY.md) | Baseline |
| ERD v2.1.0 | [`database/v2.1.0/ERD.md`](database/v2.1.0/ERD.md) | Baseline |
| Reference DDL v2.1.0 | [`database/v2.1.0/ddl/`](database/v2.1.0/ddl/) | 7 scripts, 55 tables after ADR-0013 |
| Historical Database v2.0.0 | [`database/DATABASE_DESIGN.md`](database/DATABASE_DESIGN.md) | Historical; do not copy to Flyway |

### API & Engineering (`docs/api/`, `docs/engineering/`)

| Document | Path | Status |
|---|---|---|
| API Guidelines & Error Catalog | `api/` | Planned |
| Implementation Plan | [`engineering/IMPLEMENTATION_PLAN.md`](engineering/IMPLEMENTATION_PLAN.md) | 0.2.0 Accepted; M1 = Keycloak + JWT + RBAC |
| Engineering Guides (Local Setup, Standards, Contributing) | `engineering/` | Planned |

### DevOps & Operations (`docs/devops/`)

| Document | Path | Status |
|---|---|---|
| DevOps Architecture | `devops/DEVOPS_ARCHITECTURE.md` | Planned |
| CI/CD Design | `devops/CI_CD_DESIGN.md` | Planned |
| Deployment Strategy | `devops/DEPLOYMENT_STRATEGY.md` | Planned |
| Network Design | `devops/NETWORK_DESIGN.md` | Planned |
| Security Policy | `devops/SECURITY_POLICY.md` | Planned |
| Backup & Restore | `devops/BACKUP_RESTORE.md` | Planned |
| Monitoring & Observability | `devops/MONITORING.md` | Planned |
| Disaster Recovery | `devops/DISASTER_RECOVERY.md` | Planned |
| Incident Runbooks | `devops/RUNBOOKS/` | Planned |
