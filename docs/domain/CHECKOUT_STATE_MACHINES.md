# SeatFlow — Checkout State Machines

| Thuộc tính | Giá trị |
|---|---|
| Phiên bản | 0.14.4 |
| Trạng thái | Draft. Approval Candidate. Chưa Approved |
| Ngày | 2026-12-30 |
| Baseline | Domain Model 0.2.0, [`DECISION_LOG.md`](../product/DECISION_LOG.md), CHK-01, CHK-02, CHK-03, OD-09 |
| Contract | [`DOMAIN_EVENTS_AND_COMMANDS.md`](DOMAIN_EVENTS_AND_COMMANDS.md) chưa đổi. Command Resolve, `protectionId`, `reconciliationId`, `expectedReconciliationId`, `checkoutFinalization` và `finalizationReason` chưa có trong contract |

Tài liệu này mô tả transition checkout. Quy tắc đã CLOSED lấy từ Decision Log. Các hướng trong [`STATE_MACHINE_BACKLOG.md`](STATE_MACHINE_BACKLOG.md) chỉ được dùng khi đã ghi rõ bên dưới.

Quyết định dùng cho bản nháp này:

- Trong lúc ghế được bảo vệ, hết `expires_at` không giải phóng ghế. OD-09.
- Sau đối soát, nếu ghế vẫn thuộc Reservation thì tiếp tục Capture và Confirm. Không gia hạn `expires_at`. Chủ dự án chọn hướng B ngày 2026-12-30, chưa ghi vào Decision Log.
- Sau khi Mark được tiếp nhận, Reservation ở `RECONCILIATION_REQUIRED` cho đến Confirm hoặc Release. Không có `RESUME_CHECKOUT`.
- Resolve tuần tự sau Mark, `reconciliationId` do Order tạo, và Resolve là command riêng: hướng đề xuất, chưa chốt contract.
- Saga lưu `cancellationRequested` độc lập với trạng thái Order. Hướng đề xuất, chưa chốt contract.
- `protectionId` và `reconciliationId` là hai vòng đời riêng. Hướng đề xuất, chưa chốt contract.
- `CONTINUE_PROTECTED` đóng một reconciliation trung gian khi checkout còn thực hiện Payment operation khác. Protection vẫn `ACTIVE`. Hướng đề xuất, chưa chốt contract.
- Resolve cuối cùng tham chiếu `protectionId`. Khi còn reconciliation `PENDING`, lệnh đó cũng phải mang `expectedReconciliationId`. Hướng đề xuất, chưa chốt contract.
- Checkout Saga lưu `checkoutFinalization` để chốt quyết định Confirm, Release, Expire hoặc compensation trước khi gửi command. Tạo Payment command cũng tranh chấp trên cùng Order/Saga, và còn kiểm tra `cancellationRequested`. Hướng đề xuất, chưa chốt contract.
- Release và Expire ngoài compensation xử lý toàn bộ ghế trong một local transaction. `PARTIAL` chỉ dùng cho cleanup compensation. Hướng đề xuất, chưa chốt contract.
- Order chỉ vào `CANCELLED`, `PAYMENT_FAILED`, `EXPIRED` hoặc `COMPENSATED` sau khi Reservation xác nhận đã giải phóng hoặc xác nhận ghế.
- `PAYMENT_FAILED` khi checkout kết thúc với kết quả thanh toán không thành công, không có yêu cầu hủy và không còn nghĩa vụ tài chính chưa xử lý. Payment Intent có thể là `FAILED` sau Authorize thất bại hoặc `VOIDED` sau khi một Payment operation thất bại và authorization đã được giải phóng. Reservation phải xác nhận Release thành công trước khi Order chuyển trạng thái.
- Khi `cancellationRequested = true`, cùng điều kiện an toàn đó đưa Order vào `CANCELLED`.
- Hướng đề xuất, chưa chốt contract: Payment Intent phản ánh trạng thái tài chính đã xác minh với provider. Attempt lịch sử không bị ghi đè. Corrective Void hoặc Refund tạo Attempt mới thuộc `PaymentAnomalyRemediation`, không đi qua Checkout Saga Outbox. Corrective Attempt `UNKNOWN` phải được đối soát trước khi retry. Anomaly chỉ đóng sau khi Intent được khôi phục theo kết quả provider.
- Capture thực tế thành công sau Attempt mâu thuẫn được xử lý như Capture ngoài kết quả checkout đã xác nhận. Luôn corrective Refund. Inventory chỉ quyết định cleanup sau Refund. Không Confirm, không phát vé, không mở lại Checkout Saga.
- Payment Service không gọi Reservation. Sau corrective Refund, Order Service điều phối `AnomalyInventoryCleanup`.
- Nếu `checkoutFinalization` đã terminal và Reservation chưa Confirm, Order và finalization giữ nguyên. `AnomalyInventoryCleanup` chỉ áp dụng khi Reservation chưa `CONFIRMED`.
- Nếu Reservation đã `CONFIRMED` hoặc Order đã `CONFIRMED`, anomaly là post-confirm financial anomaly. MVP xử lý bằng manual review. Không gửi Release vì Reservation không có transition `CONFIRMED` → `RELEASED`. CHK-03 giữ nguyên.
- Nếu `checkoutFinalization` còn `OPEN` sau corrective Refund thành công, Order commit `COMPENSATION_COMMITTED` với `finalizationReason = NULL` trước khi Release. Order vào `COMPENSATING`, rồi `COMPENSATED` sau khi Reservation xác nhận giải phóng ghế. Không Confirm, không phát vé, không gửi Refund checkout lần nữa. Intent lúc này là `REFUNDED`.
- Checkout Saga lưu Anomaly gate: `activePaymentAnomalyId` và `paymentAnomalyStatus`. Khi Anomaly `OPEN`, Order không tạo Payment command thông thường và không Confirm, Release hoặc Expire dựa trên trạng thái tài chính chưa xác minh. `PAYMENT_INTENT_ANOMALY_OPEN` không phải Payment Attempt `FAILED`.
- Order chỉ commit Confirm, Release hoặc Expire khi có `CheckoutDecisionPermit` hợp lệ do Payment Service cấp. Permit được serialize với việc mở Anomaly trên cùng Payment Intent.
- `COMPENSATED` chỉ khi `refundStatus = SUCCEEDED` và `reservationReleaseStatus = COMPLETED`. Cleanup `NOT_REQUIRED` vẫn yêu cầu `reservationReleaseStatus = COMPLETED`.

## 1. Reservation

`RECONCILIATION_REQUIRED` nghĩa là Reservation đang bảo vệ quyền giữ ghế trong checkout chưa kết thúc. Trạng thái này bắt đầu khi Mark được tiếp nhận, kể cả khi Payment sau đó đã được đối soát và Order đang Capture. Nó không có nghĩa Payment vẫn còn `UNKNOWN`.

```mermaid
stateDiagram-v2
    [*] --> ACTIVE: Tạo Reservation, ghế HELD
    ACTIVE --> CHECKOUT_PENDING: Start checkout
    ACTIVE --> EXPIRED: Hết expires_at, chưa checkout
    ACTIVE --> CANCELLED: Hủy trước checkout
    CHECKOUT_PENDING --> RECONCILIATION_REQUIRED: Mark
    CHECKOUT_PENDING --> CONFIRMED: Confirm sau Capture
    CHECKOUT_PENDING --> EXPIRED: Order yêu cầu expire khi Payment an toàn
    CHECKOUT_PENDING --> RELEASED: Release sau khi checkout đã bắt đầu
    RECONCILIATION_REQUIRED --> RECONCILIATION_REQUIRED: CONTINUE_PROTECTED
    RECONCILIATION_REQUIRED --> CONFIRMED: Resolve CONFIRM
    RECONCILIATION_REQUIRED --> RELEASED: Resolve RELEASE
    CONFIRMED --> [*]
    EXPIRED --> [*]
    CANCELLED --> [*]
    RELEASED --> [*]
```

Order Service chịu trách nhiệm xác minh trạng thái Payment và ý định cancellation trước khi gửi command. Reservation Service không gọi Payment hoặc Order để tự xác minh. Reservation chỉ kiểm tra caller, quan hệ ID, vòng đời protection và các invariant local trước khi commit transaction.

| Từ | Command hoặc sự kiện | Điều kiện Reservation kiểm tra | Đến | Ghế |
|---|---|---|---|---|
| Không có | Tạo Reservation | Ghế `AVAILABLE`, trong giới hạn vé | `ACTIVE` | `HELD`, `expires_at` sau 10 phút |
| `ACTIVE` | Start checkout | Còn hạn, đúng chủ, ghế vẫn thuộc Reservation | `CHECKOUT_PENDING` | `HELD`. Gia hạn một lần tối đa 5 phút nếu chưa gia hạn |
| `ACTIVE` | Hết hạn | Quá `expires_at`, Reservation chưa liên kết Order | `EXPIRED` | `AVAILABLE` nếu vẫn thuộc Reservation này |
| `ACTIVE` | Hủy | Chưa checkout | `CANCELLED` | `AVAILABLE` |
| `CHECKOUT_PENDING` | Confirm | Caller là Order Service hợp lệ, `orderId` khớp, mọi ghế vẫn `HELD` bởi Reservation này | `CONFIRMED` | Tất cả `BOOKED` |
| `CHECKOUT_PENDING` | Hủy sau khi checkout đã bắt đầu | Caller hợp lệ, `orderId` khớp | `RELEASED` | Ghế còn thuộc Reservation về `AVAILABLE` |
| `CHECKOUT_PENDING` | Đến hạn | Quá `expires_at` | Không tự đổi | Phát `reservation.hold-deadline-reached`. Ghế vẫn `HELD` cho đến khi Order yêu cầu |
| `CHECKOUT_PENDING` | Expire theo yêu cầu của Order | Caller hợp lệ, `orderId` khớp, Protection chưa `ACTIVE` | `EXPIRED` | Ghế còn thuộc Reservation về `AVAILABLE` |
| `CHECKOUT_PENDING` | Release | Caller hợp lệ, `orderId` khớp | `RELEASED` | Ghế còn thuộc Reservation về `AVAILABLE` |
| `CHECKOUT_PENDING` | Mark đầu tiên | Caller hợp lệ, `orderId` khớp, mọi Show Seat vẫn thuộc Reservation và đang `HELD`, `protectionId` hợp lệ | `RECONCILIATION_REQUIRED` | `HELD`. Không đổi `expires_at`. Protection thành `ACTIVE` |
| `RECONCILIATION_REQUIRED` | Mark cho Attempt mới | Caller hợp lệ, cùng `protectionId`, reconciliation trước đã `RESOLVED`, không còn `PENDING`, mọi Show Seat vẫn thuộc Reservation và đang `HELD` | Không đổi | Vẫn `HELD` |
| `RECONCILIATION_REQUIRED` | `CONTINUE_PROTECTED` | Caller hợp lệ, đúng `protectionId` và `reconciliationId` hiện tại, Protection `ACTIVE` | Không đổi | Vẫn `HELD`. Không đổi `expires_at`. Chỉ reconciliation thành `RESOLVED`. Protection vẫn `ACTIVE` |
| `RECONCILIATION_REQUIRED` | Đến hạn | Protection vẫn `ACTIVE` | Không đổi | Vẫn `HELD`. Không đổi `expires_at` |
| `RECONCILIATION_REQUIRED` | Resolve `CONFIRM` | Caller hợp lệ, đúng `protectionId`, Protection `ACTIVE`, mọi ghế vẫn `HELD`, `expectedReconciliationId` khớp quy tắc mục 1.4 | `CONFIRMED` | Tất cả `BOOKED`. Protection thành `CONFIRMED` |
| `RECONCILIATION_REQUIRED` | Resolve `RELEASE` | Caller hợp lệ, đúng `protectionId`, Protection `ACTIVE`, `expectedReconciliationId` khớp quy tắc mục 1.4 | `RELEASED` | Ghế còn thuộc Reservation về `AVAILABLE`. Protection thành `RELEASED` |

| Điều kiện | Service chịu trách nhiệm |
|---|---|
| Payment đã `CAPTURED` | Order xác minh trước khi gửi Confirm hoặc Resolve `CONFIRM` |
| Payment đã `VOIDED` hoặc đã an toàn | Order xác minh trước khi gửi Release hoặc Resolve `RELEASE` |
| Refund đã `SUCCEEDED` | Order xác minh trước khi gửi Release hoặc Resolve `RELEASE` |
| `cancellationRequested = false` | Order kiểm tra trước khi gửi Confirm hoặc Resolve `CONFIRM` |
| Checkout còn cần Payment operation khác | Order quyết định gửi `CONTINUE_PROTECTED` |
| Checkout đã có kết quả cuối và cần kết thúc | Order quyết định gửi Resolve `CONFIRM` hoặc `RELEASE` |
| Caller là Order Service hợp lệ | Reservation xác thực |
| `orderId` và `protectionId` khớp Reservation | Reservation kiểm tra local |
| Show Seat còn thuộc Reservation và đang `HELD` | Reservation kiểm tra local |
| Protection đang `ACTIVE` | Reservation kiểm tra local |
| Reconciliation đang mở khớp `expectedReconciliationId` | Reservation kiểm tra local |

Nếu `cancellationRequested = true`, Order không gửi Confirm và không gửi Resolve `CONFIRM`. Caller không hợp lệ bị Reservation từ chối trước khi đổi trạng thái.

Mark mới chỉ được tiếp nhận nếu mọi Show Seat vẫn thuộc Reservation và đang `HELD`. Nếu Mark bị từ chối, Reservation không tạo reconciliation record mới và không làm thay đổi Protection hoặc các reconciliation record đã tồn tại.

Expiry worker chỉ tự giải phóng Reservation `ACTIVE` đã quá `expires_at` và chưa liên kết Order. Worker kiểm tra deadline và `current_reservation_id`. Worker không gọi Payment và không suy luận trạng thái Payment.

Với Reservation `CHECKOUT_PENDING`, chỉ Order biết Payment đã an toàn chưa. Reservation phát thông báo khi đến hạn. Order đánh giá Payment, rồi mới gửi expire hoặc release.

Confirm và Release thông thường không chạy từ `RECONCILIATION_REQUIRED`. Đường ra khỏi trạng thái đó là Resolve.

### 1.1. Nhiều ghế

Confirm là all-or-nothing, áp dụng cho Confirm thường và Resolve `CONFIRM`:

- Mọi Show Seat của Reservation phải còn thuộc Reservation này và đang `HELD`.
- Khóa ghế theo thứ tự ID trong một transaction.
- Một ghế không thỏa mãn thì rollback toàn bộ. Không Confirm một phần ghế.

Release, Expire và cleanup compensation cũng khóa Show Seat theo thứ tự ID để giảm deadlock khi nhiều transaction cùng thao tác inventory.

Release và expire chỉ đổi ghế còn thuộc Reservation hiện tại:

| Kết quả từng ghế | Ý nghĩa |
|---|---|
| `RELEASED` | Reservation đã giải phóng ghế thành công |
| `ALREADY_AVAILABLE` | Ghế đã `AVAILABLE`. Không cần thay đổi |
| `OWNED_BY_OTHER` | Ghế không còn thuộc Reservation hiện tại. Không được thay đổi |

- Reservation ghi nhận một kết quả cho từng Show Seat.
- Chỉ ghế còn thuộc Reservation này mới được giải phóng.
- `OWNED_BY_OTHER` không đổi ghế của Reservation khác. Reservation ghi cảnh báo integrity và audit log.
- `reservationReleaseStatus = COMPLETED` khi mọi Show Seat của Reservation đã được xác minh không còn thuộc Reservation đó.
- `reservationReleaseStatus = PARTIAL` chỉ khi còn ghế thuộc Reservation này nhưng chưa giải phóng được vì lỗi.
- `OWNED_BY_OTHER` được ghi audit và cảnh báo. Nó không ngăn `reservationReleaseStatus` chuyển thành `COMPLETED` nếu đã xác minh không còn ghế nào thuộc Reservation cũ. Việc điều tra ownership mismatch là quy trình vận hành riêng, không giữ Order ở trạng thái chưa hoàn tất.

MVP chọn hướng atomic cho Release và Expire ngoài compensation:

