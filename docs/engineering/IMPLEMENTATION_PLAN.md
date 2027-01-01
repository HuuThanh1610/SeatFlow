# SeatFlow — Implementation Plan

| Thuộc tính | Giá trị |
|---|---|
| Phiên bản | 0.2.0 |
| Ngày | 2027-01-01 |
| Baseline | PRS v1.2.0, Decision Log 1.3.0, Domain 0.2.1, Checkout SM 0.14.4, Contract 0.5.0, Database v2.1.0, ADR-0013 |
| Trạng thái | Accepted. M1 dùng Keycloak, OIDC, JWT, Spring Security và RBAC |

CHK-01, CHK-02 và CHK-03 giữ nguyên. Triển khai bắt đầu từ M0.

## 1. Thứ tự xây dựng

Phụ thuộc đi từ dữ liệu nền đến checkout, rồi vé.

| Milestone | Service / thành phần | Phụ thuộc | Kết quả |
|---|---|---|---|
| M0 | Monorepo, Compose, PostgreSQL 7 DB, Kafka, Redis, Gateway skeleton | — | Local stack chạy được |
| M1 | Keycloak, Identity, Gateway JWT, RBAC | M0 | Đăng ký, đăng nhập OIDC, JWT, phân quyền role |
| M2 | Venue | M0 | Venue, layout version bất biến, ghế, cổng |
| M3 | Event | M1, M2 | Organizer, Event, Show, Tier, sale window, staff |
| M4 | Reservation inventory, Protection, Reconciliation, Cleanup | M3 | Giữ ghế, hết hạn `ACTIVE`, Mark/Resolve, cleanup từng ghế |
| M5 | Payment fake provider | M0 | Intent, Attempt, Authorize/Capture/Void/Refund, UNKNOWN, reconciliation, permit |
| M6 | Order + Checkout Saga | M4, M5 | Happy path, cancel, expire, điều phối Mark/Resolve, permit, compensation |
| M7 | Ticket | M6 | Phát vé từ `order.confirmed`, check-in |
| M8 | Hardening | M7 | Inbox/outbox recovery, race tests, demo |

Không xây Order trước Reservation và Payment. Ticket không tham gia điều phối checkout.

M4 xây chức năng phía Reservation. M6 xây Order Saga điều phối và gọi các chức năng đó.

## 2. Việc trong từng milestone

### M0 — Nền tảng

- Cấu trúc Maven multi-module theo blueprint.
- Flyway lấy schema từ `docs/database/v2.1.0/ddl/`, không lấy v2.0.0.
- Outbox publisher và inbox consumer dùng chung pattern.
- Correlation ID và `Idempotency-Key`.

### M1 — Identity, Keycloak, JWT, RBAC

Theo [ADR-0013](../architecture/adr/ADR-0013-keycloak-oidc-jwt-rbac.md).

- Keycloak trong Compose, realm `seatflow`, client PKCE, realm import.
- Đăng ký và đăng nhập trên Keycloak. Không nhận mật khẩu trên API SeatFlow, trừ client test Direct Access Grants.
- Identity lưu hồ sơ `users.id = sub`. Flyway `V002` bỏ mật khẩu, role local và refresh session.
- `GET /api/v1/identity/me` tạo hồ sơ nếu chưa có và trả role từ JWT.
- Admin gán/thu hồi realm role qua Identity, Identity gọi Keycloak Admin API.
- Gateway và mọi service xác minh JWT. Request không token vào API bảo vệ bị `401`.
- RBAC: `ATTENDEE` không gọi API Organizer. `ADMIN` mới gán role.
- `keycloak-js` thuộc milestone frontend. M1 kiểm tra bằng token Keycloak.

### M4 — Reservation

- Provision inventory và sale-control projection.
- Giữ ghế. `SELECT ... FOR UPDATE` theo thứ tự ghế.
- Không gọi service khác khi đang giữ khóa.
- Unique inventory `(show_id, venue_seat_id)`.
- Worker chỉ hết hạn Reservation `ACTIVE`.

| Thành phần | Công việc |
|---|---|
| Protection | Implement vòng đời `ACTIVE` → `CONFIRMED` / `RELEASED` |
| Reconciliation | Implement Mark, `CONTINUE_PROTECTED`, Resolve |
| Inventory cleanup | Cleanup từng ghế, hỗ trợ `PARTIAL` và manual recovery |
| Idempotency | Implement command idempotency và ownership guard |

### M5 — Payment

