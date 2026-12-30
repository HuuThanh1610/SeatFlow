# SeatFlow — Command / Event Contract Specification

| Thuộc tính | Giá trị |
|---|---|
| Phiên bản | 0.5.0 |
| Trạng thái | Baseline contract checkout cho MVP. OpenAPI và JSON Schema chưa viết |
| Phạm vi | Order Service, Reservation Service, Payment Service; Ticket nhận `order.confirmed` |
| Kiến trúc | REST Commands + Kafka Domain Events |
| Baseline | [`PRS.md`](../product/PRS.md) v1.2.0, [`DECISION_LOG.md`](../product/DECISION_LOG.md) 1.2.0, [`CHECKOUT_STATE_MACHINES.md`](CHECKOUT_STATE_MACHINES.md) 0.14.4, COM-01, CHK-01, CHK-02, CHK-03 |

Tài liệu này chuẩn hóa giao tiếp liên dịch vụ cho checkout. Payload dưới đây chuyển các quyết định đã chốt thành contract. Không thiết kế lại nghiệp vụ. Quy tắc CHK-01, CHK-02 và CHK-03 đã đóng.

---

## 1. Mục tiêu và phạm vi

| Service | Trách nhiệm |
|---|---|
| Order Service | Điều phối checkout workflow, quản lý Order và Saga |
| Reservation Service | Quản lý Reservation, Show Seat và quyền sở hữu ghế |
| Payment Service | Quản lý Payment Intent, Payment Attempt và giao dịch thanh toán |
| Ticket Service | Phát vé sau `order.confirmed` |

### 1.1. Nguyên tắc giao tiếp

1. REST API dùng để gửi command.
2. Kafka dùng để truyền kết quả và domain event.
3. HTTP response xác nhận tiếp nhận hoặc hoàn thành xử lý cục bộ. Nó không mặc định là trạng thái cuối của toàn bộ Saga.
4. Mỗi service chỉ ghi database do mình sở hữu.
5. Order Service là Saga Orchestrator.
6. Service dùng Transactional Outbox và Inbox.
7. Kafka là at-least-once. Consumer phải idempotent.
8. Không gọi REST sang service khác khi đang giữ PostgreSQL row lock.

### 1.2. Quyết định đã đóng

| Mã | Nội dung | Trạng thái |
|---|---|---|
| COM-01 | REST command + Kafka event | CLOSED |
| CHK-01 | Ghế sau Authorize và trước Capture vẫn `HELD`. Chỉ Capture thành công mới cho phép xác nhận ghế `BOOKED` | CLOSED |
| CHK-02 | Expire/Cancel cập nhật Reservation và Order riêng. Order điều phối, Reservation giải phóng ghế | CLOSED |
| CHK-03 | Ticket Service phát vé khi nhận `order.confirmed`. Event này chỉ phát sau `payment.captured` và `reservation.confirmed` | CLOSED |
| PAY-01 | Authorize rồi Capture. Void và Refund dùng cho hủy hoặc bù trừ | CLOSED |
| EVT-01 | Outbox/Inbox, at-least-once, idempotency | CLOSED |
| API-01 | Endpoint, envelope, topic | Technical direction accepted; OpenAPI và JSON Schema chưa viết |

---

## 2. Quy ước chung cho REST API

### 2.1. API conventions

| Thuộc tính | Quy ước |
|---|---|
| Internal API prefix | `/internal/v1` |
| Public API prefix | `/api/v1` |
| Content-Type | `application/json` |
| ID | UUID |
| Timestamp | ISO 8601 UTC |
| Currency | VND |
| Amount | Số nguyên BIGINT |
| Authentication | Service-to-service JWT hoặc cơ chế nội bộ tương đương |
| API version | v1 |

API `/internal` chỉ dành cho service đã xác thực.

### 2.2. Request headers

| Header | Bắt buộc | Mục đích |
|---|---|---|
| `Authorization` | Có | Xác thực service |
| `Content-Type` | Có | `application/json` |
| `Idempotency-Key` | Với command thay đổi dữ liệu | Chống thực hiện trùng |
| `X-Correlation-ID` | Có | Liên kết checkout workflow |
| `traceparent` | Khuyến nghị | Distributed tracing |

### 2.3. Idempotency rules

- Mỗi command có một `Idempotency-Key` ổn định.
- Scope idempotency là caller + command scope + key. Unique constraint trên scope này.
- Retry do timeout dùng lại key cũ.
- Cùng key và cùng fingerprint: trả lại kết quả đã ghi hoặc trạng thái operation hiện tại.
- Cùng key nhưng payload khác: `IDEMPOTENCY_KEY_REUSED`.
- Hai request cùng key đến đồng thời không được cùng thực hiện command. Request sau đọc record đã commit.
- Xác thực caller đứng trước khi so sánh payload và trước khi trả dữ liệu idempotency cũ.
- Không tạo Payment Attempt mới chỉ vì timeout.
- Idempotency key lưu bền vững trong database, không chỉ Redis.

### 2.4. HTTP status conventions

| HTTP status | Ý nghĩa |
|---|---|
| `200 OK` | Command đã hoàn thành trong service nhận request |
| `201 Created` | Đã tạo resource |
| `202 Accepted` | Command đã được tiếp nhận, xử lý bất đồng bộ |
| `400 Bad Request` | Payload không hợp lệ |
| `401 Unauthorized` | Chưa xác thực |
| `403 Forbidden` | Không đủ quyền |
| `404 Not Found` | Không tìm thấy resource |
| `409 Conflict` | Trạng thái resource không cho phép |
| `422 Unprocessable Entity` | Vi phạm nghiệp vụ |
| `429 Too Many Requests` | Vượt giới hạn |
| `500 Internal Server Error` | Lỗi nội bộ |
| `502 Bad Gateway` | Lỗi provider bên ngoài |
| `503 Service Unavailable` | Service tạm thời không sẵn sàng |
| `504 Gateway Timeout` | Timeout; kết quả nghiệp vụ có thể chưa xác định |

HTTP `504` không đồng nghĩa Payment thất bại. Phải truy vấn trạng thái hoặc reconciliation trước khi thử lại.