- Cancel, Payment Failed và Expire xử lý toàn bộ tập ghế trong một local transaction.
- Lỗi kỹ thuật rollback toàn bộ và retry cùng `Idempotency-Key`.
- Order không vào `CANCELLED`, `PAYMENT_FAILED` hoặc `EXPIRED` khi Reservation chưa xác nhận xử lý ghế.
- Confirm vẫn all-or-nothing trong một transaction.

Nhánh compensation vẫn cho phép cleanup từng ghế và `reservationReleaseStatus = PARTIAL`:

- Reservation sở hữu Show Seat và lưu bản ghi cleanup bền vững theo từng ghế.
- Checkout Saga chỉ giữ trạng thái quan sát `reservationReleaseStatus` để điều phối workflow.
- Reservation và Protection có thể đã kết thúc về mặt checkout trong khi inventory cleanup compensation vẫn chưa hoàn tất.
- Ghế còn thuộc Reservation cũ được xử lý bằng manual recovery có ownership guard. Không mở lại Protection.
- Khi cleanup chuyển từ `PARTIAL` sang `COMPLETED`, Reservation phát domain event qua Outbox. Order nhận event, xử lý idempotent và cập nhật `reservationReleaseStatus` trên Saga.
- Reservation `ACTIVE` hết hạn hoặc bị hủy trước khi có Order cũng xử lý ghế trong một local transaction. Không cần Saga để giữ trạng thái cleanup.

### 1.2. Expire và Release

Hai kết quả khác nhau về nghiệp vụ, dù contract hiện tại dùng chung RSV-CMD-04 với `reason` khác nhau:

| Kết quả | Ý nghĩa | Reservation | Order |
|---|---|---|---|
| Expire | Hết thời hạn giữ ghế theo quy tắc bán hàng, trước khi Protection được kích hoạt | `EXPIRED` | `EXPIRED` sau khi Reservation xác nhận |
| Release | Giải phóng ghế vì hủy hoặc vì thanh toán đã kết thúc an toàn | `RELEASED` | `CANCELLED` hoặc `PAYMENT_FAILED` sau khi Reservation xác nhận |

| Trường hợp | Reservation |
|---|---|
| Hủy trước checkout | `CANCELLED` |
| Hết hạn trước checkout | `EXPIRED` |
| Hết hạn sau khi Order tạo, Payment chưa bắt đầu hoặc đã an toàn, Protection chưa `ACTIVE` | `EXPIRED` |
| Checkout thất bại sau khi Protection đã `ACTIVE` | `RELEASED` |
| Hủy checkout sau khi đã bắt đầu | `RELEASED` |
| Hoàn tiền xong sau Capture, cần giải phóng ghế | `RELEASED` |

`CANCELLED` của Reservation chỉ dùng khi hủy trước checkout. Order vẫn có thể `CANCELLED` sau một checkout đã được xử lý an toàn.

Order không chuyển `EXPIRED` chỉ vì nhận `reservation.hold-deadline-reached`.

Khi checkout đã bắt đầu và Reservation đã được bảo vệ bằng Protection, `expires_at` không quyết định trạng thái terminal. Nếu Payment được xác định an toàn và checkout thất bại hoặc bị hủy, Reservation kết thúc bằng `RELEASED`. `EXPIRED` dành cho luồng expire trước khi Protection được kích hoạt. Phân loại này khớp CHK-02: thanh toán thất bại và đã VOID an toàn đưa Reservation sang `RELEASED`. Không thêm resolution `EXPIRE`.

Ví dụ: Authorize `UNKNOWN` đưa Reservation sang `RECONCILIATION_REQUIRED`. Dù `expires_at` đã qua, ghế vẫn được giữ. Authorize được đối soát `FAILED` thì Order gửi Resolve `RELEASE`. Reservation thành `RELEASED`.

### 1.3. Protection và reconciliation

Hai khái niệm có vòng đời riêng:

| Khái niệm | Phạm vi | Vòng đời |
|---|---|---|
| `protectionId` | Một giai đoạn bảo vệ ghế trong một checkout | `ACTIVE` → `CONFIRMED` hoặc `RELEASED` |
| `reconciliationId` | Một Payment Attempt cần đối soát | `PENDING` → `RESOLVED` |

Order tạo `protectionId` một lần khi lần đầu cần Mark. Reservation lưu ID này khi tiếp nhận Mark đầu tiên. Mọi Mark sau đó thuộc cùng protection.

| Quy tắc | Nội dung |
|---|---|
| Một checkout, một protection | `protectionId` không đổi trong suốt checkout |
| Một Attempt, một reconciliation | Order tạo `reconciliationId` khi Attempt lần đầu `UNKNOWN` |
| Phạm vi Mark | Reservation chỉ lưu reconciliation record khi nhận Mark tương ứng |
| Không mở lại | Reconciliation `RESOLVED` không được Mark lại. Protection đã kết thúc không được mở lại |
| Một lần mở | Cùng một protection chỉ có một reconciliation `PENDING` |
| Đóng trung gian | `CONTINUE_PROTECTED` chỉ kết thúc reconciliation. Protection vẫn `ACTIVE` |
| Kết thúc protection | `CONFIRM` hoặc `RELEASE` tham chiếu `protectionId` |

Nguyên tắc sau khi đối soát:

- Nếu Payment operation đã được đối soát nhưng checkout còn cần thực hiện một Payment operation khác, Order gửi `CONTINUE_PROTECTED` trước. Chỉ gửi Mark hoặc operation tiếp theo sau khi biết reconciliation hiện tại đã `RESOLVED`.
- Nếu đã có kết quả cuối cùng và cần kết thúc checkout, Order gửi Resolve `CONFIRM` hoặc `RELEASE` trực tiếp. Lệnh này đóng reconciliation `PENDING` hiện tại nếu còn, nên không cần `CONTINUE_PROTECTED` trước.

`reconciliationId` được tạo cho mọi Payment Attempt cần đối soát. Reservation chỉ lưu reconciliation record khi Order gửi Mark tương ứng. Refund `UNKNOWN` được Order theo dõi riêng và không mặc định tạo Reservation Mark. Trong thời gian đó, ghế tiếp tục được giữ bởi trạng thái checkout hiện tại hoặc Protection đang `ACTIVE`.

| Thành phần | Authorize, Capture hoặc Void `UNKNOWN` | Refund `UNKNOWN` |
|---|---|---|
| Payment Attempt | Tạo `reconciliationId` | Tạo `reconciliationId` |
| Order Saga | Theo dõi reconciliation | Theo dõi reconciliation |
| Reservation Mark | Có, khi cần bảo vệ inventory | Không mặc định gửi |
| Reservation lưu reconciliation record | Có nếu nhận Mark | Không nếu không nhận Mark |
| Ghế | Giữ `HELD` | Tiếp tục giữ `HELD`. Không Release |
| Sau khi đối soát thành công | Tiếp tục operation hoặc kết thúc checkout | Release nếu Refund `SUCCEEDED` |

`CONTINUE_PROTECTED` không phải `RESUME_CHECKOUT`. Nó không đưa Reservation về `CHECKOUT_PENDING` và không cho expiry worker giải phóng ghế.

Luồng Authorize `UNKNOWN`, Capture thành công bình thường:

1. Mark `R1` thuộc protection `P1`. Reservation `RECONCILIATION_REQUIRED`.
2. Authorize đối soát thành công. Order gửi `CONTINUE_PROTECTED` cho `R1`.
3. `R1` là `RESOLVED`. `P1` vẫn `ACTIVE`. Reservation vẫn `RECONCILIATION_REQUIRED`.
4. Capture thành công. Không tạo `R2`.
5. Order gửi Resolve `CONFIRM` cho `P1`. Không còn reconciliation `PENDING`, nên `expectedReconciliationId` vắng mặt. Reservation `CONFIRMED`.

Luồng Authorize `UNKNOWN` rồi Capture `UNKNOWN`:

1. Mark `R1` thuộc `P1`.
2. `CONTINUE_PROTECTED` cho `R1`.
3. Capture `UNKNOWN`. Mark `R2` thuộc cùng `P1`.
4. Capture đối soát thành công. Resolve `CONFIRM` cho `P1` với `expectedReconciliationId = R2`.

Luồng Capture `UNKNOWN` rồi đối soát `FAILED`:

1. Mark `R2`. Capture đối soát `FAILED`. Intent trở lại `AUTHORIZED`.
2. Order gửi `CONTINUE_PROTECTED` cho `R2`.
3. Void `UNKNOWN`. Mark `R3` sau khi `R2` đã `RESOLVED`.

Luồng Authorize `UNKNOWN` rồi đối soát `FAILED`:

1. Mark `R1`.
2. Authorize đối soát `FAILED`. Order gửi Resolve `RELEASE` cho `P1` với `expectedReconciliationId = R1`.
3. `R1` và `P1` được đóng trong cùng lệnh. Reservation `RELEASED`.

### 1.4. Guard của Resolve cuối cùng

`CONTINUE_PROTECTED` tham chiếu `reconciliationId` hiện tại. Resolve `CONFIRM` hoặc `RELEASE` tham chiếu `protectionId`. Khi còn reconciliation `PENDING`, Resolve cuối cùng cũng phải mang `expectedReconciliationId`. Field này là điều kiện đồng bộ. Nó không tạo reconciliation mới.

| Tình trạng Reservation | Yêu cầu Resolve |
|---|---|
| Không có reconciliation `PENDING` | Resolve theo `protectionId`. `expectedReconciliationId` phải vắng mặt. Nếu field này vẫn được gửi, trả `409 EXPECTED_RECONCILIATION_MISMATCH` |
| Có `R2` `PENDING` và Order đã đối soát `R2` | `expectedReconciliationId` bắt buộc và phải khớp đúng `R2`. Reservation đóng `R2` và kết thúc protection |
| Có `R2` `PENDING` nhưng field thiếu hoặc không khớp | `409 EXPECTED_RECONCILIATION_MISMATCH`. Không đổi trạng thái. `R2` vẫn `PENDING`. Protection vẫn `ACTIVE` |
| `R2` đã `RESOLVED` và Resolve được gửi lại cùng `Idempotency-Key` | Trả kết quả idempotent đã lưu |
| Protection đã `CONFIRMED` hoặc `RELEASED` | Không mở lại. Retry cùng key trả kết quả đã lưu. Key mới không được dùng để mở lại protection |

Order chỉ xử lý event đối soát khi `paymentAttemptId`, `paymentIntentId` và `operation` khớp Payment Attempt đang điều khiển bước hiện tại. Event của Attempt cũ không được phép điều khiển bước tiếp theo của Attempt mới. Event trùng của `R1` khi `R2` đang `PENDING` không được gửi Resolve cuối cùng.

Reservation xử lý Resolve, Confirm và Release theo thứ tự sau:

1. Xác thực caller.
2. Tìm idempotency record theo scope phù hợp.
3. Nếu key đã tồn tại, so sánh request fingerprint hoặc hash:
   - Cùng payload: trả kết quả đã lưu. Không đánh giá lại transition hiện tại.
   - Khác payload: trả `409 IDEMPOTENCY_KEY_REUSED`.
4. Nếu key chưa tồn tại, validate `orderId`, `protectionId` và `expectedReconciliationId`.
5. Validate trạng thái Protection.
6. Validate quyền sở hữu ghế và trạng thái Reservation.
   - `CONFIRM`: toàn bộ ghế phải còn thuộc Reservation và đang `HELD`. Một ghế lỗi thì rollback toàn bộ.
   - `RELEASE`: vẫn xử lý được khi có ghế `ALREADY_AVAILABLE` hoặc `OWNED_BY_OTHER`. Chỉ ghế còn thuộc Reservation mới được giải phóng. Ownership mismatch được ghi audit, không làm thay đổi ghế của chủ sở hữu khác.
7. Thực hiện transaction local.
8. Lưu kết quả và ghi Outbox.

Idempotency scope gồm caller, command scope và `Idempotency-Key`. Database có unique constraint trên scope và key. Việc tạo idempotency record được đồng bộ với transaction thực hiện thay đổi domain state và ghi Outbox.

Khi hai request cùng key đến đồng thời, request đến sau gặp unique conflict thì đọc record đã commit:
- Cùng fingerprint: trả kết quả đã lưu.
- Khác fingerprint: trả `409 IDEMPOTENCY_KEY_REUSED`.

Hai request cùng key không được cùng thực hiện command hai lần. Xác thực caller phải đứng trước khi so sánh payload và trước khi trả dữ liệu idempotency cũ. Retry cùng key, cùng payload sau khi Protection đã kết thúc trả kết quả thành công đã lưu. Không trả `RECONCILIATION_NOT_REQUIRED` hoặc `PROTECTION_ALREADY_FINALIZED` cho retry hợp lệ. Key mới sau khi Protection đã kết thúc bị từ chối. Caller không hợp lệ bị từ chối trước khi đọc kết quả của key cũ.

## 2. Order và Checkout Saga

Order là aggregate. Checkout Saga là process manager. Saga lưu tiến trình, `protectionId`, các `reconciliationId`, `cancellationRequested`, `checkoutFinalization`, `finalizationReason`, `refundStatus`, `reservationReleaseStatus`, `activePaymentAnomalyId` và `paymentAnomalyStatus`.

Order và Saga được cập nhật tuần tự bằng optimistic locking hoặc cơ chế tương đương. Event consumer, lệnh hủy và lệnh expire không được ghi đè trạng thái hoặc cờ của nhau.

| `checkoutFinalization` | Ý nghĩa |
|---|---|
| `OPEN` | Checkout chưa quyết định kết thúc theo hướng nào |
| `CONFIRM_COMMITTED` | Order đã commit quyết định Confirm. Không tiếp nhận Cancel thông thường |
| `RELEASE_COMMITTED` | Order đã commit quyết định Release |
| `EXPIRE_COMMITTED` | Order đã commit quyết định Expire theo deadline |
| `COMPENSATION_COMMITTED` | Order đã commit quyết định compensation |

| `finalizationReason` | Dùng với |
|---|---|
| `USER_CANCELLED` | `RELEASE_COMMITTED` |
| `PAYMENT_FAILED` | `RELEASE_COMMITTED` |
| `HOLD_DEADLINE_REACHED` | `EXPIRE_COMMITTED` |
| `NULL` | `CONFIRM_COMMITTED` hoặc `COMPENSATION_COMMITTED` |

Compensation giữ `checkoutFinalization = COMPENSATION_COMMITTED` xuyên suốt Refund và Release cuối cùng.

Payment an toàn để Release nghĩa là không còn operation chưa xác định, không còn authorization chưa được Void và không còn khoản Capture chưa được Refund. Capture thành công không thuộc nhóm Payment an toàn để Release trực tiếp.

| Payment command | Guard khi tạo |
|---|---|
| `AUTHORIZE`, `CAPTURE` | `checkoutFinalization = OPEN`, `cancellationRequested = false` và `paymentAnomalyStatus` không phải `OPEN` |
| `VOID` | `checkoutFinalization = OPEN`, Payment còn authorization cần giải phóng, `paymentAnomalyStatus` không phải `OPEN`. Được phép khi `cancellationRequested = true` |
| `REFUND` | Chỉ khi `checkoutFinalization = COMPENSATION_COMMITTED` và `paymentAnomalyStatus` không phải `OPEN`. Nếu reconciliation Capture còn `PENDING` trên Reservation, `CONTINUE_PROTECTED` phải được xác nhận trước. Không gửi Refund checkout nếu Intent đã `REFUNDED` sau corrective Refund. Corrective Refund thuộc `PaymentAnomalyRemediation`, không đi qua Checkout Saga Outbox |
| `CONFIRM_COMMITTED`, `RELEASE_COMMITTED`, `EXPIRE_COMMITTED`, `COMPENSATION_COMMITTED` | Không bắt đầu Authorize, Capture hoặc Void mới của checkout. Corrective Void hoặc Refund chỉ đi qua `PaymentAnomalyRemediation`. Không Confirm, Release hoặc Expire khi `paymentAnomalyStatus = OPEN` |

