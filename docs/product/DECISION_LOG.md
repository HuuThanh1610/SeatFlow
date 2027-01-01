# SeatFlow — Decision Log

| Thuộc tính | Giá trị |
|---|---|
| Phiên bản | 1.3.0 |
| Ngày chốt | 2027-01-01 |
| Trạng thái | CLOSED — DECIDED cho phạm vi MVP. Auth theo ADR-0013 |
| Tài liệu đi kèm | [`PRS.md`](PRS.md) v1.2.0, [`CHECKOUT_STATE_MACHINES.md`](../domain/CHECKOUT_STATE_MACHINES.md) 0.14.4 |

Baseline này thay thế Database Design v2.0.0 ở mọi điểm đang mâu thuẫn. Database Design v2.1.0 nằm tại [`docs/database/v2.1.0/`](../database/v2.1.0/README.md). DDL v2.0.0 giữ lại làm lịch sử.

## 1. Mô hình trạng thái

`ACTIVE` là trạng thái của Reservation. `HELD` là trạng thái của Show Seat. Hai trạng thái không thay thế nhau.

### Reservation

| Trạng thái | Ý nghĩa |
|---|---|
| `ACTIVE` | Reservation đang giữ ghế hợp lệ |
| `CHECKOUT_PENDING` | Checkout đã bắt đầu, đang xử lý thanh toán |
| `RECONCILIATION_REQUIRED` | Kết quả thanh toán chưa xác định, cần đối soát |
| `CONFIRMED` | Reservation đã được xác nhận |
| `EXPIRED` | Reservation hết hạn và ghế được giải phóng |
| `CANCELLED` | Reservation bị hủy |

Một Reservation có nhiều Reservation Item. Mọi ghế trong cùng Reservation được giữ hoặc giải phóng theo nguyên tắc toàn bộ hoặc không ghế nào.

### Show Seat

| Trạng thái | Ý nghĩa |
|---|---|
| `AVAILABLE` | Có thể được đặt |
| `HELD` | Đang được một Reservation giữ |
| `BOOKED` | Đã được đặt thành công |
| `BLOCKED` | Không được phép bán |

### Order

Không dùng `PENDING` và `FAILED` chung chung.

| Trạng thái | Ý nghĩa |
|---|---|
| `PENDING_PAYMENT` | Order chờ thanh toán |
| `PAYMENT_PROCESSING` | Đang xử lý thanh toán |
| `CONFIRMED` | Order đã được xác nhận |
| `PAYMENT_FAILED` | Thanh toán thất bại xác định |
| `EXPIRED` | Order hết hạn trước khi thanh toán hoàn tất |
| `CANCELLED` | Order bị hủy |
| `COMPENSATING` | Đang thực hiện hành động bù trừ |
| `COMPENSATED` | Đã hoàn tất hành động bù trừ |

`COMPENSATING` chỉ dùng khi đã có tác động tài chính hoặc nghiệp vụ cần bù trừ. Ví dụ: đã thu tiền nhưng không xác nhận được ghế, nên phải hoàn tiền.

### Payment Intent

MVP dùng hai bước Authorize → Capture.

| Trạng thái | Ý nghĩa |
|---|---|
| `CREATED` | Được tạo |
| `PROCESSING` | Đang xử lý authorize |
| `AUTHORIZED` | Nhà cung cấp đã cấp phép thanh toán |
| `CAPTURE_PROCESSING` | Đang thực hiện capture |
| `CAPTURED` | Đã thu tiền thành công |
| `FAILED` | Thất bại xác định |
| `CANCELLED` | Bị hủy trước khi hoàn tất |
| `VOID_PENDING` | Đang yêu cầu hủy authorization |
| `VOIDED` | Authorization đã được hủy |
| `REQUIRES_RECONCILIATION` | Cần đối soát |
| `REFUND_PENDING` | Đang hoàn tiền |
| `REFUNDED` | Đã hoàn tiền |

### Payment Attempt

| Trạng thái | Ý nghĩa |
|---|---|
| `CREATED` | Đã tạo lần thử |
| `PROCESSING` | Đang xử lý |
| `SUCCEEDED` | Thành công |
| `FAILED` | Thất bại xác định |
| `UNKNOWN` | Chưa xác định được kết quả |
| `CANCELLED` | Bị hủy |

Thao tác được hỗ trợ: `AUTHORIZE`, `CAPTURE`, `VOID`, `REFUND`.