Status thành công theo từng API:

| API | HTTP |
|---|---|
| Tạo Reservation (public API) | `201 Created` |
| Start checkout, confirm, release, đánh dấu cần đối soát, resolve Reservation | `200 OK` |
| Tạo Payment Intent | `201 Created` |
| Authorize, capture, void, refund, corrective operation | `202 Accepted` |
| CheckoutDecisionPermit, Query | `200 OK` |

Response `202 Accepted` tối thiểu gồm:

```json
{
  "operationId": "operation-uuid",
  "paymentIntentId": "payment-uuid",
  "operation": "CAPTURE",
  "status": "PROCESSING",
  "acceptedAt": "2026-12-29T10:06:00Z"
}
```

### 2.5. Error response format

```json
{
  "type": "https://seatflow.dev/errors/reservation-conflict",
  "title": "Reservation Conflict",
  "status": 409,
  "code": "RESERVATION_NOT_ACTIVE",
  "detail": "Reservation cannot enter checkout in its current state.",
  "correlationId": "3e42d122-...",
  "retryable": false,
  "timestamp": "2026-12-29T10:00:00Z"
}
```

Order Service xử lý theo `code`, không theo câu chữ trong `detail`.

---

## 3. Command Contract: Order → Reservation

Reservation Service là nguồn thẩm quyền về Reservation status, Show Seat status, quyền sở hữu ghế, hạn giữ ghế và price snapshot.

Order Service không tự thay đổi các dữ liệu này.

### 3.1. Danh sách API

| Mã | HTTP | Endpoint | Mục đích |
|---|---|---|---|
| RSV-CMD-01 | GET | `/internal/v1/reservations/{reservationId}/checkout-quote` | Lấy snapshot trước checkout |
| RSV-CMD-02 | POST | `/internal/v1/reservations/{reservationId}/checkout` | Bắt đầu checkout |
| RSV-CMD-03 | POST | `/internal/v1/reservations/{reservationId}/confirm` | Xác nhận Reservation |
| RSV-CMD-04 | POST | `/internal/v1/reservations/{reservationId}/release` | Giải phóng ghế |
| RSV-CMD-06 | POST | `/internal/v1/reservations/{reservationId}/reconciliation-required` | Đánh dấu Reservation cần đối soát |
| RSV-CMD-07 | POST | `/internal/v1/reservations/{reservationId}/resolve-reconciliation` | Đóng reconciliation hoặc kết thúc protection |

MVP không có API Extend riêng. Gia hạn chỉ xảy ra trong RSV-CMD-02. Mã RSV-CMD-05 của API Extend đã bỏ và không dùng lại.

### 3.2. RSV-CMD-01 — Get Checkout Quote

API này chỉ đọc. Nó không khóa ghế và không bảo đảm Reservation còn hợp lệ ở command tiếp theo. RSV-CMD-02 phải kiểm tra lại.

Response `200 OK` gồm `reservationId`, `userId`, `showId`, `reservationStatus`, `holdExpiresAt`, `reservationVersion`, `currency`, `totalAmount` và `items` với `showSeatId`, `ticketTierId`, `seatLabel`, `unitPrice`.

| HTTP | Error code | Nguyên nhân |
|---|---|---|
| 404 | `RESERVATION_NOT_FOUND` | Không tồn tại |
| 409 | `RESERVATION_NOT_ACTIVE` | Không còn `ACTIVE` |
| 409 | `RESERVATION_HOLD_EXPIRED` | Hold đã hết hạn |
| 403 | `RESERVATION_OWNER_MISMATCH` | Không đúng chủ sở hữu |

### 3.3. RSV-CMD-02 — Start Checkout

Payload: `orderId`, `userId`, `expectedReservationVersion`, `requestedAt`, `correlationId`.

Hành vi:

1. Kiểm tra Reservation tồn tại, chủ sở hữu, version, hạn giữ và quyền sở hữu ghế.
2. Liên kết Reservation với `orderId` và lưu quan hệ này. Các command checkout sau đó kiểm tra `orderId` theo quan hệ đã lưu.
3. Chuyển Reservation `ACTIVE` sang `CHECKOUT_PENDING`.
4. Nếu chưa từng gia hạn, gia hạn tối đa 5 phút. Tổng thời gian giữ thông thường tối đa 15 phút.
5. Ghế vẫn `HELD`.
6. Commit và ghi outbox `reservation.checkout-started`.

Response `200 OK` trả `reservationStatus = CHECKOUT_PENDING`, `holdExpiresAt` sau khi gia hạn nếu có, và `extensionCount`. Event `reservation.checkout-started` mang cùng `holdExpiresAt` và `extensionCount`. Gửi lại cùng command không gia hạn thêm.

Order local tạo `PENDING_PAYMENT`. Không dùng trạng thái `CREATING`.

Cùng `orderId` gửi lại phải idempotent.

| HTTP | Error code | Nguyên nhân |
|---|---|---|
| 404 | `RESERVATION_NOT_FOUND` | Không tồn tại |
| 409 | `RESERVATION_NOT_ACTIVE` | Đã hết hạn, hủy hoặc xác nhận |
| 409 | `RESERVATION_HOLD_EXPIRED` | Hold đã hết hạn |
| 409 | `RESERVATION_VERSION_MISMATCH` | Version không khớp |
| 409 | `SEAT_OWNERSHIP_LOST` | Ghế không còn thuộc Reservation |
| 409 | `CHECKOUT_ALREADY_LINKED` | Đã liên kết Order khác |
| 422 | `CHECKOUT_NOT_ALLOWED` | Không đủ điều kiện mở bán |

### 3.4. RSV-CMD-03 — Confirm Reservation

Chỉ gửi sau khi Payment đã `CAPTURED`, Order đã commit `CONFIRM_COMMITTED`, và Order đã có `CheckoutDecisionPermit` cho `CONFIRM`. Chỉ dùng khi Protection chưa `ACTIVE`. Khi Protection đã `ACTIVE`, Order dùng RSV-CMD-07 với `resolution = CONFIRM`.