| Thứ tự commit | Hành vi bắt buộc |
|---|---|
| Authorize hoặc Capture commit trước Cancel | Operation đã được khởi tạo. Không được âm thầm bỏ command khỏi Outbox. Phải xử lý kết quả rồi đi theo nhánh Void hoặc compensation |
| Cancel commit trước Authorize hoặc Capture | Không tạo Authorize hoặc Capture mới |
| Cancel commit trước, đã có authorization | Cho phép Void và các lần retry hoặc reconciliation của Void |
| Cancel khi Payment `NOT_STARTED` | Commit `RELEASE_COMMITTED` và yêu cầu Release |

`NOT_STARTED` nghĩa là Order chưa commit Payment operation nào để gửi.

Mọi guard trên được kiểm tra trong cùng transaction ghi Payment command vào Outbox. Nếu optimistic locking conflict, transaction đọc lại Saga và đánh giá lại cả `checkoutFinalization` và `cancellationRequested`. Outbox worker không đánh dấu Authorize hoặc Capture là stale chỉ vì sau đó người dùng đã Cancel. Nếu command đã commit trước Cancel, Saga đang chờ kết quả của operation đó. Chỉ command chưa được commit trước khi cancellation thắng mới bị chặn.

| Từ | Đến | Điều kiện |
|---|---|---|
| `OPEN` | `CONFIRM_COMMITTED` | Payment `CAPTURED`, không có yêu cầu hủy, chọn Confirm |
| `OPEN` | `RELEASE_COMMITTED` | Payment an toàn, checkout bị hủy hoặc thất bại |
| `OPEN` | `EXPIRE_COMMITTED` | `cancellationRequested = false`, Payment an toàn, không có Payment operation đã commit hoặc đang chờ, và Order chọn kết thúc theo deadline |
| `OPEN` | `COMPENSATION_COMMITTED` | Đã Capture nhưng không thể hoàn tất checkout |
| `OPEN` | `COMPENSATION_COMMITTED` | Provider xác nhận Capture bất thường. Corrective Refund đã `SUCCEEDED`. Không Confirm |
| `CONFIRM_COMMITTED` | `COMPENSATION_COMMITTED` | Confirm thất bại xác định sau Capture, ví dụ ownership loss |
| Các trạng thái đã commit | Giữ nguyên | Không chuyển sang một quyết định kết thúc khác ngoài transition được quy định |

`checkoutFinalization` không phải trạng thái Order. Order vẫn dùng các trạng thái hiện có. Saga chuyển field này trong cùng local transaction với việc ghi command vào Outbox. Cancel, Expire, Release và việc tạo Payment command cạnh tranh trên cùng Order/Saga. Chỉ nhánh commit trước mới được gửi command tương ứng.

Khi tạo Payment command, Order kiểm tra `checkoutFinalization` và `cancellationRequested` trong cùng local transaction với việc ghi command vào Outbox. Khi quyết định Expire hoặc Release, Order kiểm tra không có Payment operation đã được khởi tạo hoặc đang chờ xử lý. Expire còn yêu cầu `cancellationRequested = false`. Nếu Payment command được commit trước, nhánh Expire hoặc Release chờ kết quả Payment. Nếu finalization được commit trước, không tạo Payment command checkout mới. Outbox consumer kiểm tra trạng thái workflow. Command đã commit trước Cancel vẫn được gửi và chờ kết quả.

`cancellationRequested` không bị xóa khi Order rời `CANCEL_PENDING`. Khi nhận `payment.reconciled`, Order xét cả kết quả đối soát, Attempt hiện tại và cờ này.

```mermaid
stateDiagram-v2
    [*] --> PENDING_PAYMENT: Tạo Order
    PENDING_PAYMENT --> PAYMENT_PROCESSING: Bắt đầu Authorize
    PENDING_PAYMENT --> CANCELLED: Hủy trước thanh toán và Reservation xác nhận
    PENDING_PAYMENT --> EXPIRED: Reservation xác nhận đã EXPIRED
    PAYMENT_PROCESSING --> CANCEL_PENDING: Hủy khi đang xử lý
    PAYMENT_PROCESSING --> PAYMENT_RECONCILIATION_REQUIRED: Authorize, Capture hoặc Void UNKNOWN
    PAYMENT_PROCESSING --> PAYMENT_FAILED: Thanh toán thất bại, Intent FAILED hoặc VOIDED, không hủy, Reservation đã Release
    PAYMENT_PROCESSING --> CANCELLED: Có yêu cầu hủy, Payment an toàn, Reservation đã Release
    PAYMENT_PROCESSING --> CONFIRMED: Đủ hai kết quả và không có yêu cầu hủy
    PAYMENT_PROCESSING --> COMPENSATING: Đã Capture nhưng không giữ được ghế, hoặc Capture bất thường đã Refund khi checkout còn OPEN
    CANCEL_PENDING --> CANCELLED: Payment an toàn và Reservation xác nhận đã giải phóng
    CANCEL_PENDING --> COMPENSATING: Capture thành công sau yêu cầu hủy
    CANCEL_PENDING --> PAYMENT_RECONCILIATION_REQUIRED: Payment UNKNOWN
    PAYMENT_RECONCILIATION_REQUIRED --> PAYMENT_PROCESSING: Đối soát xong, tiếp tục Capture hoặc Void
    PAYMENT_RECONCILIATION_REQUIRED --> CONFIRMED: Capture thành công, đã Confirm ghế, không có yêu cầu hủy
    PAYMENT_RECONCILIATION_REQUIRED --> PAYMENT_FAILED: Thanh toán thất bại, Intent FAILED hoặc VOIDED, không hủy, Reservation đã Release
    PAYMENT_RECONCILIATION_REQUIRED --> CANCELLED: Có yêu cầu hủy, Payment an toàn, Reservation đã Release
    PAYMENT_RECONCILIATION_REQUIRED --> COMPENSATING: Đã Capture nhưng không giữ được ghế, đã Capture sau yêu cầu hủy, hoặc Capture bất thường đã Refund khi checkout còn OPEN
    COMPENSATING --> COMPENSATING: Refund chưa xong, hoặc ghế chưa được giải phóng
    COMPENSATING --> COMPENSATED: Refund thành công và Reservation xác nhận đã giải phóng
```

| Trạng thái Order | Ý nghĩa |
|---|---|
| `PENDING_PAYMENT` | Order đã tạo, chưa Authorize |
| `PAYMENT_PROCESSING` | Authorize, Capture hoặc Void đang chạy |
| `CANCEL_PENDING` | Người dùng hủy khi Payment đang xử lý. Ghế chưa giải phóng |
| `PAYMENT_RECONCILIATION_REQUIRED` | Authorize, Capture hoặc Void `UNKNOWN`. Chưa release, chưa phát vé |
| `CONFIRMED` | Đã có `payment.captured` và `reservation.confirmed`, và không có yêu cầu hủy còn mở |
| `PAYMENT_FAILED` | Thanh toán không thành công, không có yêu cầu hủy, không còn nghĩa vụ tài chính chưa xử lý, và ghế đã được Release. Intent là `FAILED` hoặc `VOIDED` |
| `COMPENSATING` | Đã thu tiền nhưng không hoàn tất được, đã thu tiền sau yêu cầu hủy, hoặc Capture bất thường đã được Refund khi checkout còn `OPEN`. Đang Refund, đối soát Refund, hoặc đang chờ Release |
| `COMPENSATED` | Refund xong. Ghế đã được xác nhận xử lý. Không phát vé. Intent là `REFUNDED` |
| `CANCELLED` | Hủy đã hoàn tất. Reservation đã xác nhận giải phóng ghế khi checkout đã bắt đầu |
| `EXPIRED` | Reservation đã xác nhận hết hạn và ghế đã được xử lý |

Order `CONFIRMED` không chuyển sang `COMPENSATING` trong MVP. Phát vé thất bại không hoàn tiền và không đổi trạng thái chính của Order.

| Payment Intent cuối cùng | `cancellationRequested` | Reservation đã Release | Order |
|---|---|---|---|
| `FAILED` | false | Có | `PAYMENT_FAILED` |
| `VOIDED` sau checkout thất bại | false | Có | `PAYMENT_FAILED` |
| `FAILED` | true | Có | `CANCELLED` |
| `VOIDED` | true | Có | `CANCELLED` |
| `AUTHORIZED` | bất kỳ | Chưa | Chưa terminal. Phải Void |
| `CAPTURED` | true | Chưa | `COMPENSATING` |
| `REFUNDED` sau Capture bất thường, checkout còn `OPEN` | bất kỳ | Có | `COMPENSATED` |

### 2.1. Xử lý Payment Attempt `SUCCEEDED`/`FAILED` — trực tiếp hoặc sau reconciliation

| Payment Attempt | Payment Attempt result | `cancellationRequested` | Reservation action | Operation tiếp theo |
|---|---|---|---|---|
| `AUTHORIZE` | `SUCCEEDED` | false | `CONTINUE_PROTECTED` nếu có reconciliation `PENDING` | Capture |
| `AUTHORIZE` | `SUCCEEDED` | true | Nếu reconciliation còn `PENDING` trên Reservation, gửi `CONTINUE_PROTECTED` và chờ xác nhận. Không gửi cho ID bị Mark từ chối | Void. Không Capture |
| `AUTHORIZE` | `FAILED` | true | Commit `RELEASE_COMMITTED`, rồi Resolve `RELEASE` trực tiếp nếu Protection `ACTIVE`. Không `CONTINUE_PROTECTED` | Kết thúc. Order `CANCELLED` sau khi Reservation xác nhận |
| `AUTHORIZE` | `FAILED` | false | Commit `RELEASE_COMMITTED`, rồi Resolve `RELEASE` trực tiếp nếu Protection `ACTIVE`. Không `CONTINUE_PROTECTED` | Kết thúc. Order `PAYMENT_FAILED` sau khi Reservation xác nhận |
| `CAPTURE` | `SUCCEEDED` | false | Commit `CONFIRM_COMMITTED`, rồi Confirm hoặc Resolve `CONFIRM` | Kết thúc checkout |
| `CAPTURE` | `SUCCEEDED` | true | Nếu reconciliation còn `PENDING` trên Reservation, gửi `CONTINUE_PROTECTED` và chờ xác nhận. Không gửi `CONTINUE_PROTECTED` cho ID bị Mark từ chối. Không Confirm. Sau đó commit `COMPENSATION_COMMITTED` cùng lúc ghi Refund command | Refund. Vào `COMPENSATING` theo CHK-02 |
| `CAPTURE` | `FAILED` | true | `CONTINUE_PROTECTED` nếu có reconciliation `PENDING` | Void nếu authorization còn, rồi hủy |
| `CAPTURE` | `FAILED` | false | `CONTINUE_PROTECTED` nếu có reconciliation `PENDING` | Void nếu authorization còn. Chưa Release |
| `VOID` | `SUCCEEDED` | true | Commit `RELEASE_COMMITTED`, rồi Resolve `RELEASE` nếu Protection `ACTIVE` | Kết thúc. Order `CANCELLED` sau khi Reservation xác nhận |
| `VOID` | `SUCCEEDED` | false | Commit `RELEASE_COMMITTED`, rồi Resolve `RELEASE` nếu Protection `ACTIVE` | Kết thúc. Order `PAYMENT_FAILED` sau khi Reservation xác nhận |
| `VOID` | `FAILED` | bất kỳ | `CONTINUE_PROTECTED` nếu có reconciliation `PENDING` | Void retry hoặc can thiệp vận hành. Authorization còn. Chưa giải phóng ghế |
| `REFUND` | `SUCCEEDED` | bất kỳ | Resolve `RELEASE` hoặc Release thường theo trạng thái Reservation | Hoàn tất compensation sau khi Reservation xác nhận |
| `REFUND` | `FAILED` hoặc `UNKNOWN` | bất kỳ | Không Release | Retry hoặc đối soát Refund |

Nếu Protection chưa được kích hoạt, Order dùng Confirm, Release hoặc Expire thông thường. `CONTINUE_PROTECTED` và Resolve chỉ dùng khi Reservation đang `RECONCILIATION_REQUIRED`.

CHK-02: khi Capture đã thành công, không xử lý như Cancel thông thường. Yêu cầu hủy trước đó không đưa Order sang `CONFIRMED` hoặc `CANCELLED`. Nhánh này vào `COMPENSATING` và hoàn tiền. Ghế vẫn `HELD` cho đến khi Refund thành công, rồi Order mới yêu cầu giải phóng ghế còn thuộc Reservation.

### 2.2. Hủy và Confirm

Yêu cầu hủy chỉ được tiếp nhận khi `checkoutFinalization` còn `OPEN`. Saga commit quyết định Confirm trước khi gửi command, nên Reservation có thể đã Confirm trong lúc Order chưa nhận phản hồi.

Luồng Confirm:

1. Order khóa Order và Saga bằng optimistic locking.
2. Kiểm tra Payment `CAPTURED`, Reservation đủ điều kiện và `cancellationRequested = false`.
3. Xin `CheckoutDecisionPermit` từ Payment Service theo mục 2.8. Không có permit hợp lệ thì không commit Confirm.
4. Trong cùng local transaction, chuyển `checkoutFinalization` từ `OPEN` sang `CONFIRM_COMMITTED` và ghi command vào Outbox.
5. Worker gửi Confirm hoặc Resolve `CONFIRM` đến Reservation.
6. Reservation xử lý idempotent.
7. Order nhận kết quả và chuyển sang `CONFIRMED`.

```mermaid
sequenceDiagram
    actor U as User
    participant O as Order / Saga
    participant R as Reservation

    O->>O: Lock Order / Saga
    O->>O: OPEN → CONFIRM_COMMITTED
    O->>O: Commit command to Outbox
    O->>R: Confirm / Resolve CONFIRM
    U->>O: Cancel request
    O-->>U: Rejected - finalization already committed
    R-->>O: reservation.confirmed
    O->>O: Order → CONFIRMED
```

- Nếu Cancel commit khi `checkoutFinalization` còn `OPEN`, Saga giữ `cancellationRequested = true`. Order không gửi Confirm. Nếu Capture đã thành công, Order chuyển `COMPENSATION_COMMITTED` và đi nhánh compensation.
- Nếu `CONFIRM_COMMITTED` đã commit, yêu cầu hủy bị từ chối trong MVP, kể cả khi Order chưa `CONFIRMED` và Reservation response bị timeout.
- Nếu `RELEASE_COMMITTED`, `EXPIRE_COMMITTED` hoặc `COMPENSATION_COMMITTED` đã commit, Cancel thông thường cũng bị từ chối. Checkout đã chọn hướng kết thúc.
- Cancel và Expire cùng tranh chấp `OPEN`. Nếu Expire commit `EXPIRE_COMMITTED` trước, Cancel bị từ chối và Order chỉ gửi Expire. Nếu Cancel flag commit trước, Expire không được thắng về sau. Sau đó Order xử lý theo bảng Payment khi `cancellationRequested = true` ở mục 2.4.
- Confirm timeout: Order retry cùng `Idempotency-Key`. Không mở lại finalization.
- Nếu Confirm thất bại vì mất ghế sau Capture, Order chuyển từ `CONFIRM_COMMITTED` sang `COMPENSATION_COMMITTED` trong transaction mới. Không gửi Release khi Reservation đã `CONFIRMED`.
- Hai thao tác đến gần như đồng thời phải có test race. Chỉ một nhánh thắng theo thứ tự commit của Order.
- Khi `cancellationRequested = true`, Order không gửi Confirm và không gửi Resolve `CONFIRM`.

Khi Payment an toàn để Release và checkout cần giải phóng ghế vì hủy hoặc thất bại, Order chuyển `OPEN` sang `RELEASE_COMMITTED` rồi mới gửi Release hoặc Resolve `RELEASE`. Khi Reservation đủ điều kiện Expire và `cancellationRequested = false`, Order chuyển `OPEN` sang `EXPIRE_COMMITTED` rồi mới gửi Expire. Khi đã Capture nhưng không hoàn tất checkout, Order chuyển `OPEN` hoặc `CONFIRM_COMMITTED` sang `COMPENSATION_COMMITTED` trong cùng transaction ghi Refund command vào Outbox, sau khi `CONTINUE_PROTECTED` đã được xác nhận nếu reconciliation còn `PENDING`. Chưa có `COMPENSATION_COMMITTED` thì chưa gửi Refund.

