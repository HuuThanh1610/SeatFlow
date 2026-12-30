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
| Architecture Decision Records | [`architecture/adr/README.md`](architecture/adr/README.md) | Implemented (ADRs 0001–0011) |
| System Architecture | `architecture/SYSTEM_ARCHITECTURE.md` | Pending upload / Planned |

### Product (`docs/product/`)

| Document | Path | Status |
|---|---|---|
| Project Context | [`product/PROJECT_CONTEXT.md`](product/PROJECT_CONTEXT.md) | Uploaded (v1.0.0, Đề xuất) |
| Product Requirements Specification | [`product/PRS.md`](product/PRS.md) | Baseline v1.2.0 |
| Decision Log | [`product/DECISION_LOG.md`](product/DECISION_LOG.md) | OD-01 … OD-09, checkout, and COM-01 closed |
| Document structure | [`DOCUMENT_STRUCTURE.md`](DOCUMENT_STRUCTURE.md) | Uploaded |
| User Stories | [`product/user-stories/README.md`](product/user-stories/README.md) | Reviewed 0.1.0 |
| Use Cases | [`product/use-cases/README.md`](product/use-cases/README.md) | Reviewed 0.2.1 |

### Domain (`docs/domain/`)

| Document | Path | Status |
|---|---|---|
| Domain Model | [`domain/DOMAIN_MODEL.md`](domain/DOMAIN_MODEL.md) | Baseline 0.2.0 |
| Aggregate Catalog | [`domain/AGGREGATE_CATALOG.md`](domain/AGGREGATE_CATALOG.md) | Baseline 0.2.0 |
| Domain Relationships | [`domain/DOMAIN_RELATIONSHIPS.md`](domain/DOMAIN_RELATIONSHIPS.md) | Baseline 0.2.0 |
| Domain Events & Commands | [`domain/DOMAIN_EVENTS_AND_COMMANDS.md`](domain/DOMAIN_EVENTS_AND_COMMANDS.md) | Draft 0.4.0; API-01 direction accepted |
| State Machine Backlog | [`domain/STATE_MACHINE_BACKLOG.md`](domain/STATE_MACHINE_BACKLOG.md) | Open issues 0.1.0 |
| Checkout State Machines | [`domain/CHECKOUT_STATE_MACHINES.md`](domain/CHECKOUT_STATE_MACHINES.md) | Draft 0.14.4 |

### Database (`docs/database/`)

| Document | Path | Status |
|---|---|---|
| Database package index | [`database/README.md`](database/README.md) | Historical v2.0.0; v2.1.0 not written |
| Database Design | [`database/DATABASE_DESIGN.md`](database/DATABASE_DESIGN.md) | Uploaded |
| Data Dictionary | [`database/DATA_DICTIONARY.md`](database/DATA_DICTIONARY.md) | Uploaded |
| Database Flows | [`database/DATABASE_FLOWS.md`](database/DATABASE_FLOWS.md) | Uploaded |
| Requirement Traceability | [`database/REQUIREMENT_DATA_TRACEABILITY.md`](database/REQUIREMENT_DATA_TRACEABILITY.md) | Uploaded |
| Open Decisions | [`database/OPEN_DECISIONS.md`](database/OPEN_DECISIONS.md) | Uploaded |
| Entity-Relationship Diagrams | [`database/ERD.md`](database/ERD.md) | Uploaded |
| Reference DDL | [`database/ddl/`](database/ddl/) | Uploaded (7 scripts) |

### API & Engineering (`docs/api/`, `docs/engineering/`)

| Document | Path | Status |
|---|---|---|
| API Guidelines & Error Catalog | `api/` | Planned |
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