`UNKNOWN` là kết quả của Payment Attempt. `REQUIRES_RECONCILIATION` là trạng thái của Payment Intent. `UNKNOWN` không được coi là `FAILED`.

## 2. Giữ ghế và thanh toán

| Quy định | Giá trị |
|---|---|
| Thời gian giữ ghế ban đầu | 10 phút |
| Gia hạn | Tối đa 1 lần |
| Thời gian gia hạn | 5 phút |
| Tổng thời gian giữ thông thường | Tối đa 15 phút |
| Payment `UNKNOWN` | Không tự động giải phóng ghế |
| Điều kiện giải phóng | Có kết quả thanh toán cuối cùng và xác nhận không còn nghĩa vụ thanh toán chưa xử lý |

1. Reservation ban đầu giữ ghế 10 phút.
2. Nếu checkout bắt đầu khi Reservation còn hiệu lực, hệ thống cho phép gia hạn một lần tối đa 5 phút.
3. Khi kết quả thanh toán chưa xác định, Reservation chuyển sang `RECONCILIATION_REQUIRED`.
4. Trong trạng thái này, ghế vẫn thuộc Reservation hiện tại. Expiry worker không giải phóng ghế chỉ vì thời gian đã trôi qua.
5. Chỉ giải phóng sau kết quả cuối cùng, ví dụ thanh toán thất bại hoặc authorization đã void thành công.
6. Nếu tiền đã capture nhưng Reservation không còn sở hữu ghế, Order vào `COMPENSATING` và hoàn tiền. Không phát vé cho Order đó.
7. Mọi thao tác giải phóng kiểm tra `current_reservation_id` và trạng thái hiện tại của Show Seat.

## 3. Quyết định OD-01 đến OD-09

| Mã | Quyết định | Trạng thái |
|---|---|---|
| OD-01 | Tối đa 4 vé trên mỗi Order | CLOSED — DECIDED |
| OD-02 | Mỗi Ticket Tier có `max_per_order` từ 1 đến 4. Giới hạn thực tế là giá trị nhỏ hơn giữa giới hạn Order và giới hạn Tier | CLOSED — DECIDED |
| OD-03 | Event và Show có vòng đời xuất bản riêng. Publish Event không mở bán mọi Show | CLOSED — DECIDED |
| OD-04 | `show_sale_controls` là projection có version tăng dần. Reservation từ chối version cũ | CLOSED — DECIDED |
| OD-05 | Check-in mở trước giờ bắt đầu Show 2 giờ và đóng sau giờ kết thúc Show 30 phút. MVP không cho tùy chỉnh | CLOSED — DECIDED |
| OD-06 | Được thay thế Ticket `VOIDED` nếu chưa từng `USED`. Ticket đã check-in không được thay thế. Chỉ Admin hoặc nhân sự được ủy quyền thực hiện | CLOSED — DECIDED |
| OD-07 | MVP chỉ dùng VND. Số tiền lưu bằng số nguyên `BIGINT` | CLOSED — DECIDED |
| OD-08 | Không tự động xóa dữ liệu giao dịch trong MVP. Log, metric và trace có TTL riêng | CLOSED — DECIDED |
| OD-09 | Giữ ghế 10 phút, gia hạn một lần tối đa 5 phút. Payment `UNKNOWN` phải đối soát và không tự động giải phóng ghế | CLOSED — DECIDED |

### OD-01 và OD-02

VIP giới hạn 2, Standard giới hạn 4, Order tối đa 4: khách được mua 2 VIP + 2 Standard, không được mua 3 VIP.

### OD-03

- Event: `DRAFT`, `PUBLISHED`, `CANCELLED`, `COMPLETED`.
- Show: `DRAFT`, `PUBLISHED`, `CANCELLED`, `COMPLETED`.
- Khả năng bán không thay thế vòng đời Show. Hệ thống xác định còn bán được hay không bằng trạng thái Show, thời gian mở/đóng bán và trạng thái provision inventory.
- Event công khai có thể chứa Show chưa mở bán.

`SALES_CLOSED` không còn là trạng thái vòng đời của Show.

### OD-04

- Event Service là nguồn dữ liệu chính. Reservation Service giữ projection cục bộ.
- Mỗi thay đổi sale control làm tăng version.
- Event đến sai thứ tự với version thấp hơn bị bỏ qua.
- Projection chưa có, chưa `READY`, hoặc không đủ điều kiện bán thì từ chối giữ ghế.
- API trả `control_version`. Request giữ ghế gửi version client đã đọc. Version không khớp thì trả lỗi xung đột để client tải lại.