### 2.3. Void `UNKNOWN`

| Void Attempt | Kết quả | Order | Reservation |
|---|---|---|---|
| Đang chạy | Chưa xác định | `PAYMENT_PROCESSING` hoặc `CANCEL_PENDING` | Giữ ghế |
| `UNKNOWN` | Chưa biết authorization đã được giải phóng chưa | `PAYMENT_RECONCILIATION_REQUIRED` | Mark nếu reconciliation trước đã `RESOLVED` và chưa có `PENDING` mới |
| Đối soát `SUCCEEDED` | Authorization đã được giải phóng | Chờ Reservation xác nhận giải phóng | Resolve `RELEASE` cho `protectionId` |
| Đối soát `FAILED` | Authorization vẫn còn | Tiếp tục Void hoặc can thiệp vận hành | `CONTINUE_PROTECTED` nếu reconciliation hiện tại còn `PENDING` |

Nếu Void `UNKNOWN` sau một reconciliation đã `RESOLVED`, Order tạo `reconciliationId` mới. `cancellationRequested` được giữ nguyên trong suốt quá trình này.

Nếu Void được đối soát `FAILED` và Order muốn thử Void lần nữa, Order gửi `CONTINUE_PROTECTED` để đóng reconciliation hiện tại trước. Chỉ tạo Attempt Void mới sau khi biết bản ghi đó đã `RESOLVED`.

Order chỉ chuyển `CANCELLED` hoặc `PAYMENT_FAILED` sau khi Reservation xác nhận đã giải phóng ghế.

### 2.3.1. Mark bị từ chối sau Payment `UNKNOWN`

Nếu Reservation từ chối Mark vì một Show Seat không còn thuộc Reservation:

- Không tiếp tục Capture.
- Không tạo reconciliation record mới.
- Không gửi `CONTINUE_PROTECTED` cho `reconciliationId` bị từ chối.
- Ghi integrity alert đối với ghế đã mất ownership.
- Chỉ kết thúc checkout sau khi Payment an toàn để Release, hoặc sau khi Refund thành công nếu đã Capture.

| Trường hợp | Trạng thái Reservation | Cách kết thúc |
|---|---|---|
| Mark đầu tiên bị từ chối | `CHECKOUT_PENDING`, chưa có Protection | Release thường sau khi Payment an toàn. Capture thành công thì Refund trước |
| Mark mới bị từ chối, Protection đã tồn tại | `RECONCILIATION_REQUIRED`, Protection vẫn `ACTIVE` | Dùng Protection hiện tại để Resolve `RELEASE` sau khi Payment an toàn hoặc Refund thành công |

Với trường hợp Protection đã `ACTIVE`, Order không được gửi `CONTINUE_PROTECTED` bằng ID bị từ chối. `expectedReconciliationId` chỉ mang ID đang `PENDING` tại Reservation. Nếu `R1` đã `RESOLVED` và `R2` bị từ chối, Resolve cuối cùng không mang `R2`.

| Payment Attempt bị Mark từ chối | Payment Attempt result | Hướng xử lý |
|---|---|---|
| Authorize | `SUCCEEDED` | Void, rồi Release thường hoặc Resolve `RELEASE` theo Protection hiện tại |
| Authorize | `FAILED` | Payment an toàn. Release ghế còn thuộc Reservation |
| Capture | `SUCCEEDED` | Đã thu tiền. Commit `COMPENSATION_COMMITTED`, Refund rồi mới Release hoặc Resolve `RELEASE` |
| Capture | `FAILED` | Intent trở lại `AUTHORIZED`. Void rồi mới Release |
| Void | `SUCCEEDED` | Payment an toàn. Release ghế còn thuộc Reservation |
| Void | `FAILED` | Authorization vẫn còn. Retry Void hoặc can thiệp vận hành. Chưa Release |

Nếu Void `UNKNOWN`, Order tiếp tục đối soát Payment. Không thêm trạng thái Reservation mới cho nhánh này.

### 2.4. Hết hạn sau khi đã checkout

```mermaid
sequenceDiagram
    participant R as Reservation
    participant O as Order

    R->>R: CHECKOUT_PENDING quá expires_at
    R-->>O: reservation.hold-deadline-reached
    Note over R: Ghế vẫn HELD
    alt cancellationRequested = false, Intent NOT_STARTED, FAILED hoặc VOIDED, chưa có Payment command đã commit
        O->>O: OPEN → EXPIRE_COMMITTED
        O->>R: Yêu cầu expire
        R-->>O: Reservation EXPIRED
        O->>O: Order EXPIRED
    else cancellationRequested = true
        Note over O,R: Nhường nhánh Cancel. Xử lý theo bảng Payment Intent state bên dưới
    else Payment đang xử lý, UNKNOWN, đã AUTHORIZED, đã CAPTURED, hoặc Authorize đã commit
        Note over O,R: Không giải phóng ghế. Xử lý Payment trước
    end
```

`reservation.hold-deadline-reached` đi qua Outbox, được retry, và consumer Order xử lý idempotent. Nếu Order không xử lý được, hệ thống cảnh báo vận hành. Không để expiry worker tự giải phóng ghế `CHECKOUT_PENDING` khi không biết Payment.

Khi Order quyết định Expire, Saga commit `EXPIRE_COMMITTED` với `finalizationReason = HOLD_DEADLINE_REACHED` trước khi gửi command. Điều kiện là `cancellationRequested = false`, Payment an toàn để Release, chưa có Payment operation nào được Order commit để gửi, và Order đã có `CheckoutDecisionPermit` hợp lệ. Expire timeout được retry cùng `Idempotency-Key`. Cancel hoặc Authorize đến sau `EXPIRE_COMMITTED` bị từ chối.

Nếu `cancellationRequested = true`, deadline handler nhường cho nhánh Cancel:

| Payment Intent state khi `cancellationRequested = true` | Hành động |
|---|---|
| `NOT_STARTED` | Commit `RELEASE_COMMITTED`, rồi Release |
| `FAILED` (Authorize thất bại, không còn nghĩa vụ tài chính) | Commit `RELEASE_COMMITTED`, rồi Release |
| `VOIDED` | Commit `RELEASE_COMMITTED`, rồi Release |
| `AUTHORIZED` | Void. Sau khi `VOIDED` mới Release |
| `CAPTURED` | Commit `COMPENSATION_COMMITTED`, Refund rồi mới Release |
| `PROCESSING` hoặc `REQUIRES_RECONCILIATION` | Giữ ghế, chờ kết quả hoặc reconciliation |

`FAILED` ở bảng này là trạng thái Payment Intent sau khi Authorize thất bại và không còn nghĩa vụ tài chính. Capture Attempt `FAILED` đưa Intent trở lại `AUTHORIZED`, nên Order phải Void trước khi Release.

Khi Protection đã `ACTIVE`, cùng deadline đó không đưa Reservation sang `EXPIRED`. Nếu checkout kết thúc an toàn sau đối soát, Reservation đi Resolve `RELEASE` và thành `RELEASED`.

### 2.5. Refund và kết thúc compensation

Saga lưu `refundStatus` và `reservationReleaseStatus` riêng. Không thêm trạng thái Order mới.

| Refund | `refundStatus` | Order |
|---|---|---|
| `SUCCEEDED` | `SUCCEEDED` | Vẫn `COMPENSATING` cho đến khi ghế được giải phóng |
| `UNKNOWN` | `UNKNOWN` | Giữ `COMPENSATING`. Saga tạo và theo dõi `reconciliationId` của Refund. Không mặc định gửi Mark |
| Đối soát `SUCCEEDED` | `SUCCEEDED` | Vẫn `COMPENSATING` cho đến khi ghế được giải phóng |
| Đối soát `FAILED` | `FAILED` | Giữ `COMPENSATING`. Retry hoặc can thiệp vận hành |

Luồng compensation:

1. Capture đã thành công nhưng checkout không thể hoàn tất.
2. Nếu reconciliation Capture đang `PENDING` trên Reservation, Order gửi `CONTINUE_PROTECTED` và chờ Reservation xác nhận đã `RESOLVED`.
3. Trong một local transaction, Order commit `COMPENSATION_COMMITTED` và ghi Refund command vào Outbox.
4. Payment xử lý Refund và reconciliation nếu cần.
5. Chỉ khi Refund `SUCCEEDED`, Order mới gửi Release hoặc Resolve `RELEASE`.
6. `checkoutFinalization` giữ nguyên `COMPENSATION_COMMITTED` trong toàn bộ quá trình.

Không ghi Refund command vào Outbox trước khi biết `CONTINUE_PROTECTED` đã thành công, nếu Reservation đang có reconciliation `PENDING`. Nếu Mark bị từ chối thì không có reconciliation record tương ứng, nên không gửi `CONTINUE_PROTECTED` cho ID bị từ chối. Nếu có Protection cũ, vẫn giữ Protection cũ và xử lý Release qua nó.

Nếu Reservation đang `RECONCILIATION_REQUIRED`, Order gửi Resolve `RELEASE` cho `protectionId`, kèm `expectedReconciliationId` nếu còn reconciliation `PENDING` trên Reservation. Nếu Reservation đang `CHECKOUT_PENDING`, Order gửi Release thường. Reservation chuyển `RELEASED`. Refund `FAILED` hoặc `UNKNOWN` thì chưa Release. Chưa có `COMPENSATION_COMMITTED` thì chưa gửi Refund.

| `reservationReleaseStatus` | Ý nghĩa | Order |
|---|---|---|
| `PENDING` | Chưa nhận xác nhận giải phóng | `COMPENSATING` |
| `COMPLETED` | Mọi Show Seat của Reservation đã được xác minh không còn thuộc Reservation đó | `COMPENSATED` nếu `refundStatus = SUCCEEDED` |
| `PARTIAL` | Còn ghế thuộc Reservation này nhưng chưa giải phóng được vì lỗi | Giữ `COMPENSATING` và cảnh báo vận hành |

`COMPENSATED` chỉ khi `refundStatus = SUCCEEDED` và `reservationReleaseStatus = COMPLETED`.

Ví dụ Reservation có ba ghế: A còn thuộc Reservation, B đã `AVAILABLE`, C đã thuộc Reservation khác.

| Ghế | Kết quả |
|---|---|
| A | `RELEASED` |
| B | `ALREADY_AVAILABLE` |
| C | `OWNED_BY_OTHER` |

Kết quả này là `COMPLETED` vì không còn ghế nào thuộc Reservation cũ. C vẫn được ghi audit và cảnh báo integrity. Không giữ Order `COMPENSATING` chỉ vì C đã chuyển sang Reservation khác.

| Tình trạng | Hướng xử lý |
|---|---|
| Refund `SUCCEEDED`, mọi ghế không còn thuộc Reservation cũ | `reservationReleaseStatus = COMPLETED`. Order có thể `COMPENSATED` |
| Refund `SUCCEEDED`, còn ghế thuộc Reservation này nhưng chưa giải phóng được | `PARTIAL`. Giữ `COMPENSATING`. Tạo cảnh báo vận hành |
| Có `OWNED_BY_OTHER` | Ghi audit. Không đổi ghế của Reservation khác. Không tự để `PARTIAL` chỉ vì mismatch này |
| Sau can thiệp, không còn ghế thuộc Reservation cũ | Chuyển `PARTIAL` sang `COMPLETED` |

Điều kiện chuyển `PARTIAL` sang `COMPLETED`: tất cả Show Seat thuộc Reservation đã được xác minh không còn giữ quyền sở hữu bởi Reservation đó. `OWNED_BY_OTHER` được ghi audit và cảnh báo, nhưng không ngăn `COMPLETED` và không giữ Order ở trạng thái chưa hoàn tất.

Không tự chuyển `COMPENSATED` nếu còn ghế thuộc Reservation này chưa được giải phóng.

Ví dụ còn ghế chưa giải phóng được:

| Ghế | Kết quả |
|---|---|
| A | `RELEASED` |
| B | Còn thuộc Reservation, chưa giải phóng được |
| C | `ALREADY_AVAILABLE` |

Order ghi `reservationReleaseStatus = PARTIAL`. Protection có thể đã `RELEASED`. Reservation có thể đã `RELEASED` về mặt checkout. Ba thông tin này độc lập:

| Thông tin | Ý nghĩa |
|---|---|
| Protection `RELEASED` | Quyền bảo vệ checkout đã kết thúc. Không thể mở lại |
| Reservation `RELEASED` | Checkout đã kết thúc về mặt nghiệp vụ |
| `reservationReleaseStatus = PARTIAL` | Inventory cleanup vẫn còn ghế chưa được giải phóng |

Release `PARTIAL` được xử lý như sau:

1. Reservation ghi nhận kết quả theo từng Show Seat và lưu kết quả đã commit.
2. Ghế còn thuộc Reservation được giải phóng. Ghế đã thuộc Reservation khác không đổi.
3. Nếu đây là Resolve `RELEASE`, protection kết thúc `RELEASED` và không được mở lại.
4. Manual recovery là quy trình vận hành riêng. Người vận hành kiểm tra từng ghế còn thuộc Reservation này, chỉ xử lý ghế đó, và ghi kết quả kiểm toán. Ghế `OWNED_BY_OTHER` được điều tra, không bị đổi ownership.
5. Khi cleanup chuyển từ `PARTIAL` sang `COMPLETED`, Reservation phát domain event qua Outbox. Order nhận event, xử lý idempotent và cập nhật `reservationReleaseStatus`.

Không retry Resolve cuối cùng bằng một `Idempotency-Key` mới để mở lại Protection đã `RELEASED`. Timeout của lần Resolve đã gửi được retry bằng cùng key. Can thiệp sau `PARTIAL` không tạo protection mới và không đưa Reservation trở lại `RECONCILIATION_REQUIRED`.

Saga không được ở `COMPENSATING` vô thời hạn mà không có quy trình vận hành này.

Refund `UNKNOWN` không đưa Order sang `PAYMENT_RECONCILIATION_REQUIRED` và không mặc định gửi RSV-CMD-06. Ghế vẫn `HELD` vì Reservation đang `CHECKOUT_PENDING` hoặc Protection đang `ACTIVE`.

Saga chỉ gửi bước tiếp theo sau khi biết kết quả bước trước. Timeout REST không phải thất bại. Retry dùng cùng `Idempotency-Key`.

Phát vé là trạng thái riêng: `PENDING`, `ISSUED`, `FAILED`. `tickets.issuance-failed` không đổi Order khỏi `CONFIRMED`.

### 2.6. AnomalyInventoryCleanup

Payment Service sở hữu Payment Intent, Payment Attempt và `PaymentAnomalyRemediation`. Reservation Service sở hữu Show Seat và thực hiện Release. Order Service điều phối command tới Reservation. Payment không gọi Reservation. Checkout Saga không được mở lại sau khi finalization đã kết thúc.

Corrective Refund không đi qua Checkout Saga Outbox. Cleanup inventory sau Refund thuộc Order:

1. Payment Service ghi Outbox khi corrective Attempt có kết quả cuối cùng.
2. Order Service nhận event bằng Inbox và phân biệt event này với event của Payment Attempt thuộc Checkout Saga, bằng `anomalyId` và loại workflow.
3. Nếu corrective Refund `SUCCEEDED`, Order tạo hoặc cập nhật `AnomalyInventoryCleanup` được định danh bằng `anomalyId`.
4. Nếu Reservation còn giữ ghế, Order gửi Release hoặc Resolve `RELEASE`.
5. Nếu ghế đã được giải phóng, cleanup là `NOT_REQUIRED`. Không mở lại Protection.
6. Nếu Refund `FAILED` hoặc `UNKNOWN`, không Release. Với `UNKNOWN`, phải đối soát Attempt hiện tại trước khi tạo corrective Attempt khác.

| `AnomalyInventoryCleanup` | Ý nghĩa |
|---|---|
| `PENDING` | Refund đã thành công. Reservation còn giữ ghế, hoặc chưa xác nhận Release |
| `COMPLETED` | Reservation đã xác nhận không còn ghế thuộc Reservation này |
| `NOT_REQUIRED` | Ghế đã được giải phóng trước khi cleanup bắt đầu |