Payload: `orderId`, `paymentIntentId`, `paymentEventId`, `paymentStatus = CAPTURED`, `expectedReservationVersion`, `confirmedAt`.

Reservation Service không đọc database Payment. Nó dùng kết quả Order truyền qua command.

Thành công:

| Đối tượng | Trước | Sau |
|---|---|---|
| Reservation | `CHECKOUT_PENDING` | `CONFIRMED` |
| Show Seat | `HELD` | `BOOKED` |
| Payment | `CAPTURED` | `CAPTURED` |

Authorize thành công không được gọi command này.

Nếu ghế không còn thuộc Reservation sau khi Capture thành công, Order không phát `order.confirmed` và đi bù trừ hoàn tiền.

| HTTP | Error code | Nguyên nhân |
|---|---|---|
| 404 | `RESERVATION_NOT_FOUND` | Không tìm thấy |
| 409 | `RESERVATION_ALREADY_TERMINAL` | Reservation đã kết thúc |
| 409 | `RESERVATION_ORDER_MISMATCH` | Không khớp Order |
| 409 | `SEAT_OWNERSHIP_LOST` | Không còn sở hữu đủ ghế |
| 409 | `RESERVATION_VERSION_MISMATCH` | Version đã đổi |
| 409 | `RECONCILIATION_NOT_REQUIRED` | Confirm thường khi Protection đã `ACTIVE`. Dùng RSV-CMD-07 |
| 422 | `INVALID_PAYMENT_CONFIRMATION` | Thiếu hoặc sai payment reference |

### 3.5. RSV-CMD-04 — Release Reservation

Order chỉ gửi release khi Payment đã ở kết quả an toàn, không có Anomaly `OPEN`, và Order đã có `CheckoutDecisionPermit` khi quyết định Release. Outcome được phép: `NOT_STARTED`, `FAILED`, `VOIDED`, hoặc `REFUNDED` sau compensation/anomaly cleanup. Không gửi `CAPTURED` hoặc `UNKNOWN`. Release khi Reservation đã `CONFIRMED` bị từ chối.

`reason`:

- `USER_CANCELLED`
- `HOLD_EXPIRED`
- `PAYMENT_FAILED`
- `AUTHORIZATION_VOIDED`
- `CHECKOUT_ABORTED`

Mapping trạng thái đã chốt:

| Reason | Reservation | Order |
|---|---|---|
| `HOLD_EXPIRED` khi chưa thanh toán | `EXPIRED` | `EXPIRED` nếu Order đã tồn tại |
| `USER_CANCELLED` trước khi thanh toán | `CANCELLED` | `CANCELLED` |
| `PAYMENT_FAILED` hoặc `AUTHORIZATION_VOIDED` sau VOID an toàn | `RELEASED` | `PAYMENT_FAILED` |
| Hủy sau khi checkout đã bắt đầu | `RELEASED` | `CANCELLED` |
| Payment `UNKNOWN` hoặc VOID chưa xong | Không release | Giữ ghế |

Reservation Service khóa ghế theo thứ tự ID, kiểm tra `current_reservation_id`, chỉ giải phóng ghế còn thuộc Reservation đó, cập nhật trong một transaction, rồi ghi `reservation.released`.

| HTTP | Error code | Nguyên nhân |
|---|---|---|
| 404 | `RESERVATION_NOT_FOUND` | Không tồn tại |
| 409 | `RESERVATION_ALREADY_CONFIRMED` | Không giải phóng ghế đã bán |
| 409 | `RELEASE_BLOCKED_BY_PAYMENT_STATE` | Payment chưa an toàn |
| 409 | `SEAT_OWNERSHIP_CHANGED` | Quyền sở hữu đã đổi |
| 409 | `RESERVATION_VERSION_MISMATCH` | Version không khớp |
| 422 | `INVALID_RELEASE_REASON` | Lý do không hợp lệ |

### 3.6. RSV-CMD-06 — MarkReservationReconciliationRequired

Order gửi command này khi kết quả thanh toán chưa xác định và cần tiếp tục bảo vệ quyền giữ ghế. Payment không gọi trực tiếp Reservation.

Quy tắc đã xác nhận ngày 2026-12-30:

- RSV-CMD-02 đã lưu quan hệ giữa Reservation và `orderId`. Command này từ chối nếu `orderId` không khớp quan hệ đó.
- Reservation kiểm tra mọi Show Seat của Reservation vẫn thuộc Reservation đó trước khi chuyển trạng thái.
- Chỉ Order Service được gọi command này, qua xác thực service-to-service.
- `orderId` chỉ kiểm tra tính nhất quán của quan hệ. Nó không thay cho xác thực caller và không thay cho kiểm tra quyền sở hữu ghế.

```json
{
  "orderId": "order-uuid",
  "reason": "PAYMENT_OPERATION_UNKNOWN",
  "paymentIntentId": "payment-intent-uuid",
  "paymentAttemptId": "payment-attempt-uuid",
  "paymentOperation": "AUTHORIZE",
  "protectionId": "protection-uuid",
  "reconciliationId": "reconciliation-uuid",
  "correlationId": "correlation-uuid"
}
```

Order tạo `protectionId` ở lần Mark đầu tiên được chấp nhận. Order tạo `reconciliationId` khi Attempt lần đầu `UNKNOWN`. Mark đầu tiên bị từ chối không tạo Protection. Mark mới bị từ chối khi Protection cũ đang `ACTIVE` không đổi Protection.

`orderId` dùng để kiểm tra command đến từ đúng Order đã liên kết với Reservation.

Trước transaction, Reservation xác thực caller là Order Service.

Trong một transaction local:

1. Kiểm tra trạng thái Reservation, `orderId` khớp Order đã liên kết, và mọi Show Seat vẫn thuộc Reservation.
2. Chuyển Reservation sang `RECONCILIATION_REQUIRED`. Ghế vẫn `HELD`.
3. Ghi outbox `reservation.reconciliation-required`.

Reservation đã mất quyền sở hữu ghế thì không được khôi phục và không được chiếm lại ghế của Reservation khác. Gửi lại cùng command trả về kết quả cũ và không phát thêm event.