### OD-05

Show từ 19:00 đến 22:00: check-in mở 17:00, đóng 22:30. Timestamp lưu UTC. Giao diện hiển thị theo múi giờ địa điểm.

### OD-06

- Không xóa Ticket cũ.
- Ticket cũ chuyển `VOIDED`.
- Ticket mới có QR credential ngẫu nhiên mới.
- Lưu `replaces_ticket_id`.
- Mỗi Show Seat chỉ có một Ticket `ACTIVE` tại một thời điểm.
- MVP giới hạn một lần thay thế cho mỗi Ticket gốc.
- Ticket `USED` không được thay thế.

### OD-07

350.000 đồng được lưu là `350000`. Giá lúc đặt được snapshot vào Reservation Item và Order Item.

### OD-08

| Dữ liệu | Thời gian lưu |
|---|---|
| Application logs | 30 ngày |
| Metrics | 15 ngày |
| Distributed traces | 7 ngày |
| Security audit logs | 365 ngày |
| Dữ liệu giao dịch | Không tự động xóa trong MVP |

Đây là chính sách kỹ thuật của dự án, không phải tuyên bố tuân thủ thời hạn lưu trữ theo pháp luật. Không lưu số thẻ hoặc CVV.

## 4. Ràng buộc database bắt buộc cho v2.1.0

Các ràng buộc dưới đây là yêu cầu cho Database Design v2.1.0. Chúng chưa được áp dụng vào DDL v2.0.0.

Reservation:

- Giữ `UNIQUE (show_id, venue_seat_id)`.
- Giữ `UNIQUE (reservation_id, show_seat_id)`.
- Không tạo `UNIQUE (show_seat_id)` trên `reservation_items`, vì ghế phải giữ lại được sau khi Reservation trước hết hạn hoặc bị hủy.

Ticket:

```sql
CREATE UNIQUE INDEX uq_active_ticket_per_show_seat
ON tickets (show_seat_id)
WHERE status = 'ACTIVE';
```

Ticket `VOIDED` vẫn nằm trong lịch sử.

Check-in:

```sql
CREATE UNIQUE INDEX uq_successful_checkin_per_ticket
ON check_ins (ticket_id);
```

Đổi Ticket từ `ACTIVE` sang `USED` và tạo bản ghi check-in nằm trong cùng một transaction.

Payment Attempt lưu tối thiểu: `payment_intent_id`, `operation`, `attempt_number`, `status`, `idempotency_key`, `provider_transaction_id`, `requested_at`, `completed_at`. Không dùng một cột trạng thái duy nhất cho mọi lần authorize, capture, void và refund.

## 5. Thứ tự tài liệu tiếp theo

1. PRS v1.2.0 và Decision Log — baseline đã chốt.
2. User Story Specification.
3. Use Case Specification — đã review.
4. Domain Model và Aggregate Design — baseline 0.2.0.
5. Checkout State Machines 0.14.4 — Approved ngày 2026-12-30.
6. Contract 0.5.0 — đã đồng bộ.
7. Database Design v2.1.0 — đã viết.
8. Implementation Planning. Chỉ sau khi plan được chấp nhận mới bắt đầu triển khai.

## 6. Checkout sau Authorize, Expire, Cancel và phát hành vé

Các điểm này đã được chốt ngày 2026-12-29.

### 6.1 Ghế sau khi Authorize thành công

Authorize chỉ xác nhận khả năng thanh toán, chưa chứng minh tiền đã được thu. Vì vậy ghế tiếp tục `HELD`.

1. Authorize thành công không chuyển ghế sang `BOOKED`.
2. Ghế tiếp tục `HELD` trong lúc Capture đang xử lý.
3. Capture thành công mới cho phép xác nhận Reservation và chuyển ghế sang `BOOKED`.
4. Capture thất bại xác định thì phải VOID authorization trước khi giải phóng ghế.
5. Capture `UNKNOWN` không tự động giải phóng ghế.
6. Nếu Capture thất bại nhưng VOID chưa có kết quả xác định, ghế vẫn được giữ.

Đánh đổi: khi nhà cung cấp thanh toán gặp sự cố kéo dài, số ghế còn bán được có thể giảm. Phương án này ưu tiên tránh bán trùng và tránh thu tiền mà không có vé. Hệ thống cần reconciliation worker, cảnh báo vận hành và xử lý giao dịch tồn đọng.