Trạng thái này thuộc công việc inventory anomaly. Nó không phải trạng thái Order mới.

| Tình trạng Checkout Saga | Cách xử lý |
|---|---|
| `RELEASE_COMMITTED` hoặc `EXPIRE_COMMITTED`, Reservation chưa Confirm | Giữ nguyên trạng thái Order và `checkoutFinalization`. Chỉ chạy `AnomalyInventoryCleanup` nếu Reservation chưa giải phóng ghế |
| `COMPENSATION_COMMITTED` | Giữ nguyên finalization. Tiếp tục Refund hoặc Release theo mục 2.5 nếu checkout compensation đang chạy |
| `CONFIRM_COMMITTED` hoặc Reservation đã `CONFIRMED` | Post-confirm financial anomaly. Manual review. Không gửi Release |
| Vẫn `OPEN` | Sau corrective Refund `SUCCEEDED`, Order commit quyết định kết thúc checkout trước khi gửi Release |

Khi Saga còn `OPEN` sau Capture bất thường đã Refund:

1. Không dùng `PAYMENT_FAILED`, vì Intent lúc này là `REFUNDED`.
2. Không dùng `CANCELLED`, vì tiền đã được Capture rồi hoàn.
3. Corrective Refund đã do `PaymentAnomalyRemediation` thực hiện. Checkout Saga không gửi Refund lần nữa.
4. Trong cùng Order DB transaction: `paymentAnomalyStatus = RESOLVED`, `activePaymentAnomalyId` được xóa, `refundStatus = SUCCEEDED`, `checkoutFinalization = COMPENSATION_COMMITTED`, `finalizationReason = NULL` và Order `COMPENSATING`. `reservationReleaseStatus` phản ánh inventory đã được Reservation xác nhận. Sau transaction này mới ghi Reservation Release command vào Outbox.
5. Order chuyển `COMPENSATING`. Không Confirm. Không phát vé. Không tạo Payment command checkout mới.
6. Nếu ghế còn thuộc Reservation, `reservationReleaseStatus = PENDING`, cleanup `PENDING`. Order gửi Release hoặc Resolve `RELEASE`.
7. Sau khi Reservation xác nhận không còn ghế thuộc Reservation cũ, `reservationReleaseStatus = COMPLETED`, cleanup `COMPLETED`. Order chuyển `COMPENSATED`.
8. Nếu ghế đã được giải phóng trước khi cleanup bắt đầu, `reservationReleaseStatus = COMPLETED`, cleanup `NOT_REQUIRED`. Order chuyển `COMPENSATED` sau khi hai điều kiện `refundStatus = SUCCEEDED` và `reservationReleaseStatus = COMPLETED` cùng đúng.
9. Nếu Release trả `PARTIAL`, `reservationReleaseStatus = PARTIAL`, cleanup vẫn `PENDING`. Order giữ `COMPENSATING` cho đến khi manual recovery hoàn tất.

`COMPENSATED` ở đây là kết quả nghiệp vụ: đã thu tiền, đã hoàn tiền, đã giải phóng ghế, không phát vé. Refund vẫn thuộc anomaly workflow. Compensation checkout thông thường vẫn gửi Refund qua Saga như mục 2.5.

| Tình trạng Reservation | `reservationReleaseStatus` | `AnomalyInventoryCleanup` |
|---|---|---|
| Chưa giải phóng, đang chờ Release | `PENDING` | `PENDING` |
| Đã xác nhận không còn ghế thuộc Reservation cũ | `COMPLETED` | `COMPLETED` |
| Đã giải phóng trước khi cleanup bắt đầu | `COMPLETED` | `NOT_REQUIRED` |
| Còn ghế thuộc Reservation cũ chưa cleanup được | `PARTIAL` | `PENDING` |

`NOT_REQUIRED` nghĩa là không cần hành động cleanup mới. `COMPLETED` của `reservationReleaseStatus` nghĩa là inventory đã được xác minh không còn thuộc Reservation cũ. `PARTIAL` tiếp tục dùng manual recovery ở mục 2.5. Order chỉ vào `COMPENSATED` khi `refundStatus = SUCCEEDED` và `reservationReleaseStatus = COMPLETED`.

Khi Reservation đang `RECONCILIATION_REQUIRED`, Order vẫn tuân thủ guard mục 1.4. Resolve `RELEASE` chỉ mang `expectedReconciliationId` đúng khi còn reconciliation `PENDING`. Kết quả Refund không được dùng để đóng một reconciliation khác chưa được xử lý.

### 2.7. Anomaly gate trên Checkout Saga

Payment Service là nơi thực thi guard cuối cùng trên Payment Intent. Checkout Saga phải theo dõi Anomaly để Order không tiếp tục checkout dựa trên trạng thái tài chính chưa xác minh.

| Field | Ý nghĩa |
|---|---|
| `activePaymentAnomalyId` | Anomaly đang chặn checkout. Vắng mặt khi không có Anomaly `OPEN` |
| `paymentAnomalyStatus` | `NONE`, `OPEN` hoặc `RESOLVED` |

Luồng:

1. Payment Service tạo Anomaly và phát `payment.anomaly-opened` qua Outbox.
2. Order nhận bằng Inbox, ghi `activePaymentAnomalyId` và `paymentAnomalyStatus = OPEN` cho `paymentIntentId` tương ứng.
3. Trong thời gian Anomaly `OPEN`, Order không tạo Payment command thông thường mới trên Intent đó. Order cũng không Confirm, Release hoặc Expire dựa trên trạng thái Payment cũ.
4. Nếu command thông thường đến Payment khi Anomaly đã `OPEN`, Payment từ chối bằng `PAYMENT_INTENT_ANOMALY_OPEN`. Kết quả này không tạo Payment Attempt `FAILED` và không làm Order vào `PAYMENT_FAILED`.
5. Khi remediation hoàn tất, Payment phát event kết quả cuối cùng. Event phải chứa `anomalyId` và `paymentIntentId`. Order chỉ xử lý resolved event khi `anomalyId` khớp `activePaymentAnomalyId`. Sau khi resolve đúng Anomaly, Order xóa `activePaymentAnomalyId` và đặt `paymentAnomalyStatus = RESOLVED`. Event resolved cũ không được xóa gate của một Anomaly mới.
6. Mỗi Payment Intent có tối đa một Anomaly `OPEN` tại một thời điểm.

Payment Service không thực hiện operation tài chính thông thường sau khi Anomaly đã được mở, kể cả khi Order chưa kịp nhận `payment.anomaly-opened`. Kafka event không phải serialization boundary giữa Anomaly và checkout finalization.

### 2.8. CheckoutDecisionPermit

GET trạng thái Payment Intent không đủ, vì Anomaly vẫn có thể mở ngay sau khi GET trả kết quả. Trước khi Order commit Confirm, Release hoặc Expire, Payment Service phải cấp `CheckoutDecisionPermit`.

| Thành phần | Trách nhiệm |
|---|---|
| Payment Service | Kiểm tra Intent, Anomaly và trạng thái tài chính dưới cùng cơ chế đồng bộ trên Payment Intent |
| `CheckoutDecisionPermit` | Quyền tiếp tục một quyết định checkout dựa trên trạng thái Payment đã xác minh. Permit mang fencing token hoặc version của Intent |
| Order Service | Chỉ commit Confirm, Release hoặc Expire khi có permit hợp lệ |

| Kết quả cạnh tranh | Hành vi bắt buộc |
|---|---|
| Anomaly `OPEN` thắng trước | Payment không cấp permit. Order không commit finalization và không gửi Reservation command |
| Permit thắng trước | Order được commit quyết định tương ứng. Anomaly phát hiện sau đó đi theo `PaymentAnomalyRemediation`, không tự mở lại finalization |

Cấp permit và mở Anomaly được serialize trên cùng Payment Intent. Retry permit dùng cùng `Idempotency-Key`, kể cả khi Order timeout sau khi Payment đã cấp permit.

Với late Capture `SUCCEEDED` khi checkout chưa Confirm:

- Không tiếp tục Capture hoặc Confirm checkout.
- Chờ corrective Refund thành công.
- Nếu finalization còn `OPEN`, đóng gate và commit `COMPENSATION_COMMITTED` trong cùng transaction, rồi xử lý Release theo mục 2.6.
- Nếu finalization đã terminal và Reservation chưa Confirm, giữ nguyên finalization và chỉ xử lý cleanup.

Nếu Payment command đã commit trước khi Anomaly mở, command đó vẫn phải được xử lý. Command mới sau Anomaly `OPEN` bị chặn.

### 2.9. Post-confirm financial anomaly

`AnomalyInventoryCleanup` chỉ áp dụng khi Reservation chưa `CONFIRMED`. Reservation không có transition `CONFIRMED` → `RELEASED`.

Nếu Order đã commit `CONFIRM_COMMITTED`, Reservation đã `CONFIRMED`, hoặc Order đã `CONFIRMED` và Ticket có thể đã được phát:

- Không tự gửi Release hoặc Resolve `RELEASE`.
- Không đảo Order khỏi `CONFIRMED` trong MVP.
- Không mở lại Checkout Saga.
- Corrective Refund vẫn thuộc `PaymentAnomalyRemediation`.
- Hiệu lực vé, thu hồi vé và xử lý tiền sau Confirm được đưa vào manual review.

CHK-03 giữ nguyên: phát vé sau `order.confirmed`. Phát vé thất bại không đưa Order sang compensation.

## 3. Payment Intent

`UNKNOWN` thuộc Attempt. `REQUIRES_RECONCILIATION` thuộc Intent. `UNKNOWN` không phải `FAILED`.

Một Intent chỉ có tối đa một Payment operation chưa kết thúc tại một thời điểm. Không gửi Capture khi Authorize chưa có kết quả cuối. Không gửi Void khi Capture chưa có kết quả cuối. Không gửi Refund khi Intent chưa `CAPTURED` hoặc đang có operation khác.

```mermaid
stateDiagram-v2
    [*] --> CREATED
    CREATED --> PROCESSING: Authorize
    PROCESSING --> AUTHORIZED: Authorize thành công
    PROCESSING --> FAILED: Authorize thất bại xác định
    PROCESSING --> REQUIRES_RECONCILIATION: Authorize UNKNOWN
    AUTHORIZED --> CAPTURE_PROCESSING: Capture
    CAPTURE_PROCESSING --> CAPTURED: Capture thành công
    CAPTURE_PROCESSING --> AUTHORIZED: Capture thất bại, authorization còn
    CAPTURE_PROCESSING --> REQUIRES_RECONCILIATION: Capture UNKNOWN
    AUTHORIZED --> VOID_PENDING: Void
    VOID_PENDING --> VOIDED: Void thành công
    VOID_PENDING --> AUTHORIZED: Void thất bại, authorization còn
    VOID_PENDING --> REQUIRES_RECONCILIATION: Void UNKNOWN
    CAPTURED --> REFUND_PENDING: Refund
    REFUND_PENDING --> REFUNDED: Refund thành công
    REFUND_PENDING --> CAPTURED: Refund thất bại
    REFUND_PENDING --> REQUIRES_RECONCILIATION: Refund UNKNOWN
    REQUIRES_RECONCILIATION --> AUTHORIZED: Đối soát Authorize thành công, hoặc Capture thất bại, hoặc Void thất bại
    REQUIRES_RECONCILIATION --> CAPTURED: Đối soát Capture thành công, hoặc Refund thất bại
    REQUIRES_RECONCILIATION --> FAILED: Đối soát Authorize thất bại
    REQUIRES_RECONCILIATION --> VOIDED: Đối soát Void thành công
    REQUIRES_RECONCILIATION --> REFUNDED: Đối soát Refund thành công
    FAILED --> REQUIRES_RECONCILIATION: Late event mâu thuẫn
    AUTHORIZED --> REQUIRES_RECONCILIATION: Late event Capture mâu thuẫn
    VOIDED --> REQUIRES_RECONCILIATION: Late event Void mâu thuẫn
    VOIDED --> REQUIRES_RECONCILIATION: Late Capture SUCCEEDED mâu thuẫn
    REFUNDED --> REQUIRES_RECONCILIATION: Late event Refund mâu thuẫn
    AUTHORIZED --> VOID_PENDING: Corrective Void sau anomaly
    CAPTURED --> REFUND_PENDING: Corrective Refund sau anomaly
```

| Payment Attempt result | Intent | Order làm gì với Reservation |
|---|---|---|
| Authorize `SUCCEEDED` | `AUTHORIZED` | `CONTINUE_PROTECTED` nếu có reconciliation `PENDING`, rồi xem `cancellationRequested` ở mục 2.1 |
| Authorize `FAILED` | `FAILED` | Resolve `RELEASE` trực tiếp cho `protectionId` nếu Protection `ACTIVE`. Đóng reconciliation `PENDING` hiện tại trong cùng lệnh |
| Capture `SUCCEEDED` | `CAPTURED` | Resolve `CONFIRM` cho `protectionId` nếu không hủy, hoặc `CONTINUE_PROTECTED` rồi `COMPENSATING` theo mục 2.1 |
| Capture `FAILED` | `AUTHORIZED` | `CONTINUE_PROTECTED` nếu có reconciliation `PENDING`, rồi Void. Chưa Release |
| Void `SUCCEEDED` | `VOIDED` | Resolve `RELEASE` cho `protectionId` |
| Void `FAILED` | `AUTHORIZED` | `CONTINUE_PROTECTED` nếu có reconciliation `PENDING`. Chưa Release. Void retry chỉ sau khi reconciliation đó `RESOLVED` |
| Refund `SUCCEEDED` | `REFUNDED` | Gửi Release, hoặc Resolve `RELEASE` cho `protectionId` nếu Reservation đang được bảo vệ |
| Refund `FAILED` | `CAPTURED` | Không Release |
| Refund `UNKNOWN` | `REQUIRES_RECONCILIATION` | Không Release. Không mặc định gửi Mark. Tiếp tục đối soát Refund |

`payment.reconciled` chỉ báo kết quả cho Order. Payment không gọi Reservation. Event của Attempt cũ không được điều khiển Attempt hiện tại.

| Loại event Payment | Xử lý |
|---|---|
| Event trùng, cùng `eventId` | Inbox bỏ qua |
| Event cũ nhưng kết quả khớp trạng thái Attempt đã lưu | Ghi nhận duplicate hoặc late event. Không đổi workflow |
| Event cũ mâu thuẫn kết quả đã đối soát | Không điều khiển Attempt hiện tại. Payment Service mở anomaly case và bảo vệ Payment Intent |
| Event đúng Attempt hiện tại | Xử lý theo State Machine |

Khi phát hiện event mâu thuẫn:

- Không ghi đè trạng thái terminal của Attempt cũ một cách tự động.
- Không để event cũ điều khiển Checkout Saga hiện tại.
- Payment Service mở một anomaly hoặc reconciliation case.
- Tạm ngăn các Payment operation mới có thể làm thay đổi nghĩa vụ tài chính trên Intent đó cho đến khi xác định được trạng thái thực tế.
- Đối chiếu với nguồn dữ liệu có thẩm quyền của provider.
- Nếu phát hiện authorization hoặc capture thực sự tồn tại, thực hiện nhánh xử lý tương ứng. Không coi Attempt cũ đã `FAILED` chỉ vì kết quả nội bộ trước đó.

`REQUIRES_RECONCILIATION` được dùng làm trạng thái bảo vệ Intent trong quá trình xác minh anomaly. Không thêm trạng thái Order và không mở lại checkout finalization.

| Bước | Payment Intent | Payment Attempt | Anomaly |
|---|---|---|---|
| Phát hiện conflicting event | `REQUIRES_RECONCILIATION` | Giữ nguyên lịch sử | `OPEN` |
| Provider xác nhận Authorize thành công | `AUTHORIZED` | Attempt cũ không đổi | Chờ corrective Void |
| Corrective Void thành công | `VOIDED` | Tạo Attempt mới cho Void | `RESOLVED` |
| Provider xác nhận Capture thành công | `CAPTURED` | Attempt cũ không đổi | Chờ corrective Refund |
| Corrective Refund thành công | `REFUNDED` | Tạo Attempt mới cho Refund | `RESOLVED` |
| Provider xác nhận không có nghĩa vụ tài chính | Khôi phục theo bảng xác minh bên dưới | Attempt cũ không đổi | `RESOLVED` sau khi Intent đã khớp provider |