Response `200 OK`:

```json
{
  "reservationId": "reservation-uuid",
  "status": "RECONCILIATION_REQUIRED"
}
```

| HTTP | Error code | Nguyên nhân |
|---|---|---|
| 401 | — | Caller chưa xác thực |
| 403 | `SERVICE_NOT_ALLOWED` | Caller không phải Order Service |
| 404 | `RESERVATION_NOT_FOUND` | Không tồn tại |
| 409 | `RESERVATION_ALREADY_TERMINAL` | Reservation đã kết thúc |
| 409 | `RESERVATION_ORDER_MISMATCH` | Không khớp Order đã liên kết |
| 409 | `SEAT_OWNERSHIP_LOST` | Không còn sở hữu đủ ghế |
| 409 | `RECONCILIATION_ALREADY_PENDING` | Protection đang có reconciliation khác `PENDING` |
| 409 | `RECONCILIATION_ALREADY_RESOLVED` | `reconciliationId` đã `RESOLVED` |
| 409 | `PROTECTION_ALREADY_FINALIZED` | Protection đã kết thúc |

Order không gửi command này máy móc cho mọi `payment.operation-unknown`. Order quyết định theo operation và trạng thái workflow:

| Operation `UNKNOWN` | Cần đánh dấu Reservation? |
|---|---|
| `AUTHORIZE` | Có thể cần, để bảo vệ quyền giữ ghế |
| `CAPTURE` | Có thể cần, vì chưa biết đã thu tiền hay chưa |
| `VOID` | Có thể cần, nếu việc giải phóng ghế phụ thuộc kết quả Void |
| `REFUND` | Mặc định không. Đối soát giữa Payment và Order |

```mermaid
sequenceDiagram
    participant P as Payment
    participant O as Order
    participant R as Reservation

    P-->>O: payment.operation-unknown
    Note over O: Xác định operation và tác động đến ghế
    opt Cần bảo vệ quyền giữ ghế
        O->>R: MarkReservationReconciliationRequired
        R->>R: Kiểm tra trạng thái và quyền sở hữu
        R->>R: Cập nhật và ghi outbox trong một transaction
        R-->>O: 200 OK
        R-->>O: reservation.reconciliation-required
    end
    Note over O,P: Tiếp tục đối soát
```

`payment.reconciled` không trực tiếp đổi trạng thái Reservation: Order nhận event, rồi gửi command cho Reservation.

### 3.7. RSV-CMD-07 — ResolveReservationReconciliation

Chỉ Order Service được gọi. Reservation xử lý theo thứ tự: xác thực caller, idempotency, rồi validation.

Payload:

```json
{
  "orderId": "order-uuid",
  "resolution": "CONTINUE_PROTECTED",
  "protectionId": "protection-uuid",
  "reconciliationId": "reconciliation-uuid",
  "expectedReconciliationId": "reconciliation-uuid",
  "correlationId": "correlation-uuid"
}
```

| `resolution` | Ý nghĩa | `reconciliationId` | `expectedReconciliationId` |
|---|---|---|---|
| `CONTINUE_PROTECTED` | Đóng reconciliation hiện tại. Protection vẫn `ACTIVE`. Reservation vẫn `RECONCILIATION_REQUIRED` | Bắt buộc, phải là ID đang `PENDING` | Không dùng |
| `CONFIRM` | Kết thúc protection. Reservation `CONFIRMED`, ghế `BOOKED` | Không dùng | Bắt buộc nếu còn `PENDING`, phải khớp ID đó. Phải vắng mặt nếu không còn `PENDING` |
| `RELEASE` | Kết thúc protection. Reservation `RELEASED`. Chỉ ghế còn thuộc Reservation mới được giải phóng | Không dùng | Cùng quy tắc với `CONFIRM` |

Không có `RESUME_CHECKOUT`. Không có `EXPIRE` resolution.

Kết quả Release theo từng ghế: `RELEASED`, `ALREADY_AVAILABLE`, `OWNED_BY_OTHER`. `OWNED_BY_OTHER` được audit, không đổi ghế của Reservation khác. Release ngoài compensation là atomic. `PARTIAL` chỉ dùng cho cleanup compensation.

| HTTP | Error code | Nguyên nhân |
|---|---|---|
| 401 | — | Caller chưa xác thực |
| 403 | `SERVICE_NOT_ALLOWED` | Caller không phải Order Service |
| 404 | `RESERVATION_NOT_FOUND` | Không tồn tại |
| 409 | `RESERVATION_ORDER_MISMATCH` | Không khớp Order |
| 409 | `RECONCILIATION_NOT_REQUIRED` | Resolve khi chưa có Mark |
| 409 | `EXPECTED_RECONCILIATION_MISMATCH` | Thiếu, thừa hoặc sai `expectedReconciliationId` |
| 409 | `PROTECTION_ALREADY_FINALIZED` | Protection đã kết thúc, key mới |
| 409 | `IDEMPOTENCY_KEY_REUSED` | Cùng key, khác payload |
| 409 | `SEAT_OWNERSHIP_LOST` | Confirm khi mất ghế. Rollback toàn bộ |

Retry cùng key, cùng payload sau khi Protection đã kết thúc trả kết quả đã lưu.

---

## 4. Command Contract: Order → Payment

Order Service không tự đặt trạng thái Payment, không kết luận thành công khi chỉ nhận HTTP timeout, không tạo Capture mới khi Capture trước chưa có kết quả cuối, và không cập nhật database Payment.

### 4.1. Danh sách API

| Mã | HTTP | Endpoint | Mục đích |
|---|---|---|---|
| PAY-CMD-01 | POST | `/internal/v1/payment-intents` | Tạo Payment Intent |
| PAY-CMD-02 | POST | `/internal/v1/payment-intents/{id}/authorize` | Authorize |
| PAY-CMD-03 | POST | `/internal/v1/payment-intents/{id}/capture` | Capture |
| PAY-CMD-04 | POST | `/internal/v1/payment-intents/{id}/void` | Void |
| PAY-CMD-05 | POST | `/internal/v1/payment-intents/{id}/refund` | Refund bù trừ |
| PAY-CMD-06 | GET | `/internal/v1/payment-intents/{id}` | Tra cứu trạng thái |
| PAY-CMD-07 | POST | `/internal/v1/payment-intents/{id}/checkout-decision-permits` | Cấp `CheckoutDecisionPermit` |
| PAY-CMD-08 | POST | `/internal/v1/payment-intents/{id}/anomaly-remediations/{anomalyId}/operations` | Corrective Void hoặc Refund |