- Fake provider có kết quả `SUCCEEDED`, `FAILED`, `UNKNOWN`.
- Attempt lịch sử không bị ghi đè.
- Anomaly và corrective Attempt tách `workflow_type`.
- Cấp `CheckoutDecisionPermit` serialize với việc mở Anomaly trên cùng Payment Intent.

### M6 — Order Saga

- REST command, chờ Kafka event.
- Timeout không kết luận thất bại. Retry cùng key.
- `checkoutFinalization` và `cancellationRequested` serialize với việc tạo Payment command.
- Confirm, Release và Expire chỉ khi có `CheckoutDecisionPermit` hợp lệ.
- Order gọi các command Reservation đã có từ M4: Mark, `CONTINUE_PROTECTED`, Resolve, Confirm, Release, Expire, cleanup.

Luồng dùng permit:

1. Order đọc trạng thái Saga và version hiện tại.
2. Order yêu cầu Payment cấp `CheckoutDecisionPermit`.
3. Order mở một local transaction ngắn, kiểm tra lại version và các guard như `checkoutFinalization`, `cancellationRequested`.
4. Nếu điều kiện còn hợp lệ, commit finalization và Outbox command trong cùng transaction.
5. Nếu có optimistic locking conflict, đọc lại Saga và đánh giá lại quyết định.

Không giữ database transaction hoặc row lock của Order trong lúc gọi Payment Service qua REST.

Permit gắn với một quyết định cụ thể (`CONFIRM`, `RELEASE` hoặc `EXPIRE`), có idempotency và fencing/version theo State Machine. Permit của một quyết định không dùng cho quyết định khác.

### M7 — Ticket

- Inbox `order.confirmed`.
- Tạo toàn bộ vé của Order trong một transaction.
- Check-in: gọi Event/Venue trước, rồi transaction Ticket.
- Hai request check-in cùng một Ticket: chỉ một request thành công.

## 3. Integration test bắt buộc

| Nhóm | Ví dụ |
|---|---|
| Inventory | Hai request cùng ghế: một thắng. Ghế hết hạn được giữ lại |
| CHK-01 | Sau Authorize ghế vẫn `HELD`. Capture fail thì Void xong mới Release |
| CHK-02 | Cancel khi đang Pay: `CANCEL_PENDING`, ghế `HELD`. Capture sau hủy đi compensation |
| CHK-03 | Không phát vé trước `order.confirmed`. Phát vé lỗi không compensation |
| UNKNOWN | Mark, ghế giữ, Direction B tiếp tục Capture/Confirm, không gia hạn `expires_at` |
| Protection | `CONTINUE_PROTECTED` giữ Protection `ACTIVE`. Final Resolve cần `expectedReconciliationId` đúng |
| Permit / anomaly | Anomaly `OPEN` không cấp permit. Permit thắng trước thì finalization giữ nguyên |
| Cleanup | Compensation `PARTIAL` rồi `reservation.cleanup-completed` |
| Idempotency | Cùng key khác payload bị từ chối. Timeout retry không tạo Attempt mới |
| Auth | Request không JWT bị từ chối. Token sai issuer bị từ chối |
| RBAC | Attendee gọi API Organizer bị `403`. Admin gán role được, Attendee bị từ chối |
| Check-in đồng thời | Hai request check-in cùng một Ticket: chỉ một request thành công. Bắt buộc trước khi hoàn thiện M7 |

Dùng Testcontainers với PostgreSQL. Không dùng in-memory DB để chứng minh khóa ghế.

## 4. Demo scenario

1. Organizer tạo Venue, Event, Show, provision inventory, mở bán.
2. Attendee giữ 2 ghế, checkout, Authorize, Capture, nhận vé QR.
3. Check-in thành công một lần. Lần hai bị từ chối.
4. Hai Attendee tranh một ghế: một người thắng.
5. Payment `UNKNOWN` rồi đối soát thành công: ghế không bị hết hạn giải phóng, checkout hoàn tất.
6. Capture thành công nhưng mất ghế: Refund, Release, Order `COMPENSATED`, không phát vé.

## 5. Ngoài phạm vi milestone đầu

- Kubernetes, service mesh.
- OpenAPI, JSON Schema và contract test hoàn thiện theo từng milestone. Không đổi quyết định nghiệp vụ đã chốt.
- Topic sale-control chốt trước khi M4 consume Event.
- Hoàn tiền tự phục vụ sau Confirm: MVP manual review.

## 6. Điều kiện bắt đầu code

Chủ dự án đã chấp nhận plan này ngày 2026-12-30. M1 theo ADR-0013 được chốt ngày 2027-01-01.