Sau khi đối chiếu với provider, anomaly được xử lý bằng `PaymentAnomalyRemediation` độc lập với Checkout Saga:

- Có `anomalyId` và trạng thái xử lý riêng.
- Chỉ thực hiện corrective operation sau khi xác minh trạng thái có thẩm quyền của provider.
- Cho phép Void hoặc Refund trong trường hợp được xác minh, kể cả khi checkout đã có finalization terminal.
- Không mở lại Protection, Reservation hay Checkout Saga.
- Mọi corrective operation có idempotency và audit riêng.
- Payment Service cập nhật trạng thái tài chính hiện tại của Intent theo kết quả xác minh, nhưng giữ lịch sử Attempt cũ bất biến.
- Intent phản ánh trạng thái tài chính thực tế đã được xác minh với provider.
- Attempt lịch sử không bị sửa kết quả cũ.
- Corrective Void hoặc Refund tạo Attempt mới, liên kết với `anomalyId`.
- Corrective Attempt có idempotency riêng.
- Không gửi các corrective operation này qua Checkout Saga Outbox. Chúng thuộc workflow `PaymentAnomalyRemediation`.
- Trong thời gian anomaly chưa giải quyết, Payment Intent không được tiếp nhận operation tài chính thông thường.
- Không tạo corrective Attempt mới khi corrective Attempt trước còn `UNKNOWN`.
- Retry cùng operation chỉ sau khi kết quả Attempt trước đã được xác định.
- Corrective Attempt vẫn liên kết với `anomalyId`, kể cả khi cần nhiều lần thử.
- Không mở lại Checkout Saga khi corrective operation `FAILED` hoặc `UNKNOWN`.

Corrective Attempt dùng cùng State Machine Payment Attempt:

| Corrective Attempt | Kết quả | Intent | Anomaly |
|---|---|---|---|
| `VOID` | `SUCCEEDED` | `VOIDED` | `RESOLVED` |
| `VOID` | `FAILED` | `AUTHORIZED` | `OPEN`. Retry hoặc vận hành |
| `VOID` | `UNKNOWN` | `REQUIRES_RECONCILIATION` | `OPEN`. Đối soát Attempt Void hiện tại |
| `REFUND` | `SUCCEEDED` | `REFUNDED` | `RESOLVED` |
| `REFUND` | `FAILED` | `CAPTURED` | `OPEN`. Retry hoặc vận hành |
| `REFUND` | `UNKNOWN` | `REQUIRES_RECONCILIATION` | `OPEN`. Đối soát Attempt Refund hiện tại |

| Operation bị mâu thuẫn | Kết quả provider | Hướng xử lý |
|---|---|---|
| Authorize | Thực sự `SUCCEEDED` | Void authorization |
| Capture | Thực sự `SUCCEEDED` | Corrective Refund, bất kể ghế còn thuộc Reservation hay đã được giải phóng |
| Void | Provider xác nhận đã Void | Cập nhật trạng thái tài chính thực tế, đóng anomaly |
| Void | Provider xác nhận authorization vẫn còn | Tiếp tục remediation bằng Void |
| Refund | Provider xác nhận đã Refund | Ghi nhận Refund thành công, đóng anomaly |
| Refund | Provider xác nhận Refund chưa thành công | Tiếp tục remediation hoặc can thiệp vận hành |
| Bất kỳ | Không có nghĩa vụ tài chính | Khôi phục Intent theo kết quả có thẩm quyền của provider, rồi đóng anomaly. Checkout `RELEASE_COMMITTED` không bị mở lại. Checkout `OPEN` được tiếp tục theo trạng thái tài chính đã xác minh |

Khi provider xác nhận Capture thực tế đã thành công sau Attempt mâu thuẫn, khoản tiền đó là Capture ngoài kết quả checkout đã được xác nhận. PaymentAnomalyRemediation tạo corrective Refund Attempt mới, liên kết với `anomalyId`. Inventory không quyết định có hoàn tiền hay không.

| Tình trạng ghế | Xử lý |
|---|---|
| Ghế vẫn thuộc Reservation, kể cả `RECONCILIATION_REQUIRED` với Protection `ACTIVE` | Giữ ghế đến khi Refund thành công. Sau đó Order điều phối `AnomalyInventoryCleanup` theo mục 2.6 |
| Ghế đã được giải phóng | Refund. Cleanup `NOT_REQUIRED`. Không mở lại Reservation hoặc Protection |

Payment Service phát event kết quả corrective Attempt qua Outbox. Order Service nhận event, tạo cleanup nếu Refund `SUCCEEDED`, rồi gửi Release khi còn ghế. Payment không gọi Reservation.

Order không chuyển `CONFIRMED`. Không phát vé. Không mở lại Checkout Saga.

Khi provider xác nhận không có nghĩa vụ tài chính mới, Intent được đặt lại như sau. Lịch sử Attempt giữ nguyên. Trạng thái Checkout Saga không đổi.

| Trạng thái trước anomaly | Kết quả xác minh | Trạng thái Intent sau xác minh |
|---|---|---|
| `FAILED` | Authorize không thành công | `FAILED` |
| `AUTHORIZED` | Capture không thành công, authorization còn | `AUTHORIZED` |
| `VOIDED` | Provider xác nhận đã Void | `VOIDED` |
| `REFUNDED` | Provider xác nhận đã Refund | `REFUNDED` |

Attempt history giữ bất biến. Kết quả xác minh được lưu vào anomaly record riêng. Anomaly phải có trạng thái kết thúc và quy trình audit. Chặn operation trên Intent chưa phải là xử lý hoàn tất. Finalization của checkout không chặn vĩnh viễn corrective Void hoặc Refund. Với MVP dùng simulated provider, remediation là quy trình vận hành thủ công.

Quy tắc này áp dụng cho Authorize, Capture, Void và Refund, vì late event mâu thuẫn có thể ảnh hưởng đến tiền thật.

Capture timeout: không tạo Attempt Capture mới. Tra cứu Intent hoặc chờ event.

## 4. Payment Attempt

Mỗi Attempt có state machine riêng. Đối soát cập nhật Attempt trước, rồi mới cập nhật Intent. Lịch sử Attempt không bị ghi đè bằng trạng thái Intent.

Mỗi Attempt giữ `operation`, `attemptNumber`, provider reference và trạng thái cuối cùng sau reconciliation.

```mermaid
stateDiagram-v2
    [*] --> PROCESSING: Bắt đầu operation
    PROCESSING --> SUCCEEDED: Kết quả thành công
    PROCESSING --> FAILED: Thất bại xác định
    PROCESSING --> UNKNOWN: Chưa xác định
    UNKNOWN --> SUCCEEDED: Đối soát thành công
    UNKNOWN --> FAILED: Đối soát thất bại
    SUCCEEDED --> [*]
    FAILED --> [*]
```

| Attempt | Từ | Đến | Intent tương ứng |
|---|---|---|---|
| Bất kỳ | Không có | `PROCESSING` | Intent chuyển sang trạng thái đang xử lý của operation đó |
| Bất kỳ | `PROCESSING` | `SUCCEEDED` | Intent theo bảng operation thành công |
| Bất kỳ | `PROCESSING` | `FAILED` | Intent theo bảng operation thất bại |
| Bất kỳ | `PROCESSING` | `UNKNOWN` | Intent `REQUIRES_RECONCILIATION` |
| Bất kỳ | `UNKNOWN` | `SUCCEEDED` hoặc `FAILED` | Intent theo kết quả đối soát ở mục 3 |

`UNKNOWN` không phải `FAILED`. Timeout của provider làm Attempt `UNKNOWN`, không làm Attempt `FAILED`.

## 5. Phối hợp trạng thái

| Bước | Reservation | Ghế | Order | Payment |
|---|---|---|---|---|
| Giữ ghế | `ACTIVE` | `HELD` | Chưa có | Chưa có |
| Start checkout | `CHECKOUT_PENDING` | `HELD` | `PENDING_PAYMENT` | Chưa có |
| Authorize thành công | `CHECKOUT_PENDING` | `HELD` | `PAYMENT_PROCESSING` | `AUTHORIZED` |
| Authorize hoặc Capture `UNKNOWN` | `RECONCILIATION_REQUIRED` sau Mark | `HELD` | `PAYMENT_RECONCILIATION_REQUIRED` | `REQUIRES_RECONCILIATION` |
| Hủy khi Payment `UNKNOWN` | `RECONCILIATION_REQUIRED` | `HELD` | `PAYMENT_RECONCILIATION_REQUIRED`, `cancellationRequested` | `REQUIRES_RECONCILIATION` |
| Authorize đối soát thành công, không hủy | `RECONCILIATION_REQUIRED` sau `CONTINUE_PROTECTED` | `HELD` | `PAYMENT_PROCESSING` | `AUTHORIZED` hoặc `CAPTURE_PROCESSING` |
| Authorize đối soát thành công, có hủy | `RECONCILIATION_REQUIRED` sau `CONTINUE_PROTECTED` | `HELD` | `PAYMENT_PROCESSING` để Void | `AUTHORIZED` |
| Authorize đối soát thất bại, Protection `ACTIVE` | Chờ Resolve `RELEASE` trực tiếp | `HELD` | Chờ Reservation xác nhận | `FAILED` |
| Capture đối soát thất bại | `RECONCILIATION_REQUIRED` sau `CONTINUE_PROTECTED` | `HELD` | `PAYMENT_PROCESSING` để Void | `AUTHORIZED` |
| Void `UNKNOWN` | `RECONCILIATION_REQUIRED` sau Mark mới | `HELD` | `PAYMENT_RECONCILIATION_REQUIRED` | `REQUIRES_RECONCILIATION` |
| Void đối soát thành công | Chờ Resolve `RELEASE` | `HELD` | Chờ Reservation xác nhận | `VOIDED` |
| Void đối soát thất bại | `RECONCILIATION_REQUIRED` sau `CONTINUE_PROTECTED` | `HELD` | Chưa release | `AUTHORIZED` |
| Capture thành công, không hủy, chưa qua Mark | Chờ Confirm | `HELD` | `CONFIRM_COMMITTED`. Chờ `reservation.confirmed` | `CAPTURED` |
| Capture thành công sau `CONTINUE_PROTECTED`, không hủy | Protection `ACTIVE`, không cần reconciliation `PENDING` | `HELD` | `CONFIRM_COMMITTED`. Chờ Resolve `CONFIRM` cho `protectionId` | `CAPTURED` |
| Capture thành công sau yêu cầu hủy | Không Confirm. `CONTINUE_PROTECTED` nếu còn `PENDING` | `HELD` | `COMPENSATION_COMMITTED`. `COMPENSATING` | `CAPTURED` |
| Late Capture được xác nhận, Saga còn `OPEN`, Reservation vẫn giữ ghế | Giữ ghế đến khi corrective Refund thành công. Sau đó Release hoặc Resolve `RELEASE` | `HELD` rồi về `AVAILABLE` nếu ghế còn thuộc Reservation | Commit `COMPENSATION_COMMITTED` trước Release. `COMPENSATING` rồi `COMPENSATED`. Cleanup `COMPLETED` | `CAPTURED` rồi `REFUNDED` |
| Late Capture được xác nhận, finalization đã terminal, Reservation đã Release | Không mở lại Protection | `AVAILABLE` hoặc ghế của Reservation khác không đổi | Order và `checkoutFinalization` giữ nguyên. Cleanup `NOT_REQUIRED` | `CAPTURED` rồi `REFUNDED` |
| Confirm đã commit, Reservation chưa trả kết quả | Có thể đã `CONFIRMED` | Có thể đã `BOOKED` | Chưa `CONFIRMED`. Hủy bị từ chối | `CAPTURED` |
| Confirm xong | `CONFIRMED` | `BOOKED` | `CONFIRMED` | `CAPTURED` |
| Authorize thất bại, đã an toàn, không hủy | `RELEASED` | `AVAILABLE` | `PAYMENT_FAILED` | `FAILED` |
| Capture thất bại, Void xong, không hủy | `RELEASED` | `AVAILABLE` | `PAYMENT_FAILED` | `VOIDED` |
| Hủy xong khi Payment an toàn | `RELEASED` | Ghế còn thuộc Reservation về `AVAILABLE` | `CANCELLED` sau khi Reservation xác nhận | An toàn |
| Refund xong, ghế chưa giải phóng | Chờ release | `HELD` | `COMPENSATING` | `REFUNDED` |
| Compensation hoàn tất | `RELEASED` | Ghế còn thuộc Reservation về `AVAILABLE` | `COMPENSATED` | `REFUNDED` |
| Release còn ghế thuộc Reservation chưa giải phóng được | Reservation và Protection có thể đã `RELEASED`. Protection không mở lại | Ghế còn thuộc Reservation cũ chờ recovery | Giữ `COMPENSATING`, `reservationReleaseStatus = PARTIAL`, cảnh báo | Không đổi |
| Release gồm `RELEASED`, `ALREADY_AVAILABLE` và `OWNED_BY_OTHER` | Protection `RELEASED` nếu đã Resolve | Ghế của Reservation khác không đổi. Ghi audit | `COMPLETED` nếu không còn ghế thuộc Reservation cũ | Không đổi |
| Hủy khi đang thanh toán | Giữ nguyên | `HELD` | `CANCEL_PENDING` | Đang xử lý |
| Capture xong nhưng mất ghế | Không `CONFIRMED` | Không đủ ghế thuộc Reservation | `COMPENSATING` | `CAPTURED` |
| Refund `UNKNOWN` khi Protection `ACTIVE` | Không Mark thêm. Protection vẫn `ACTIVE` | `HELD` | `COMPENSATING`. Theo dõi reconciliation Refund | `REQUIRES_RECONCILIATION` |
| Refund `UNKNOWN` khi Reservation `CHECKOUT_PENDING` | Không tự giải phóng | `HELD` | `COMPENSATING`. Chờ kết quả Refund | `REQUIRES_RECONCILIATION` |
| Đến hạn khi `CHECKOUT_PENDING`, Protection chưa `ACTIVE` | Không tự hết hạn | `HELD` | Order đánh giá Payment. Expire chỉ khi `cancellationRequested = false` | Order biết trạng thái |
| Cancel đã tiếp nhận, sau đó Payment `VOIDED` và deadline đến | Chờ Release | `HELD` | `RELEASE_COMMITTED`. Không Expire | `VOIDED` |
| Cancel đã tiếp nhận, Payment `CAPTURED`, deadline đến | Không Release ngay | `HELD` | `COMPENSATION_COMMITTED`. Refund rồi mới Release | `CAPTURED` |
| Mark `R2` bị từ chối khi `P1` đã `ACTIVE` | `RECONCILIATION_REQUIRED`. `P1` vẫn `ACTIVE` | Ghế còn thuộc Reservation vẫn `HELD` | Không tạo record `R2`. Không `CONTINUE_PROTECTED` bằng `R2` | Theo kết quả Capture hoặc Void |
| Đến hạn khi Protection `ACTIVE` | Không đổi | `HELD` | Xử lý Payment và kết quả cuối | Theo operation hiện tại |
| Reservation xác nhận expire trước Protection | `EXPIRED` | `AVAILABLE` | `EXPIRED` sau `EXPIRE_COMMITTED` | An toàn |
| Cancel và Expire cùng lúc khi `PENDING_PAYMENT` | Giữ ghế đến khi một nhánh thắng | `HELD` | Chỉ một finalization được commit | An toàn |
| Đối soát thất bại sau Protection, hết hạn đã qua | `RELEASED` | `AVAILABLE` | `PAYMENT_FAILED` hoặc `CANCELLED` | An toàn |

## 6. Race condition