### 4.2. PAY-CMD-01 — Create Payment Intent

Một Order có một Payment Intent trong MVP. Amount lấy từ Order Item snapshot. Chỉ VND. Response `201 Created`, status `CREATED`.

| HTTP | Error code | Nguyên nhân |
|---|---|---|
| 409 | `PAYMENT_INTENT_ALREADY_EXISTS` | Đã tồn tại Intent |
| 422 | `INVALID_PAYMENT_AMOUNT` | Amount không hợp lệ |
| 422 | `UNSUPPORTED_CURRENCY` | Currency không hỗ trợ |

### 4.3. PAY-CMD-02 — Authorize Payment

Chỉ khi `checkoutFinalization = OPEN`, `cancellationRequested = false` và không có Anomaly `OPEN`. Response `202 Accepted`. Intent `CREATED` sang `PROCESSING`. Kết quả cuối đi qua Kafka.

- Thành công: Intent `AUTHORIZED`. Ghế vẫn `HELD`.
- Thất bại xác định: Attempt `FAILED`, Intent `FAILED`.
- Chưa xác định: Attempt `UNKNOWN`, Intent `REQUIRES_RECONCILIATION`.

Provider decline và provider timeout là kết quả Attempt, không nhất thiết là HTTP error.

### 4.4. PAY-CMD-03 — Capture Payment

Chỉ khi Intent đã `AUTHORIZED`, `checkoutFinalization = OPEN`, `cancellationRequested = false` và không có Anomaly `OPEN`. MVP full capture. Response `202 Accepted`. Intent sang `CAPTURE_PROCESSING`. Ghế vẫn `HELD` trong lúc Capture.

- Thành công: Intent `CAPTURED`. Order mới được gửi confirm Reservation.
- Thất bại xác định: phải VOID authorization trước khi giải phóng ghế.
- UNKNOWN: Intent `REQUIRES_RECONCILIATION`. Không giải phóng ghế.

Timeout Capture: không tạo Capture mới. Dùng GET Payment Intent và chờ event hoặc reconciliation.

### 4.5. PAY-CMD-04 — Void Authorization

Chỉ khi còn authorization chưa Capture, `checkoutFinalization = OPEN` và không có Anomaly `OPEN`. Được phép khi `cancellationRequested = true`. Response `202 Accepted`. Intent sang `VOID_PENDING`. Ghế chưa giải phóng cho đến khi `payment.voided`.

- Void thành công: Intent `VOIDED`.
- Void thất bại xác định: còn nghĩa vụ authorization; không giải phóng ghế.
- Void UNKNOWN: `REQUIRES_RECONCILIATION`.

### 4.6. PAY-CMD-05 — Refund Payment

Dùng cho bù trừ kỹ thuật, không mở hoàn tiền tự do cho Attendee. Chỉ khi đã `CAPTURED`, `checkoutFinalization = COMPENSATION_COMMITTED` và không có Anomaly `OPEN`. Không gửi Refund checkout nếu Intent đã `REFUNDED` sau corrective Refund. MVP full refund. Mỗi `compensationId` xử lý một lần. Response `202 Accepted`. Intent sang `REFUND_PENDING`. Corrective Refund thuộc PAY-CMD-08.

### 4.7. PAY-CMD-06 — Get Payment Intent

Read API cho recovery, reconciliation và vận hành. Không thay thế event processing. GET không đủ để Order commit Confirm, Release hoặc Expire.

Authorize, Capture, Void và Refund checkout thông thường bị từ chối bằng `PAYMENT_INTENT_ANOMALY_OPEN` khi Intent có Anomaly `OPEN`. Kết quả này không tạo Attempt `FAILED`.

### 4.8. PAY-CMD-07 — CheckoutDecisionPermit

Order gọi command này trước khi commit Confirm, Release hoặc Expire.

Payload: `orderId`, `decision` (`CONFIRM`, `RELEASE`, `EXPIRE`), `expectedIntentVersion`, `correlationId`.

Payment kiểm tra Intent, Anomaly và trạng thái tài chính dưới cùng cơ chế đồng bộ trên Payment Intent. Cấp permit và mở Anomaly serialize trên Intent đó.

Response `200 OK`: `permitId`, `decision`, `intentVersion`, `expiresAt`.

Retry cùng `Idempotency-Key` trả permit đã cấp.

| HTTP | Error code | Nguyên nhân |
|---|---|---|
| 409 | `PAYMENT_INTENT_ANOMALY_OPEN` | Anomaly đang `OPEN` |
| 409 | `CHECKOUT_DECISION_PERMIT_DENIED` | Trạng thái tài chính chưa xác minh hoặc không cho phép quyết định đó |
| 409 | `IDEMPOTENCY_KEY_REUSED` | Cùng key, khác payload |

### 4.9. PAY-CMD-08 — Corrective operation

Chỉ Payment Service nội bộ hoặc quy trình vận hành được ủy quyền gọi. Không đi qua Checkout Saga Outbox. Payload: `anomalyId`, `operation` (`VOID` hoặc `REFUND`), `correlationId`. Attempt mới gắn `anomalyId` và `workflowType = ANOMALY_REMEDIATION`. Có idempotency riêng.

Không tạo corrective Attempt mới khi Attempt trước còn `UNKNOWN`.

---

## 5. Kafka Event Contract

### 5.1. Common Event Envelope

```json
{
  "eventId": "event-uuid",
  "eventType": "payment.captured",
  "schemaVersion": "1.0.0",
  "producer": "payment-service",
  "aggregateType": "PaymentIntent",
  "aggregateId": "payment-uuid",
  "aggregateVersion": 4,
  "occurredAt": "2026-12-29T10:06:30Z",
  "correlationId": "3e42d122-...",
  "causationId": "previous-event-uuid",
  "payload": {}
}
```