### 6.2 Expire và Cancel

Reservation hết hạn nghĩa là quyền giữ ghế kết thúc. Order hết hạn nghĩa là quy trình checkout không còn hiệu lực. Hai việc liên quan nhưng không phải cùng một thao tác database.

- Reservation Service sở hữu inventory và quyết định giải phóng ghế.
- Order Service quản lý vòng đời checkout và thanh toán.
- Order Service điều phối Checkout Saga nhưng không trực tiếp sửa dữ liệu Reservation.

| Tình huống | Reservation | Order |
|---|---|---|
| Hết hạn trước khi tạo Order | `EXPIRED` | Không tồn tại |
| Hết hạn sau khi tạo Order, chưa thanh toán | `EXPIRED` | `EXPIRED` |
| Người dùng hủy trước khi thanh toán | `CANCELLED` | `CANCELLED` |
| Đã Authorize, đang chờ Capture | Tiếp tục giữ ghế | `PAYMENT_PROCESSING` |
| Hủy khi đang xử lý thanh toán | Chưa giải phóng | `CANCEL_PENDING` |
| Payment `UNKNOWN` | `RECONCILIATION_REQUIRED` | `PAYMENT_RECONCILIATION_REQUIRED` |
| Thanh toán thất bại và đã VOID an toàn | `RELEASED` | `PAYMENT_FAILED` |
| Capture thành công | `CONFIRMED` | `CONFIRMED` |

`CANCEL_PENDING` và `PAYMENT_RECONCILIATION_REQUIRED` được bổ sung cho Order. `RELEASED` được bổ sung cho Reservation.

Khi tới hạn giữ ghế, Reservation Service không tự giải phóng ghế nếu Reservation đang có giao dịch thanh toán chưa xác định kết quả.

Cancel:
- Trước khi thanh toán bắt đầu: hủy Order và Reservation, giải phóng ghế.
- Khi Authorize hoặc Capture đang xử lý: Order chuyển `CANCEL_PENDING`, Reservation vẫn giữ ghế.
- Khi đã Authorize: chỉ giải phóng ghế sau khi VOID được xác nhận.
- Khi Capture đã thành công: không xử lý như Cancel thông thường trong MVP. Nếu không hoàn tất được nghiệp vụ thì bù trừ và hoàn tiền.

| Service | Trách nhiệm |
|---|---|
| Order Service | Quản lý checkout, yêu cầu expire/cancel, theo dõi kết quả các bước |
| Reservation Service | Kiểm tra quyền sở hữu ghế và thực hiện release/confirm |
| Payment Service | Authorize, Capture, Void, Refund và reconciliation |
| Ticket Service | Không tham gia điều phối checkout |

Các service trao đổi theo COM-01: REST cho command, Kafka cho event. Dùng Outbox/Inbox và idempotency. Không dùng transaction xuyên nhiều database.

### 6.3 Phát hành vé

Order chỉ chuyển `CONFIRMED` khi đã nhận đủ:
1. `payment.captured`
2. `reservation.confirmed`

Sau đó Order publish `order.confirmed`. Ticket Service consume event này, tạo vé, rồi publish `tickets.issued`.

Ticket Service không gọi lại Payment Service hoặc Reservation Service. Nó vẫn kiểm tra schema và phiên bản event, inbox theo `event_id`, không phát trùng vé cho một Order Item, dữ liệu Show Seat, QR mới và hash, và transaction phát hành.

Vì một Order có tối đa 4 vé, toàn bộ Ticket của một Order được tạo trong một database transaction. Lỗi thì rollback và consumer retry.

`tickets.issued` chỉ là thông báo kết quả. Order Service theo dõi phát hành bằng trạng thái riêng: `PENDING`, `ISSUED`, `FAILED`. Đây không phải trạng thái chính của Order.

Không cần Admin duyệt hoặc một lần xác nhận đồng bộ thứ hai để Ticket Service được phát vé.

## 7. COM-01 — Service Communication Pattern

CHỐT CHO MVP ngày 2026-12-29: REST API for Commands + Kafka for Domain Events.

Order Service điều phối Checkout Saga. Mỗi service giữ quyền sở hữu dữ liệu và tự thực hiện nghiệp vụ của mình. REST truyền yêu cầu thực hiện hành động. Kafka truyền kết quả và sự kiện nghiệp vụ.

