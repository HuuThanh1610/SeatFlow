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
| Project Repository Blueprint | [`architecture/PROJECT_REPOSITORY_BLUEPRINT.md`](architecture/PROJECT_REPOSITORY_BLUEPRINT.md) | Implemented (v0.3) |
| Architecture Decision Records | [`architecture/adr/README.md`](architecture/adr/README.md) | Implemented (ADRs 0001–0005) |
| System Architecture | `architecture/SYSTEM_ARCHITECTURE.md` | Pending upload / Planned |

### Product (`docs/product/`)

| Document | Path | Status |
|---|---|---|
| Product Requirements Document | `product/PRD.md` | Pending upload / Planned |
| User Stories | `product/user-stories/` | Pending upload / Planned |
| Use Cases | `product/use-cases/` | Pending upload / Planned |

### Domain (`docs/domain/`)

| Document | Path | Status |
|---|---|---|
| Domain Model | `domain/DOMAIN_MODEL.md` | Pending upload / Planned |
| Aggregate Catalog | `domain/AGGREGATE_CATALOG.md` | Pending upload / Planned |
| Domain Relationships | `domain/DOMAIN_RELATIONSHIPS.md` | Pending upload / Planned |
| Domain Events & Commands | `domain/DOMAIN_EVENTS_AND_COMMANDS.md` | Pending upload / Planned |

### Database (`docs/database/`)

| Document | Path | Status |
|---|---|---|
| Database Design | `database/DATABASE_DESIGN.md` | Pending upload / Planned |
| Entity-Relationship Diagrams | `database/ERD.md` | Pending upload / Planned |
| Domain-to-Database Traceability | `database/DOMAIN_TO_DATABASE_TRACEABILITY.md` | Pending upload / Planned |
| Reference DDL | `database/ddl/` | Pending upload / Planned |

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