Quy ước:

- `eventId` là khóa chống trùng. Publish lại từ outbox phải giữ nguyên `eventId`.
- `schemaVersion` là version của schema, dạng semantic version. Thay đổi không tương thích phải tăng major.
- `aggregateVersion` là version của aggregate. Consumer dùng nó để phát hiện event cũ hoặc sai thứ tự.
- `producer` xác định service phát event. Không thêm `eventSource`.
- `correlationId` giữ nguyên trong cả checkout. `causationId` là ID của command hoặc event trực tiếp gây ra event này.
- `traceparent` nằm trong Kafka headers, không nằm trong envelope.
- Kafka key theo bảng topic ở mục 10. Thứ tự chỉ được bảo đảm trong một partition, không có thứ tự toàn cục giữa các topic.

### 5.2. Reservation Events

| Event | Ý nghĩa |
|---|---|
| `reservation.checkout-started` | Checkout được chấp nhận. Có `holdExpiresAt` và `extensionCount` |
| `reservation.confirmed` | Reservation đã xác nhận, ghế `BOOKED` |
| `reservation.released` | Ghế đã được giải phóng |
| `reservation.hold-deadline-reached` | Đã đến hạn hold. Ghế chưa chắc đã được giải phóng |
| `reservation.reconciliation-required` | Reservation đã chuyển `RECONCILIATION_REQUIRED`, ghế vẫn `HELD` |
| `reservation.reconciliation-resolved` | Reconciliation đã `RESOLVED`. Protection có thể vẫn `ACTIVE` |
| `reservation.cleanup-completed` | Cleanup compensation chuyển `PARTIAL` sang `COMPLETED` |

`reservation.released.terminalReservationStatus` là `EXPIRED`, `CANCELLED` hoặc `RELEASED` theo CHK-02.

Khi nhận `reservation.hold-deadline-reached` cho Reservation `CHECKOUT_PENDING`, Order phải đánh giá Payment trước khi gửi release.

Consumer Reservation events: Order Service. Payload tối thiểu:

| Event | Payload chính |
|---|---|
| `reservation.reconciliation-required` | `reservationId`, `orderId`, `protectionId`, `reconciliationId` |
| `reservation.reconciliation-resolved` | `reservationId`, `orderId`, `protectionId`, `reconciliationId`, `resolution` |
| `reservation.cleanup-completed` | `reservationId`, `orderId`, `reservationReleaseStatus = COMPLETED` |

### 5.3. Payment Events

| Event | Ý nghĩa |
|---|---|
| `payment.intent-created` | Intent được tạo |
| `payment.authorized` | Authorize thành công. Không phải Capture |
| `payment.captured` | Capture thành công |
| `payment.operation-failed` | Một operation thất bại xác định |
| `payment.operation-unknown` | Chưa biết kết quả. Không phải failed |
| `payment.voided` | Authorization đã hủy |
| `payment.refunded` | Đã hoàn tiền |
| `payment.reconciled` | UNKNOWN đã được làm rõ |
| `payment.anomaly-opened` | Anomaly `OPEN`. Payload có `anomalyId`, `paymentIntentId`, `paymentAttemptId` |
| `payment.anomaly-resolved` | Anomaly `RESOLVED`. Order chỉ đóng gate khi `anomalyId` khớp `activePaymentAnomalyId` |
| `payment.corrective-operation-completed` | Corrective Attempt có kết quả cuối. `workflowType = ANOMALY_REMEDIATION` |

Capture thất bại: kiểm tra authorization còn tồn tại và VOID nếu cần.

`payment.operation-unknown`: Order không đánh dấu Payment thất bại và không gửi release. Order xét operation để quyết định có gửi RSV-CMD-06 hay không.

`payment.voided` chỉ dùng để đi tiếp khi không còn Capture `UNKNOWN`.

Consumer Payment events: Order Service. Payload tối thiểu của anomaly:

| Event | Payload chính |
|---|---|
| `payment.anomaly-opened` | `anomalyId`, `paymentIntentId`, `paymentAttemptId` |
| `payment.anomaly-resolved` | `anomalyId`, `paymentIntentId` |
| `payment.corrective-operation-completed` | `anomalyId`, `paymentIntentId`, `paymentAttemptId`, `workflowType = ANOMALY_REMEDIATION`, `operation`, `result` |

---

## 6. Order và Ticket Events

| Event | Producer | Consumer | Ý nghĩa |
|---|---|---|---|
| `order.confirmed` | Order | Ticket | Order đủ điều kiện phát vé |
| `order.cancelled` | Order | Consumer theo dõi | Order bị hủy |
| `order.expired` | Order | Consumer theo dõi | Order hết hạn |
| `order.compensation-required` | Order | Payment / vận hành | Cần bù trừ |
| `order.compensated` | Order | Consumer downstream | Bù trừ xong |
| `tickets.issued` | Ticket | Order | Vé đã phát hành xong |
| `tickets.issuance-failed` | Ticket | Order | Phát vé thất bại cuối cùng, sau khi hết retry |

### 6.1. `order.confirmed`

Điều kiện đã chốt:

1. Payment đã `CAPTURED`.
2. Reservation đã `CONFIRMED` và ghế `BOOKED`.
3. Order ghi nhận cả hai kết quả.
4. Order chuyển `CONFIRMED`.
5. `order.confirmed` ghi outbox cùng transaction với cập nhật Order.

Ticket Service chỉ dựa vào `order.confirmed`. Không cần Admin duyệt và không gọi lại Payment hoặc Reservation. Payload gồm `orderId`, `reservationId`, `paymentIntentId`, `items` với `orderItemId`, `showId`, `showSeatId`, `ticketTierId`, `seatLabel`, `unitPrice`.

Ticket tạo toàn bộ vé của Order trong một transaction, rồi phát `tickets.issued`. Order theo dõi phát hành bằng `PENDING`, `ISSUED`, `FAILED`.

### 6.2. `tickets.issuance-failed`

