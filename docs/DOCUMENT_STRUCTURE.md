# SeatFlow — Cấu trúc tài liệu dự án

Nguồn: tài liệu cấu trúc do chủ dự án cung cấp. Trạng thái bên dưới phản ánh những gì đã có trong repository, không phải kế hoạch đã hoàn thành.

## Giai đoạn 1 · Xác định sản phẩm

### 01 — Bối cảnh và đặc tả yêu cầu

| Tài liệu | Vị trí | Trạng thái |
|---|---|---|
| Project Context Document | [`product/PROJECT_CONTEXT.md`](product/PROJECT_CONTEXT.md) | Đã lưu (v1.0.0, Đề xuất) |
| Product Requirements Specification | [`product/PRS.md`](product/PRS.md) | Baseline v1.2.0 |
| Decision Log | [`product/DECISION_LOG.md`](product/DECISION_LOG.md) | 1.3.0; OD, checkout, COM-01, SM 0.14.4 và ADR-0013 đã chốt |

## Giai đoạn 2 · Phân tích nghiệp vụ

### 02 — Business Analysis

| Tài liệu | Trạng thái |
|---|---|
| Stakeholder Analysis | Chưa có |
| User Personas | Chưa có |
| Use Case Diagram | Đã review tại [`product/use-cases/README.md`](product/use-cases/README.md) |
| User Stories | Đã review tại [`product/user-stories/README.md`](product/user-stories/README.md) |
| Business Process Flows | Chưa có |
| Acceptance Criteria | PRS mục 8 và User Story Specification |

## Giai đoạn 3 · Thiết kế miền nghiệp vụ

### 03 — Domain Design

| Tài liệu | Trạng thái |
|---|---|
| Domain Model | Baseline tại [`domain/DOMAIN_MODEL.md`](domain/DOMAIN_MODEL.md) |
| Bounded Contexts | Có trong Domain Model |
| Aggregate Design | Baseline tại [`domain/AGGREGATE_CATALOG.md`](domain/AGGREGATE_CATALOG.md) |
| Domain Events & Commands | Baseline 0.5.0 tại [`domain/DOMAIN_EVENTS_AND_COMMANDS.md`](domain/DOMAIN_EVENTS_AND_COMMANDS.md) |
| State Machine Backlog | Đã đóng 0.2.0 tại [`domain/STATE_MACHINE_BACKLOG.md`](domain/STATE_MACHINE_BACKLOG.md) |
| Context Map | Baseline tại [`domain/DOMAIN_RELATIONSHIPS.md`](domain/DOMAIN_RELATIONSHIPS.md) |
| Checkout State Machine | Approved 0.14.4 tại [`domain/CHECKOUT_STATE_MACHINES.md`](domain/CHECKOUT_STATE_MACHINES.md) |
| Design Consistency Review | [`domain/DESIGN_CONSISTENCY_REVIEW.md`](domain/DESIGN_CONSISTENCY_REVIEW.md) |

## Giai đoạn 4 · Thiết kế kỹ thuật

### 04 — Technical Design

| Tài liệu | Vị trí | Trạng thái |
|---|---|---|
| System Architecture | `architecture/SYSTEM_ARCHITECTURE.md` | Chưa có |
| Database Design & ERD | [`database/v2.1.0/`](database/v2.1.0/README.md) | Baseline v2.1.0; v2.0.0 lịch sử |
| API Specification | `contracts/openapi/` | Chưa có |
| Event-Driven Architecture | `contracts/asyncapi/` | Chưa có |
| Security Design | [`architecture/adr/ADR-0013-keycloak-oidc-jwt-rbac.md`](architecture/adr/ADR-0013-keycloak-oidc-jwt-rbac.md) | Accepted: Keycloak, OIDC, JWT, RBAC |

## Giai đoạn 5 · Phát triển và vận hành

### 05 — Engineering & DevOps

| Tài liệu | Vị trí dự kiến | Trạng thái |
|---|---|---|
| Implementation Plan | [`engineering/IMPLEMENTATION_PLAN.md`](engineering/IMPLEMENTATION_PLAN.md) | 0.2.0 Accepted |
| Test Strategy | `docs/engineering/` | Chưa có |
| CI/CD Design | `docs/devops/CI_CD_DESIGN.md` | Chưa có |
| Deployment Architecture | `docs/devops/DEPLOYMENT_STRATEGY.md` | Chưa có |
| Monitoring & Observability | `docs/devops/MONITORING.md` | Chưa có |
| Backup & Recovery | `docs/devops/BACKUP_RESTORE.md` | Chưa có |
| Runbooks | `docs/devops/RUNBOOKS/` | Chưa có |

Tài liệu kiến trúc repository hiện có: [`architecture/PROJECT_REPOSITORY_BLUEPRINT.md`](architecture/PROJECT_REPOSITORY_BLUEPRINT.md).