| Chiều giao tiếp | Phương thức | Mục đích |
|---|---|---|
| Order → Reservation | REST | Yêu cầu bắt đầu checkout (gồm gia hạn một lần), xác nhận, giải phóng, đánh dấu đối soát hoặc Resolve |
| Order → Payment | REST | Yêu cầu Authorize, Capture, Void, Refund, cấp `CheckoutDecisionPermit` |
| Reservation → Order | Kafka | Thông báo kết quả và thay đổi trạng thái Reservation |
| Payment → Order | Kafka | Thông báo kết quả thanh toán và đối soát |
| Order → Ticket | Kafka | Phát `order.confirmed` |
| Ticket → Order | Kafka | Thông báo `tickets.issued` hoặc `tickets.issuance-failed` |

Không cho phép:

- Service truy cập trực tiếp database của service khác.
- Reservation gọi Payment trực tiếp để tự xử lý checkout.
- Payment tự cập nhật Order.
- Dùng Kafka Request-Reply để thay REST trong MVP.

HTTP `202 Accepted` chỉ có nghĩa service đã tiếp nhận yêu cầu. Nghiệp vụ chưa hoàn tất. Order Service chờ Kafka event để cập nhật trạng thái Saga.

Quy tắc kỹ thuật bắt buộc:

| Quy tắc | Cách triển khai |
|---|---|
| Idempotency cho REST Command | Mỗi command có `idempotency_key` |
| REST timeout | Retry bằng cùng idempotency key, không tạo thao tác mới |
| Event publishing | Transactional Outbox |
| Event consumption | Inbox và xử lý idempotent |
| Event tracing | `correlation_id`, `causation_id` |
| Event identity | `event_id` duy nhất |
| Event versioning | `schema_version` |
| Recovery | Có API truy vấn trạng thái operation khi cần phục hồi |

Nếu Order gửi lệnh Capture nhưng bị timeout, Order không được kết luận Capture thất bại. Order phải truy vấn hoặc chờ event kết quả. Không gửi một Capture mới gây thu tiền hai lần.

COM-01 không thay CHK-01, CHK-02 và CHK-03. Ba quyết định đó đã được chốt ở mục 6: ghế sau Authorize, Expire/Cancel, và điều kiện phát hành vé. Ngày 2026-12-29, sau review Domain Model, product owner xác nhận lại CHK-01, CHK-02, CHK-03 và OD-09 vẫn CLOSED.

## 8. Quyết định Checkout State Machine

CHỐT CHO MVP ngày 2026-12-30. CHK-01, CHK-02 và CHK-03 vẫn CLOSED. Các quyết định dưới đây làm rõ cách thực hiện, không mở lại ba quy tắc đó. Baseline chi tiết: [`CHECKOUT_STATE_MACHINES.md`](../domain/CHECKOUT_STATE_MACHINES.md) 0.14.4.

### 8.1 Hướng B

Sau đối soát, nếu ghế vẫn thuộc Reservation thì tiếp tục Capture, và Confirm khi Capture đã thành công. Không gia hạn `expires_at`. `RECONCILIATION_REQUIRED` nghĩa là Reservation đang bảo vệ ghế, không có nghĩa Payment vẫn `UNKNOWN`.

### 8.2 Protection và reconciliation

- `protectionId` và `reconciliationId` là hai vòng đời riêng.
- Một checkout có một protection: `ACTIVE` → `CONFIRMED` hoặc `RELEASED`.
- Một Payment Attempt `UNKNOWN` có một `reconciliationId`: `PENDING` → `RESOLVED`.
- Cùng một protection chỉ có một reconciliation `PENDING`.
- `CONTINUE_PROTECTED` đóng reconciliation trung gian. Protection vẫn `ACTIVE`. Không có `RESUME_CHECKOUT`.
- Resolve cuối cùng tham chiếu `protectionId`. Khi còn `PENDING`, lệnh phải mang `expectedReconciliationId` khớp ID đó. Khi không còn `PENDING`, field này phải vắng mặt.
- Mark đầu tiên bị từ chối không tạo Protection. Mark mới bị từ chối khi Protection cũ `ACTIVE` không đổi Protection hoặc reconciliation cũ.

### 8.3 `checkoutFinalization` và `cancellationRequested`