- Phạm vi là một lần phát hành theo Order, không phải từng vé.
- Chỉ phát khi thất bại cuối cùng theo retry policy. Lỗi tạm thời còn được retry thì không phát.
- Phát vé là all-or-nothing, nên `issuedCount = 0`.
- Order vẫn `CONFIRMED`. Chỉ trạng thái phát hành chuyển sang `FAILED`.

Payload:

```json
{
  "issuanceId": "issuance-uuid",
  "orderId": "order-uuid",
  "issuanceStatus": "FAILED",
  "failureCode": "TICKET_ISSUANCE_FAILED",
  "failureMessage": "Unable to complete ticket issuance",
  "retryable": false,
  "attemptNumber": 3,
  "failedAt": "2026-12-29T10:05:00Z",
  "itemsCount": 2,
  "issuedCount": 0
}
```

`retryable = false` nghĩa là hệ thống không tự thử lại. `failureMessage` không chứa stack trace hoặc dữ liệu nhạy cảm.

---

## 7. Trạng thái checkout đã chốt

| Bước | Trigger | Reservation | Show Seat | Order | Payment |
|---|---|---|---|---|---|
| 1 | Tạo Reservation | `ACTIVE` | `HELD` | Chưa có | Chưa có |
| 2 | Start checkout | `CHECKOUT_PENDING` | `HELD` | `PENDING_PAYMENT` | Chưa có |
| 3 | Create Payment Intent | Không đổi | Không đổi | `PENDING_PAYMENT` | `CREATED` |
| 4 | Authorize request | Không đổi | Không đổi | `PAYMENT_PROCESSING` | `PROCESSING` |
| 5A | Authorize thành công | Không đổi | `HELD` | `PAYMENT_PROCESSING` | `AUTHORIZED` |
| 5B | Authorize thất bại xác định | `RELEASED` sau khi an toàn | `AVAILABLE` sau release | `PAYMENT_FAILED` | `FAILED` |
| 5C | Authorize UNKNOWN | `RECONCILIATION_REQUIRED` | `HELD` | `PAYMENT_RECONCILIATION_REQUIRED` | `REQUIRES_RECONCILIATION` |
| 6 | Capture request | Không đổi | `HELD` | `PAYMENT_PROCESSING` | `CAPTURE_PROCESSING` |
| 7A | Capture thành công | Chờ confirm | `HELD` cho đến confirm | Chờ `reservation.confirmed` | `CAPTURED` |
| 7B | Capture thất bại xác định | Chờ VOID | `HELD` cho đến VOID xong | Chờ xử lý | Authorization còn hiệu lực |
| 7C | Capture UNKNOWN | `RECONCILIATION_REQUIRED` | `HELD` | `PAYMENT_RECONCILIATION_REQUIRED` | `REQUIRES_RECONCILIATION` |
| 8 | Reservation confirm | `CONFIRMED` | `BOOKED` | Chờ nhận event | `CAPTURED` |
| 9 | Đủ hai kết quả | `CONFIRMED` | `BOOKED` | `CONFIRMED` | `CAPTURED` |
| 10 | Publish `order.confirmed` | Không đổi | Không đổi | `CONFIRMED` | `CAPTURED` |

Ở bước 5C và 7C, Reservation chuyển trạng thái qua RSV-CMD-06, không tự chuyển theo event của Payment.

Hủy khi Authorize hoặc Capture đang xử lý: Order `CANCEL_PENDING`, ghế vẫn `HELD`.

---

## 8. Lỗi và cách xử lý

Reservation hết hạn, mất quyền ghế, hoặc version lệch: Order không tiếp tục Capture.

Capture thành công: Order gửi confirm Reservation.

Capture từ chối: Order VOID nếu authorization còn hiệu lực.

VOID thành công: Order mới được gửi release.

VOID timeout hoặc UNKNOWN: không release tự động.

Đã Capture nhưng không confirm được ghế: Order `COMPENSATING` và Refund.

Hủy sau khi Saga đã commit `CONFIRM_COMMITTED`, `RELEASE_COMMITTED`, `EXPIRE_COMMITTED` hoặc `COMPENSATION_COMMITTED`: `409 CANCEL_REJECTED_FINALIZATION_COMMITTED`.

Payment command thông thường khi Anomaly `OPEN`: `409 PAYMENT_INTENT_ANOMALY_OPEN`. Không phải Attempt `FAILED`.

Event trùng: Inbox bỏ qua sau khi đã xử lý.

---

## 9. Trình tự Saga

1. Client tạo Order.
2. Order lấy checkout quote.
3. Order tạo Order local, rồi gửi start checkout.
4. Reservation chuyển `CHECKOUT_PENDING` và phát `reservation.checkout-started`.
5. Order tạo Payment Intent, gửi Authorize, chờ `payment.authorized`.
6. Order gửi Capture, chờ `payment.captured`.
7. Order xin `CheckoutDecisionPermit`, commit `CONFIRM_COMMITTED`, rồi gửi confirm Reservation, chờ `reservation.confirmed`.
8. Order chuyển `CONFIRMED` và phát `order.confirmed`.
9. Ticket phát vé và phát `tickets.issued`, hoặc `tickets.issuance-failed` nếu thất bại cuối cùng.

Trong các sơ đồ dưới đây, mũi tên liền là REST command và mũi tên đứt là event qua Kafka. Response HTTP được lược bỏ.

### 9.1. Luồng thành công

```mermaid
sequenceDiagram
    actor C as Attendee
    participant O as Order
    participant R as Reservation
    participant P as Payment
    participant T as Ticket

    C->>O: Tạo Order
    O->>R: Get checkout quote
    O->>O: Tạo Order PENDING_PAYMENT
    O->>R: Start checkout
    R-->>O: reservation.checkout-started
    Note over R: CHECKOUT_PENDING, ghế HELD
    O->>P: Create Payment Intent
    O->>P: Authorize
    P-->>O: payment.authorized
    Note over R: Ghế vẫn HELD
    O->>P: Capture
    P-->>O: payment.captured
    O->>P: CheckoutDecisionPermit CONFIRM
    O->>R: Confirm
    R-->>O: reservation.confirmed
    Note over R: CONFIRMED, ghế BOOKED
    O->>O: Order CONFIRMED
    O-->>T: order.confirmed
    alt Phát vé thành công
        T-->>O: tickets.issued
    else Thất bại sau khi hết retry
        T-->>O: tickets.issuance-failed
        Note over O: Order vẫn CONFIRMED, phát vé FAILED
    end
```