| Tình huống | Xử lý |
|---|---|
| Expiry worker và Reservation `ACTIVE` chưa checkout | Release chỉ khi ghế vẫn thuộc Reservation đó và quá `expires_at` |
| Start Checkout và Expiry Worker | Cả hai khóa Reservation và tập Show Seat theo thứ tự nhất quán. Expiry commit trước thì Start Checkout bị từ chối vì hold hết hạn. Start Checkout commit trước thì worker thấy `CHECKOUT_PENDING` và không giải phóng ghế |
| Payment failure và deadline event | Cả hai serialize trên Saga. Transaction thắng quyết định `RELEASE_COMMITTED` hoặc `EXPIRE_COMMITTED`. Nhánh thua không ghi đè finalization đã commit |
| Expiry worker và `CHECKOUT_PENDING` | Không tự release. Reservation phát `reservation.hold-deadline-reached`. Order đánh giá Payment |
| Order không xử lý deadline event | Cảnh báo vận hành. Ghế vẫn `HELD` cho đến khi Order xử lý |
| Expiry worker và `RECONCILIATION_REQUIRED` | Không release chỉ vì hết giờ |
| Order đang Capture sau đối soát, `expires_at` đã qua | Reservation vẫn `RECONCILIATION_REQUIRED`. Worker không giải phóng ghế |
| Hủy rồi Payment `UNKNOWN` | Saga giữ `cancellationRequested`. Đối soát xong không tự Capture |
| Payment operation đã đối soát, checkout còn operation khác | Order gửi `CONTINUE_PROTECTED`. Reconciliation cũ thành `RESOLVED`. Protection vẫn `ACTIVE` |
| `CONTINUE_PROTECTED` timeout | Retry cùng `Idempotency-Key`. Reservation trả kết quả đã lưu. Order chỉ gửi Mark mới sau khi biết reconciliation trước đã `RESOLVED` |
| Capture `UNKNOWN` sau khi Authorize đã đối soát | Chỉ sau khi `CONTINUE_PROTECTED` được xác nhận. Tạo `reconciliationId` mới trong cùng `protectionId` |
| Capture `UNKNOWN` đối soát `FAILED`, rồi Void `UNKNOWN` | `CONTINUE_PROTECTED` cho reconciliation Capture trước. Chỉ Mark reconciliation Void sau khi bản ghi Capture đã `RESOLVED` |
| Void `UNKNOWN` đối soát `FAILED`, rồi Void retry | `CONTINUE_PROTECTED` đóng reconciliation Void hiện tại trước Attempt mới |
| Void `UNKNOWN` sau reconciliation trước | Tạo `reconciliationId` mới sau khi reconciliation trước đã `RESOLVED` |
| Authorize đối soát `FAILED` | Resolve `RELEASE` trực tiếp. Reconciliation `PENDING` được đóng cùng lệnh. Không gửi `CONTINUE_PROTECTED` trước |
| Event đối soát của Attempt cũ đến sau Attempt mới | Không điều khiển Attempt hiện tại. Nếu kết quả khớp thì ghi late event. Nếu mâu thuẫn thì Payment mở anomaly case và tạm chặn operation tài chính mới trên Intent |
| Cancel và Expire cùng lúc | Hai nhánh tranh chấp `checkoutFinalization`. Chỉ nhánh commit trước được gửi command |
| Cancel flag commit trước, deadline đến sau khi Payment `VOIDED` | Expire không thắng. Order đi `RELEASE_COMMITTED` |
| Cancel commit trước Authorize hoặc Capture | Không tạo Authorize hoặc Capture mới |
| Authorize hoặc Capture commit trước Cancel | Không bỏ command đã ghi Outbox. Xử lý kết quả rồi Void hoặc compensation |
| Expire commit cạnh tranh với Authorize | Serialize trên Order/Saga. Nếu `EXPIRE_COMMITTED` trước, không tạo Authorize. Nếu Authorize đã commit, Expire chờ kết quả Payment |
| Release commit cạnh tranh với Capture | Không Capture sau `RELEASE_COMMITTED`. Nếu Capture đã commit, Release chờ kết quả Payment |
| Mark bị từ chối vì ownership mismatch, Authorize sau đó `SUCCEEDED` | Không Capture. Void trước khi Release ghế còn thuộc Reservation |
| Mark bị từ chối sau Capture `UNKNOWN` → `SUCCEEDED` | `COMPENSATION_COMMITTED` và Refund. Không Void |
| Mark bị từ chối sau Capture `UNKNOWN` → `FAILED` | Void trước Release |
| Refund command khi chưa có `COMPENSATION_COMMITTED` | Bị chặn |
| `COMPENSATION_COMMITTED` | Cho phép Refund và đối soát Refund. Không bắt đầu Authorize hoặc Capture mới |
| `R1` đã `RESOLVED`, `R2` đang `PENDING`, event `R1` đến trùng | Không đóng `R2`. Không gửi Resolve dựa trên `R1` |
| Resolve cuối cùng với `expectedReconciliationId` sai | Reservation từ chối. Protection và reconciliation đang mở không đổi |
| Resolve cuối cùng khi không còn `PENDING` | Chỉ chấp nhận khi `expectedReconciliationId` vắng mặt |
| Resolve cuối cùng khi còn `PENDING` nhưng thiếu `expectedReconciliationId` | `409 EXPECTED_RECONCILIATION_MISMATCH` |
| Hủy và Confirm đến cùng lúc | Order serialize bằng optimistic locking trên `checkoutFinalization`. Chỉ một nhánh thắng theo thứ tự commit |
| Order đã commit `CONFIRM_COMMITTED`, Reservation response timeout, User Cancel | Cancel bị từ chối. Order retry Confirm cùng key |
| User Cancel commit trước `CONFIRM_COMMITTED` | Không gửi Confirm |
| Confirm khi `cancellationRequested = true` | Order không gửi Confirm và không gửi Resolve `CONFIRM` |
| Confirm từ caller không hợp lệ | Reservation từ chối. Không đổi ghế |
| Release `PARTIAL` trong compensation | Chỉ khi còn ghế thuộc Reservation này chưa giải phóng được. Reservation và Protection có thể đã `RELEASED`. Không mở lại Protection |
| Release hoặc Expire ngoài compensation gặp lỗi kỹ thuật | Rollback toàn bộ. Retry cùng key. Order chưa vào trạng thái terminal |
| Release gồm `RELEASED` + `ALREADY_AVAILABLE` + `OWNED_BY_OTHER` | Ghi audit. Không thay đổi ghế của Reservation khác. Có thể `COMPLETED` |
| Manual recovery sau `PARTIAL` | Quy trình vận hành riêng. Không retry Resolve bằng key mới. Order chỉ `COMPLETED` khi không còn ghế thuộc Reservation cũ |
| Retry Final Resolve cùng key, cùng payload sau khi Protection đã kết thúc | Trả kết quả cũ |
| Cùng `Idempotency-Key`, khác payload | `409 IDEMPOTENCY_KEY_REUSED` |
| Final Resolve bằng key mới sau khi Protection đã kết thúc | Từ chối |
| Caller không hợp lệ nhưng gửi lại key cũ | Từ chối xác thực. Không trả kết quả idempotency |
| Expiry worker và ghế đã thuộc Reservation mới | Worker cũ không đổi ghế |
| Confirm khi một ghế đã mất | Rollback toàn bộ. Không ghế nào thành `BOOKED` |
| Release khi một ghế đã thuộc Reservation khác | Chỉ giải phóng ghế còn thuộc Reservation này. Ghi nhận mismatch |
| Mark timeout | Order retry cùng `Idempotency-Key` và cùng `reconciliationId` |
| `payment.reconciled` đến trước phản hồi Mark | Order lưu kết quả. Chưa gửi Resolve. Retry Mark đến khi biết Mark đã được tiếp nhận |
| Resolve khi chưa có Mark | `409 RECONCILIATION_NOT_REQUIRED` |
| Retry Mark cùng key sau khi đã Resolve | Trả kết quả idempotent ban đầu |
| Mark mới cho `reconciliationId` đã giải quyết | `409 RECONCILIATION_ALREADY_RESOLVED`. Không mở lại |
| Resolve lặp cùng key sau khi Protection đã kết thúc | Trả kết quả đã lưu. Không đánh giá lại transition |
| Resolve key mới sau khi Protection đã kết thúc | `409 PROTECTION_ALREADY_FINALIZED`. Không mở lại |
| Event Kafka trùng | Inbox bỏ qua theo `eventId` |
| REST timeout | Không kết luận thất bại. Tra cứu hoặc retry cùng key |
| Event corrective Refund `SUCCEEDED` đến trùng | Inbox bỏ qua. Không tạo cleanup thứ hai cho cùng `anomalyId`. Không gửi Release lần nữa nếu cleanup đã `COMPLETED` hoặc `NOT_REQUIRED` |
| Anomaly cleanup cạnh tranh với Release của checkout | Nếu Reservation đã `RELEASED`, cleanup thành `NOT_REQUIRED`. Nếu ghế còn thuộc Reservation, chỉ một lệnh Release hoặc Resolve `RELEASE` được gửi cho cùng lần cleanup |
| Corrective Refund `UNKNOWN` trong lúc Reservation còn giữ ghế | Không Release. Đối soát Attempt Refund hiện tại. Không tạo Attempt mới |
| Late Capture `SUCCEEDED` sau Intent `VOIDED`, Reservation đang `RECONCILIATION_REQUIRED` với `R2` `PENDING` | Giữ ghế đến khi Refund thành công. Resolve `RELEASE` phải mang `expectedReconciliationId` khớp `R2`. Không đóng reconciliation khác |
| Anomaly mở cạnh tranh với Payment command | Payment không thực hiện operation thông thường sau khi Anomaly đã mở, kể cả khi Order chưa nhận `payment.anomaly-opened`. Nếu command đã commit trước Anomaly, command đó vẫn được xử lý |
| Anomaly `OPEN` cạnh tranh với Confirm, Release hoặc Expire | Order phải có `CheckoutDecisionPermit` hợp lệ. Nếu Anomaly `OPEN` thắng trước, Payment không cấp permit. Order không commit finalization |
| Permit timeout sau khi Payment đã cấp | Retry cùng `Idempotency-Key`. Payment trả permit đã cấp. Không cấp permit thứ hai cho cùng quyết định |

## 7. Lỗi

| Mã | HTTP | Retry | Ý nghĩa |
|---|---|---|---|
| `RESERVATION_HOLD_EXPIRED` | 409 | Không | Hold đã hết trước checkout |
| `SEAT_OWNERSHIP_LOST` | 409 | Không | Có ghế không còn thuộc Reservation. Confirm không được thực hiện một phần |
| `RESERVATION_ORDER_MISMATCH` | 409 | Không | `orderId` không khớp |
| `RECONCILIATION_NOT_REQUIRED` | 409 | Không | Resolve đến khi chưa có Mark |
| `RECONCILIATION_ALREADY_RESOLVED` | 409 | Không | Mark mới cho lần đối soát đã xong |
| `RECONCILIATION_ALREADY_PENDING` | 409 | Không | Saga đang có reconciliation khác chưa giải quyết |
| `EXPECTED_RECONCILIATION_MISMATCH` | 409 | Không | Resolve cuối cùng thiếu hoặc không mang đúng `reconciliationId` đang `PENDING`, hoặc gửi field này khi không còn `PENDING` |
| `CALLER_NOT_AUTHORIZED` | 401 hoặc 403 | Không | Caller không phải Order Service hợp lệ |
| `PROTECTION_ALREADY_FINALIZED` | 409 | Không | Key mới sau khi Protection đã `CONFIRMED` hoặc `RELEASED` |
| `CANCEL_REJECTED_FINALIZATION_COMMITTED` | 409 | Không | Hủy đến sau khi Saga đã commit quyết định kết thúc checkout |
| `PAYMENT_INTENT_ANOMALY_OPEN` | 409 | Không | Payment Intent đang có Anomaly `OPEN`. Không phải Payment Attempt `FAILED` |
| `CHECKOUT_DECISION_PERMIT_DENIED` | 409 | Không | Payment không cấp permit vì Anomaly `OPEN` hoặc trạng thái tài chính chưa xác minh |
| `RELEASE_BLOCKED_BY_PAYMENT_STATE` | Không phải lỗi HTTP của Reservation | Không | Order không gửi Release khi chưa xác minh Payment an toàn |
| `IDEMPOTENCY_KEY_REUSED` | 409 | Không | Cùng key, payload khác |
| Timeout hoặc `503` | 504 hoặc 503 | Có, cùng key | Kết quả có thể chưa xác định |
| Payment `UNKNOWN` | Không phải lỗi HTTP của Order | Không release | Cần đối soát |

Lỗi cần can thiệp vận hành: đối soát kéo dài, Void thất bại lặp lại, Refund thất bại hoặc Refund đối soát thất bại, deadline event không được Order xử lý, Release `PARTIAL`, Reservation mất ghế sau khi đã Capture, và event Payment cũ mâu thuẫn kết quả đã đối soát.

## 8. Test bắt buộc