- Saga lưu `cancellationRequested` độc lập với trạng thái Order.
- `checkoutFinalization`: `OPEN`, `CONFIRM_COMMITTED`, `RELEASE_COMMITTED`, `EXPIRE_COMMITTED`, `COMPENSATION_COMMITTED`.
- `finalizationReason`: `USER_CANCELLED`, `PAYMENT_FAILED`, `HOLD_DEADLINE_REACHED`, hoặc `NULL` với Confirm/Compensation.
- Tạo Payment command và commit finalization serialize trên cùng Order/Saga.
- `AUTHORIZE`/`CAPTURE` chỉ khi `OPEN` và không hủy. `VOID` được phép khi `OPEN` và còn authorization. `REFUND` checkout chỉ khi `COMPENSATION_COMMITTED`.
- Expire không ghi đè yêu cầu hủy đã được tiếp nhận.
- Reservation `CHECKOUT_PENDING` không tự `EXPIRED`. Order yêu cầu Expire sau khi Payment an toàn.
- Hủy sau khi checkout đã bắt đầu đưa Reservation sang `RELEASED`.

### 8.4 `CheckoutDecisionPermit`

Order chỉ commit Confirm, Release hoặc Expire khi Payment Service cấp `CheckoutDecisionPermit`. Cấp permit và mở Anomaly serialize trên cùng Payment Intent. GET Payment Intent không đủ. Kafka `payment.anomaly-opened` không phải serialization boundary.

- Anomaly `OPEN` thắng trước: không cấp permit, Order không commit finalization.
- Permit thắng trước: finalization đã commit giữ nguyên. Anomaly sau đó đi `PaymentAnomalyRemediation`.
- Retry permit dùng cùng `Idempotency-Key`.

### 8.5 `PaymentAnomalyRemediation`

- Intent phản ánh trạng thái tài chính đã xác minh với provider. Attempt lịch sử không bị ghi đè.
- Corrective Void/Refund tạo Attempt mới gắn `anomalyId`, có idempotency riêng, không đi qua Checkout Saga Outbox.
- Corrective Attempt `UNKNOWN` phải đối soát trước khi retry.
- Mỗi Intent có tối đa một Anomaly `OPEN`.
- Order lưu `activePaymentAnomalyId` và `paymentAnomalyStatus`. Resolved event chỉ đóng gate khi `anomalyId` khớp.
- Capture thực tế thành công sau Attempt mâu thuẫn luôn corrective Refund.
- Nếu Saga còn `OPEN` sau Refund đó: commit `COMPENSATION_COMMITTED`, Order `COMPENSATING` rồi `COMPENSATED`.
- Nếu Reservation đã `CONFIRMED`: post-confirm financial anomaly, MVP manual review. Không gửi Release. Không đảo Order khỏi `CONFIRMED`. CHK-03 giữ nguyên.

### 8.6 Compensation và inventory cleanup

- Capture thành công sau hủy đi compensation, không đi Cancel.
- `COMPENSATION_COMMITTED` được commit trước khi gửi Refund checkout.
- `COMPENSATED` chỉ khi `refundStatus = SUCCEEDED` và `reservationReleaseStatus = COMPLETED`.
- Release/Expire ngoài compensation xử lý toàn bộ ghế trong một local transaction. `PARTIAL` chỉ dùng cho cleanup compensation.
- Reservation sở hữu cleanup record từng ghế. Order chỉ quan sát. Reservation phát event khi `PARTIAL` → `COMPLETED`.
- `AnomalyInventoryCleanup`: `PENDING`, `COMPLETED`, `NOT_REQUIRED`. `NOT_REQUIRED` vẫn cần `reservationReleaseStatus = COMPLETED`.
- Payment Service không gọi Reservation. Sau corrective Refund, Order điều phối cleanup.
- Idempotency scope: caller + command scope + key. Unique constraint. Cùng key khác payload bị từ chối.

## 9. Xác thực và phân quyền

Chốt ngày 2027-01-01. Chi tiết: [`ADR-0013`](../architecture/adr/ADR-0013-keycloak-oidc-jwt-rbac.md). OQ-22 đóng.

- Keycloak là Identity Provider. Đăng nhập SPA dùng OIDC Authorization Code + PKCE.
- JWT do Keycloak phát. Gateway và từng service đều xác minh token.
- `user_id` trên toàn hệ thống là Keycloak `sub`.
- Identity Service chỉ giữ hồ sơ nghiệp vụ.
- Platform role: `ATTENDEE`, `ORGANIZER`, `GATE_STAFF`, `ADMIN`. Spring Security enforce RBAC.
- Quyền Organizer membership và Gate Staff assignment vẫn thuộc Event Service.
- API được bảo vệ từ chối request không có JWT. Attendee không gọi được thao tác Organizer.