### 9.2. Capture thất bại xác định

```mermaid
sequenceDiagram
    participant O as Order
    participant R as Reservation
    participant P as Payment

    O->>P: Capture
    P-->>O: payment.operation-failed
    Note over R: Ghế vẫn HELD
    O->>P: Void
    alt VOID thành công
        P-->>O: payment.voided
        O->>R: Release, reason AUTHORIZATION_VOIDED
        R-->>O: reservation.released
        Note over R: RELEASED, ghế AVAILABLE
        O->>O: Order PAYMENT_FAILED
    else VOID thất bại hoặc UNKNOWN
        P-->>O: payment.operation-failed hoặc payment.operation-unknown
        Note over O,R: Không release, chờ xử lý hoặc đối soát
    end
```

### 9.3. Capture `UNKNOWN`

```mermaid
sequenceDiagram
    participant O as Order
    participant R as Reservation
    participant P as Payment

    O->>P: Capture
    P-->>O: payment.operation-unknown
    O->>O: PAYMENT_RECONCILIATION_REQUIRED
    O->>R: MarkReservationReconciliationRequired
    R-->>O: reservation.reconciliation-required
    Note over R: RECONCILIATION_REQUIRED, ghế HELD
    Note over O,P: Không release, không tạo Capture mới
    P->>P: Đối soát với nhà cung cấp
    P-->>O: payment.reconciled
    alt Đã CAPTURED
        O->>P: CheckoutDecisionPermit CONFIRM
        O->>R: Resolve CONFIRM, kèm expectedReconciliationId nếu còn PENDING
        alt Xác nhận được ghế
            R-->>O: reservation.confirmed
            O->>O: Order CONFIRMED
        else Không xác nhận được ghế
            O->>O: Order COMPENSATING
            O->>P: Refund
            P-->>O: payment.refunded
            O->>R: Release hoặc Resolve RELEASE
            O->>O: Order COMPENSATED sau khi Reservation xác nhận giải phóng ghế
        end
    else Chưa Capture
        Note over O,P: Xử lý như Capture thất bại ở mục 9.2
    end
```

REST timeout: Order không mặc định command chưa chạy. Kiểm tra idempotency key, Saga, hoặc read API trước khi gửi command khác.

---

## 10. Kafka topic và consumer

Bốn topic cho checkout trong MVP, thuộc API-01:

| Topic | Producer | Consumer | Key |
|---|---|---|---|
| `seatflow.reservation.events` | Reservation | Order | `reservationId` |
| `seatflow.payment.events` | Payment | Order | `paymentIntentId` |
| `seatflow.order.events` | Order | Ticket | `orderId` |
| `seatflow.ticket.events` | Ticket | Order | `orderId` |

Topic cho sale-control event và kết quả provision chưa chốt. Hai luồng này nằm ngoài checkout; xem [ADR-0012](../architecture/adr/ADR-0012-event-driven-provisioning-snapshot.md).

Inbox unique theo `event_id`. Trong cùng transaction: ghi Inbox, cập nhật aggregate hoặc Saga, ghi Outbox nếu cần, rồi commit.

Outbox publish sau khi Kafka xác nhận. Consumer bắt buộc idempotent.

Schema không hợp lệ đi DLQ. Không retry vô hạn mà không giám sát.

---

## 11. Mapping command → event

| Command | Event thành công |
|---|---|
| Start Checkout | `reservation.checkout-started` |
| Confirm Reservation | `reservation.confirmed` |
| Release Reservation | `reservation.released` |
| MarkReservationReconciliationRequired | `reservation.reconciliation-required` |
| ResolveReservationReconciliation | `reservation.reconciliation-resolved` hoặc `reservation.confirmed` / `reservation.released` |
| Create Payment Intent | `payment.intent-created` |
| Authorize | `payment.authorized` |
| Capture | `payment.captured` |
| Void | `payment.voided` |
| Refund | `payment.refunded` |
| Reconcile | `payment.reconciled` |
| CheckoutDecisionPermit | Không phát event nghiệp vụ. Permit được lưu tại Payment |
| Corrective operation | `payment.corrective-operation-completed` |
| Confirm Order | `order.confirmed` |
| Issue tickets | `tickets.issued` |

Event failed hoặc unknown phát theo kết quả thực tế, không theo HTTP 200 hay 202.

---

## 12. Nguyên tắc giữ nguyên

- `payment.authorized` không đồng nghĩa `payment.captured`.
- `payment.operation-unknown` không đồng nghĩa `payment.operation-failed`.
- `reservation.hold-deadline-reached` không đồng nghĩa `reservation.released`.
- HTTP `202 Accepted` không đồng nghĩa nghiệp vụ đã hoàn tất.
- Không phát `order.confirmed` trước khi có đủ `payment.captured` và `reservation.confirmed`.
- Không gọi API nội bộ hoặc kiểm tra Payment trong transaction đang giữ khóa ghế.
- GET Payment Intent không đủ để commit Confirm, Release hoặc Expire. Cần `CheckoutDecisionPermit`.
- `PAYMENT_INTENT_ANOMALY_OPEN` không phải Payment Attempt `FAILED`.
- Event `workflowType = ANOMALY_REMEDIATION` không điều khiển Payment Attempt của Checkout Saga.

## 13. Definition of Done

- [x] CHK-01, CHK-02, CHK-03 đã đóng và được ánh xạ vào contract
- [x] API-01 endpoint, envelope và topic được review về hướng kỹ thuật
- [x] Transition của RSV-CMD-06, RSV-CMD-07, anomaly và permit đã chốt theo State Machine 0.14.4
- [ ] Topic cho sale control và kết quả provision được chốt
- [ ] OpenAPI và JSON Schema được viết
- [ ] Có contract test cho REST và Kafka