| Test | Kết quả bắt buộc |
|---|---|
| Authorize `UNKNOWN` → `SUCCEEDED` → Capture `SUCCEEDED` | `R1` `RESOLVED`. Protection vẫn `ACTIVE`. Sau đó Confirm thành công |
| Authorize `UNKNOWN` → `SUCCEEDED` → Capture `UNKNOWN` → `SUCCEEDED` | `R1` và `R2` đóng đúng thứ tự. Confirm một lần |
| Authorize `UNKNOWN` → `SUCCEEDED` → Void `SUCCEEDED` | `R1` `RESOLVED`. Protection được Release cuối cùng |
| Capture `UNKNOWN` → `FAILED` → Void `UNKNOWN` | `R2` phải được `CONTINUE_PROTECTED` trước Mark `R3`. Không Release sớm |
| Capture `UNKNOWN` → `FAILED` → Void `UNKNOWN` → `SUCCEEDED` | Các reconciliation được xử lý lần lượt. Protection được Release cuối cùng |
| Void `UNKNOWN` → `FAILED` → Void retry | `R3` phải được đóng trước Attempt Void mới |
| Authorize `UNKNOWN` → `FAILED` | Final Resolve `RELEASE` đóng `R1` trực tiếp. Không gửi `CONTINUE_PROTECTED` trước |
| Capture `UNKNOWN` → `SUCCEEDED` và có yêu cầu hủy | `CONTINUE_PROTECTED` nếu còn `PENDING`. Refund xong mới Release protection |
| Refund `SUCCEEDED` và Reservation Release timeout | Order giữ `COMPENSATING` và retry an toàn |
| `CONTINUE_PROTECTED` timeout | Retry cùng key. Không tạo reconciliation mới trước khi xác định kết quả |
| Hủy và Confirm đồng thời | Chỉ một nhánh thắng theo thứ tự commit của `checkoutFinalization` |
| Order đã commit `CONFIRM_COMMITTED`, Reservation response timeout, User Cancel | Cancel bị từ chối. Order retry Confirm cùng key |
| User Cancel commit trước `CONFIRM_COMMITTED` | Không gửi Confirm |
| `R1` resolved, `R2` pending, event `R1` đến trùng | Không được đóng `R2` |
| Final Resolve với `expectedReconciliationId` sai | Request bị từ chối. Protection và `R2` không đổi |
| Confirm với `cancellationRequested = true` | Order không gửi Confirm |
| Reservation nhận Confirm từ caller không hợp lệ | Từ chối |
| Refund `UNKNOWN` trong Protection `ACTIVE` | Không Mark thêm vào Reservation. Ghế vẫn `HELD` |
| Refund `UNKNOWN` khi Reservation `CHECKOUT_PENDING` | Không tự giải phóng. Order chờ kết quả Refund |
| Release gồm `RELEASED` + `ALREADY_AVAILABLE` + `OWNED_BY_OTHER` | Ghi audit. Không thay đổi ghế của Reservation khác |
| Release `PARTIAL` trong compensation | Không nhả ghế của Reservation khác. Chỉ `PARTIAL` khi còn ghế thuộc Reservation này chưa giải phóng được |
| Release `PARTIAL` rồi manual recovery | Không mở lại Protection. Chỉ hoàn tất khi không còn ghế thuộc Reservation cũ |
| Retry Final Resolve cùng key, cùng payload sau khi Protection đã kết thúc | Trả kết quả cũ |
| Cùng `Idempotency-Key`, cùng payload | Trả kết quả đã lưu |
| Cùng `Idempotency-Key`, khác payload | `409 IDEMPOTENCY_KEY_REUSED` |
| Final Resolve bằng key mới sau khi Protection đã kết thúc | Từ chối |
| Caller không hợp lệ nhưng gửi lại key cũ | Từ chối xác thực |
| Cancel và Expire đồng thời khi `PENDING_PAYMENT` | Chỉ một nhánh thắng trên `checkoutFinalization`. Chỉ command của nhánh thắng được gửi |
| Deadline reached, Payment an toàn, Protection chưa `ACTIVE` | Commit `EXPIRE_COMMITTED` trước khi gửi Expire |
| Event cũ của Attempt đã `FAILED`, kết quả khớp | Ghi late event. Không đổi workflow hiện tại |
| Event cũ của Attempt đã `FAILED`, provider báo `SUCCEEDED` | Không điều khiển Saga mới. Payment Intent được đưa vào xử lý anomaly và không tiếp tục charge tùy tiện |
| Resolve cuối cùng khi không còn `PENDING` nhưng vẫn gửi `expectedReconciliationId` | Request bị từ chối |
| Release `PARTIAL` khi Reservation đã `RELEASED` | Chỉ trong compensation. Protection không mở lại. Cleanup ghế còn thuộc Reservation cũ tiếp tục bằng manual recovery |
| Expire commit cạnh tranh với Authorize command | Chỉ một lệnh được commit. Không Authorize sau `EXPIRE_COMMITTED` |
| Release commit cạnh tranh với Capture command | Không Capture sau `RELEASE_COMMITTED` |
| Payment Attempt đã `FAILED` nhưng provider phát late `SUCCEEDED` | Không điều khiển Saga mới. Payment Intent vào xử lý anomaly |
| Mark bị từ chối vì ownership mismatch, Authorize sau đó `SUCCEEDED` | Không Capture. Void trước khi Release ghế còn thuộc Reservation |
| `COMPENSATION_COMMITTED` với Refund và Authorize | Refund và reconciliation Refund được phép. Authorize hoặc Capture mới bị chặn |
| Cancel commit trước Authorize command | Không tạo Authorize |
| Cancel commit trước Capture command | Không tạo Capture |
| Payment command commit trước Cancel | Không âm thầm bỏ command đã ghi Outbox. Phải xử lý kết quả operation |
| Cancel đã được tiếp nhận, sau đó Payment `VOIDED` và deadline event đến | Release, không Expire |
| Expire commit trước Cancel request | Cancel bị từ chối |
| Mark đầu tiên bị từ chối sau Capture `UNKNOWN` → `SUCCEEDED` | Compensation và Refund, rồi Release thường. Không Void |
| Mark đầu tiên bị từ chối sau Capture `UNKNOWN` → `FAILED` | Void trước Release thường |
| Refund command khi chưa có `COMPENSATION_COMMITTED` | Bị chặn |
| Start Checkout chạy đồng thời với Expiry Worker | Chỉ một transition hợp lệ được commit |
| `R1` đã `RESOLVED`, `P1` `ACTIVE`; Mark `R2` bị từ chối | Giữ `RECONCILIATION_REQUIRED` và `P1` `ACTIVE`. Không tạo record `R2` |
| Trường hợp trên, Capture `SUCCEEDED` | Refund rồi Resolve `RELEASE` qua `P1`. Không Release thường |
| Mark đầu tiên bị từ chối, Capture `SUCCEEDED` | Refund rồi Release thường. Không dùng Resolve |
| Mark mới bị từ chối, Capture `FAILED`, Void `SUCCEEDED` | Resolve `RELEASE` bằng Protection cũ nếu tồn tại |
| Cancel + deadline + Payment `CAPTURED` | Compensation. Không `RELEASE_COMMITTED` |
| Capture reconciliation `SUCCEEDED` + Cancel + `R2` `PENDING` | `CONTINUE_PROTECTED` phải được xác nhận trước Refund |
| Late Authorize `SUCCEEDED` sau `RELEASE_COMMITTED` | Anomaly remediation cho phép Void mà không mở lại checkout |
| Late Capture `SUCCEEDED` sau `RELEASE_COMMITTED` | Anomaly remediation cho phép Refund mà không mở lại Protection |
| Hai request cùng key, cùng payload, gửi đồng thời | Chỉ một command được thực hiện. Cả hai nhận cùng kết quả |
| Hai request cùng key, khác payload, gửi đồng thời | Một request thắng. Request còn lại nhận `IDEMPOTENCY_KEY_REUSED` |
| Manual recovery hoàn tất cleanup | Reservation phát kết quả. Order cập nhật `reservationReleaseStatus = COMPLETED` |
| Cancel, Capture Attempt `FAILED`, Intent `AUTHORIZED` | Intent vẫn `AUTHORIZED`. Order Void trước khi Release |
| Cancel, Authorize Attempt `FAILED`, Intent `FAILED` | Commit `RELEASE_COMMITTED`, rồi Release |
| Late Authorize `SUCCEEDED` khi Intent `FAILED` và checkout đã `RELEASE_COMMITTED` | Intent vào `REQUIRES_RECONCILIATION`. Attempt cũ giữ `FAILED`. Sau khi provider xác nhận, Intent `AUTHORIZED`. Corrective Void tạo Attempt mới. Anomaly `RESOLVED` |
| Late Capture `SUCCEEDED` khi Intent `AUTHORIZED` | Intent vào `REQUIRES_RECONCILIATION`. Attempt cũ giữ nguyên. Sau khi provider xác nhận, Intent `CAPTURED`. Corrective Refund tạo Attempt mới. Anomaly `RESOLVED` |
| Late Capture `SUCCEEDED`, Reservation vẫn giữ ghế | Corrective Refund. Giữ ghế đến khi Refund thành công. Order-side cleanup thực hiện Release. Không Confirm, không phát vé |
| Capture Attempt `FAILED`, Void `SUCCEEDED`, Intent `VOIDED`, sau đó late Capture `SUCCEEDED` | Intent chuyển `REQUIRES_RECONCILIATION`. Attempt cũ không bị ghi đè. Provider xác nhận Capture. Corrective Refund được tạo |
| Late Capture được xác nhận sau khi Reservation đã Release | Refund. Cleanup `NOT_REQUIRED`. Không mở lại Reservation hoặc Protection |
| Late Capture `SUCCEEDED` khi Checkout Saga còn `OPEN`, Reservation còn giữ ghế, corrective Refund thành công | Order commit `COMPENSATION_COMMITTED` trước Release. Reservation giải phóng ghế. Order vào `COMPENSATED`. Không Confirm, không phát vé. Không thể tiếp tục tạo Payment command checkout |
| Anomaly chưa `RESOLVED`, gửi Authorize hoặc Capture thường | Intent từ chối operation tài chính thông thường |
| Capture thất bại, Void thành công, không hủy, Reservation đã Release | Order `PAYMENT_FAILED`. Intent `VOIDED` |
| Corrective Void Attempt `V1` trả `UNKNOWN` | Không tạo `V2`. Intent `REQUIRES_RECONCILIATION`. Anomaly `OPEN`. Đối soát `V1` |
| Corrective Void Attempt `FAILED` | Intent trở lại `AUTHORIZED`. Anomaly `OPEN`. Retry chỉ sau khi kết quả `V1` đã xác định |
| Corrective Refund Attempt `UNKNOWN` | Không tạo Attempt Refund mới. Intent `REQUIRES_RECONCILIATION`. Anomaly `OPEN` |
| Corrective Refund Attempt `FAILED` | Intent trở lại `CAPTURED`. Anomaly `OPEN`. Retry sau khi kết quả trước đã xác định |
| Anomaly xác minh Authorize không thành công, Intent trước đó `FAILED` | Intent `FAILED`. Attempt cũ không đổi. Anomaly `RESOLVED` |
| Anomaly xác minh Capture không thành công, authorization còn | Intent `AUTHORIZED`. Checkout `OPEN` tiếp tục theo Intent đã xác minh |
| Anomaly đóng khi checkout đã `RELEASE_COMMITTED` | Finalization giữ nguyên. Không mở lại Checkout Saga |
| Anomaly `OPEN` khi Checkout Saga còn `OPEN` | Order ghi nhận anomaly và chặn Payment command thông thường |
| Payment command đến khi Intent có Anomaly `OPEN` | Payment từ chối bằng `PAYMENT_INTENT_ANOMALY_OPEN`. Không chuyển Attempt thành `FAILED`. Order không Release dựa trên kết quả này |
| Anomaly `RESOLVED` sau khi provider xác nhận Capture thành công và Refund thành công | Order tiếp tục nhánh compensation, không Confirm và không phát vé |
| Anomaly mở cạnh tranh với Payment command | Payment không thực hiện operation thông thường sau khi Anomaly đã được mở |
| Corrective Refund thành công, Reservation đã Release trước đó | `reservationReleaseStatus = COMPLETED`, cleanup `NOT_REQUIRED`, Order có thể `COMPENSATED` |
| Corrective Refund thành công, Release trả `PARTIAL` | Order tiếp tục `COMPENSATING`. Không vào `COMPENSATED` trước khi manual recovery hoàn tất |
| Event `payment.anomaly-opened` hoặc corrective Refund bị phát trùng | Inbox xử lý idempotent. Không tạo cleanup hoặc corrective operation trùng |
| Payment commit Anomaly `OPEN` nhưng Kafka event chưa đến Order; Order muốn Confirm | Không thể commit Confirm bằng dữ liệu Payment cũ. Cần `CheckoutDecisionPermit` |
| Payment commit Anomaly `OPEN` nhưng Kafka event chưa đến Order; Order muốn Release hoặc Expire | Không thể commit quyết định dựa trên trạng thái tài chính chưa xác minh |
| `CheckoutDecisionPermit` thắng trước Anomaly | Finalization đã commit được giữ nguyên. Anomaly xử lý bằng remediation riêng |
| Anomaly resolved event của `A1` đến sau khi `A2` đã `OPEN` | Không xóa gate của `A2` |
| Late Capture anomaly sau khi Reservation đã `CONFIRMED` | Không gửi Release trái với state machine Reservation. Xử lý theo quy tắc post-confirm anomaly |
| Anomaly Capture và corrective Refund thành công khi Saga `OPEN` | Gate được đóng và `COMPENSATION_COMMITTED` được commit nguyên tử |
| Checkout `REFUND` đến khi Anomaly `OPEN` | Bị chặn. Không tạo Attempt checkout mới |

## 9. Đối chiếu quyết định đã chốt

| Quy tắc | Transition |
|---|---|
| CHK-01: ghế `HELD` sau Authorize, `BOOKED` sau Capture | Authorize thành công không Confirm. Confirm chỉ sau khi Order xác minh `CAPTURED` |
| CHK-01: Capture thất bại phải VOID xong mới release | `CAPTURE` `FAILED` đi `CONTINUE_PROTECTED` nếu cần, rồi Void. Ghế vẫn `HELD` |
| CHK-01: Capture `UNKNOWN` không release | Mark, giữ ghế, đối soát |
| CHK-02: Order điều phối, Reservation giải phóng ghế | Reservation `CHECKOUT_PENDING` không tự hết hạn. Order đánh giá Payment, commit finalization trên cùng Saga với Payment command, rồi yêu cầu expire hoặc release |
| CHK-02: `UNKNOWN` giữ ghế | `RECONCILIATION_REQUIRED` không bị expiry worker giải phóng |
| CHK-02: thanh toán thất bại và đã VOID an toàn | Reservation `RELEASED`, kể cả khi Protection đã `ACTIVE` và `expires_at` đã qua |
| CHK-02: hủy khi đang thanh toán | Order `CANCEL_PENDING`, ghế `HELD`. Cờ hủy được giữ qua reconciliation |
| CHK-02: Capture thành công không xử lý như Cancel | Yêu cầu hủy cộng Capture thành công đi `COMPENSATING`, không đi `CONFIRMED` hoặc `CANCELLED`. Capture bất thường đã Refund khi checkout còn `OPEN` cũng kết thúc `COMPENSATED` |
| CHK-03: phát vé sau `order.confirmed` | Order `CONFIRMED` chỉ khi đủ hai kết quả, `CONFIRM_COMMITTED` đã commit, và không có yêu cầu hủy. Phát vé thất bại không đưa Order sang `COMPENSATING` |
| OD-09: 10 phút, một lần 5 phút | Chỉ Start checkout được gia hạn |
| OD-09: `UNKNOWN` không tự giải phóng ghế | Không đổi `expires_at`, không release trong lúc đối soát |
| Hướng B | Sau đối soát, hết hạn không chặn Capture hoặc Confirm nếu ghế vẫn thuộc Reservation và không có yêu cầu hủy. Reservation ở lại `RECONCILIATION_REQUIRED` |

## 10. Chưa đưa vào contract

- Endpoint và payload của `ResolveReservationReconciliation`, gồm `CONTINUE_PROTECTED`, `CONFIRM` và `RELEASE`
- `protectionId`, `reconciliationId` và `expectedReconciliationId` trong RSV-CMD-06 và Resolve
- Khả năng lưu nhiều bản ghi reconciliation trong một protection
- `cancellationRequested` trên Checkout Saga
- Mã `RECONCILIATION_NOT_REQUIRED`, `RECONCILIATION_ALREADY_RESOLVED`, `RECONCILIATION_ALREADY_PENDING` và `EXPECTED_RECONCILIATION_MISMATCH`
- Ghi hướng B, ý nghĩa `RECONCILIATION_REQUIRED`, và nhánh hủy sau Capture vào Decision Log
- Reservation `CHECKOUT_PENDING` không tự chuyển `EXPIRED`; Order yêu cầu expire sau khi Payment an toàn
- Hủy sau khi checkout đã bắt đầu đưa Reservation sang `RELEASED`, không còn `CANCELLED`
- Kết thúc checkout sau Protection dùng `RELEASED`, không dùng `EXPIRED`
- `refundStatus`, `reservationReleaseStatus`, `checkoutFinalization` và `finalizationReason` trên Checkout Saga
- Kết quả Release theo từng ghế: `RELEASED`, `ALREADY_AVAILABLE`, `OWNED_BY_OTHER`
- Mã `PROTECTION_ALREADY_FINALIZED` và `CANCEL_REJECTED_FINALIZATION_COMMITTED`
- Thứ tự xác thực, idempotency và validation của Resolve
- Quy tắc `expectedReconciliationId` vắng mặt khi không còn `PENDING`
- Phân loại late event và conflicting event của Payment Attempt cũ, gồm anomaly case trên Payment Intent
- Cổng `checkoutFinalization` và `cancellationRequested` khi tạo Payment command
- Xử lý Mark bị từ chối sau Authorize, Capture hoặc Void `UNKNOWN`, gồm trường hợp Protection đã `ACTIVE`
- Quy trình manual recovery cho cleanup compensation `PARTIAL` và event cleanup `COMPLETED`
- `PaymentAnomalyRemediation` độc lập với checkout finalization, gồm `anomalyId`, corrective Attempt và trạng thái `OPEN`/`RESOLVED`
- Corrective Attempt phân biệt với Attempt của Checkout Saga bằng `anomalyId` và loại workflow. Order consumer không dùng corrective event làm kết quả Payment Attempt đang điều khiển checkout
- Event kết quả corrective Attempt và `AnomalyInventoryCleanup` với `anomalyId` cùng trạng thái `PENDING`, `COMPLETED`, `NOT_REQUIRED`
- Anomaly gate trên Checkout Saga: `activePaymentAnomalyId`, `paymentAnomalyStatus`, event `payment.anomaly-opened` và mã `PAYMENT_INTENT_ANOMALY_OPEN`
- `CheckoutDecisionPermit`, fencing hoặc version của Payment Intent, và mã `CHECKOUT_DECISION_PERMIT_DENIED`
- Quy tắc post-confirm financial anomaly và manual review khi Reservation đã `CONFIRMED`
- Cập nhật Attempt, Payment Intent và Anomaly sau corrective Attempt dùng local transaction và Outbox trong Payment Service
- Bản ghi cleanup từng ghế do Reservation sở hữu trong nhánh compensation
- Unique constraint idempotency theo caller, command scope và key

Các mục này chỉ sửa [`DOMAIN_EVENTS_AND_COMMANDS.md`](DOMAIN_EVENTS_AND_COMMANDS.md) sau khi bản nháp State Machine được duyệt.
