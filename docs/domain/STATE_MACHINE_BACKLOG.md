# SeatFlow — State Machine Backlog

| Thuộc tính | Giá trị |
|---|---|
| Phiên bản | 0.2.0 |
| Ngày | 2026-12-30 |
| Trạng thái | Đã đóng theo Checkout State Machines 0.14.4 Approved |
| Baseline | [`DECISION_LOG.md`](../product/DECISION_LOG.md), [`DOMAIN_EVENTS_AND_COMMANDS.md`](DOMAIN_EVENTS_AND_COMMANDS.md) |

Tài liệu này lưu lịch sử các vấn đề State Machine checkout. Quyết định đã chốt nằm ở [`CHECKOUT_STATE_MACHINES.md`](CHECKOUT_STATE_MACHINES.md) 0.14.4 và Decision Log mục 8. Contract đã đồng bộ tại [`DOMAIN_EVENTS_AND_COMMANDS.md`](DOMAIN_EVENTS_AND_COMMANDS.md) 0.5.0.

CHK-01, CHK-02 và CHK-03 vẫn CLOSED. Quy tắc Expire/Cancel đã chốt giữ nguyên. State Machine chỉ mô tả chi tiết cách thực hiện các quy tắc đó.

Các mục đề xuất bên dưới là lịch sử. Baseline hiện tại là Checkout State Machines 0.14.4, Decision Log mục 8 và Contract 0.5.0. Không dùng `RESUME_CHECKOUT`.

## Đã xác nhận

- RSV-CMD-02 lưu quan hệ giữa Reservation và `orderId`.
- RSV-CMD-06 kiểm tra `orderId` khớp Order đã liên kết, kiểm tra mọi Show Seat vẫn thuộc Reservation, và chỉ nhận lời gọi từ Order Service đã xác thực.
- `orderId` không thay cho xác thực caller và không thay cho kiểm tra quyền sở hữu ghế.
- `payment.reconciled` không trực tiếp đổi trạng thái Reservation. Order nhận event, quyết định bước tiếp theo, rồi gửi command cho Reservation.

## Đề xuất 1 — Reservation rời `RECONCILIATION_REQUIRED`

Command đề xuất: `ResolveReservationReconciliation`

`POST /internal/v1/reservations/{reservationId}/resolve-reconciliation`

| Resolution | Transition đề xuất | Ý nghĩa |
|---|---|---|
| `RESUME_CHECKOUT` | `RECONCILIATION_REQUIRED` → `CHECKOUT_PENDING` | Payment đã được đối soát, checkout tiếp tục |
| `CONFIRM` | `RECONCILIATION_REQUIRED` → `CONFIRMED` | Xác nhận Reservation, ghế sang `BOOKED` |
| `RELEASE` | `RECONCILIATION_REQUIRED` → `RELEASED` | Kết thúc checkout, giải phóng ghế còn thuộc Reservation |

Nếu chọn cách này, Confirm ở RSV-CMD-03 cần được phép từ `RECONCILIATION_REQUIRED`, hoặc resolution `CONFIRM` thay thế việc đó. Hiện RSV-CMD-03 chỉ mô tả từ `CHECKOUT_PENDING`.

Reservation vẫn kiểm tra `orderId`, quyền sở hữu ghế và trạng thái hiện tại trước khi thực hiện transaction local.

## Đề xuất 2 — Ma trận sau khi đối soát

| Operation | Kết quả | Xử lý Reservation đề xuất |
|---|---|---|
| `AUTHORIZE` | `SUCCEEDED` | `RESUME_CHECKOUT`, rồi tiếp tục Capture. Không Confirm |
| `AUTHORIZE` | `FAILED` | `RELEASE`, nếu đã xác định không còn authorization cần xử lý |
| `CAPTURE` | `SUCCEEDED` | `CONFIRM` |
| `CAPTURE` | `FAILED` | Chưa Release. Void trước nếu authorization còn hiệu lực |
| `VOID` | `SUCCEEDED` | `RELEASE` |
| `VOID` | `FAILED` | Chưa Release. Tiếp tục xử lý trạng thái Payment |
| `REFUND` | `SUCCEEDED` hoặc `FAILED` | Mặc định không gửi command Reservation |

Capture thất bại không đồng nghĩa giải phóng ghế ngay. Nếu authorization còn hiệu lực, Order xử lý Void trước khi quyết định Release.

## Đề xuất 3 — Command đến muộn

`Idempotency-Key` chống request gửi lại. `reconciliationId` nhận diện một lần đối soát. Reservation lưu lần đối soát đã giải quyết để chống command đến sai thứ tự. Ba cơ chế không thay thế nhau.

```mermaid
sequenceDiagram
    participant P as Payment
    participant O as Order
    participant R as Reservation

    P-->>O: payment.operation-unknown
    O->>R: MarkReservationReconciliationRequired (reconciliationId)
    Note over O,R: Request có thể timeout hoặc đến muộn
    P-->>O: payment.reconciled
    alt Resolve đến trước Mark
        O->>R: ResolveReservationReconciliation (reconciliationId, CONFIRM)
        R-->>O: 409 RECONCILIATION_NOT_REQUIRED
        Note over O,R: Hướng đề xuất: Order không gửi Resolve trước khi Mark được tiếp nhận
    else Mark đến trước Resolve
        R->>R: RECONCILIATION_REQUIRED
        O->>R: ResolveReservationReconciliation (reconciliationId, CONFIRM)
        R-->>O: CONFIRMED
        alt Retry Mark cùng Idempotency-Key
            O->>R: MarkReservationReconciliationRequired (cùng key)
            R-->>O: Kết quả idempotent ban đầu
        else Mark mới cho reconciliation đã giải quyết
            O->>R: MarkReservationReconciliationRequired (key mới)
            R-->>O: 409 RECONCILIATION_ALREADY_RESOLVED
        end
    end
```

Mark đến muộn không phải lúc nào cũng trả `409`. Retry cùng `Idempotency-Key` trả lại kết quả cũ. Chỉ một Mark mới cố mở lại reconciliation đã giải quyết mới bị từ chối với `RECONCILIATION_ALREADY_RESOLVED`.

## Hướng đề xuất ngày 2026-12-30

Chưa chốt. State Machine chỉ dùng các hướng này sau khi được duyệt.

1. **Resolve đến trước Mark.** Bắt buộc tuần tự. Order chỉ gửi Resolve sau khi Reservation đã tiếp nhận RSV-CMD-06. Nếu `payment.reconciled` đến trước phản hồi của Mark, Order lưu kết quả, retry Mark bằng cùng `Idempotency-Key`, rồi mới gửi Resolve. Resolve khi chưa có Mark tương ứng: `409 RECONCILIATION_NOT_REQUIRED`. Resolve với reconciliation đã giải quyết: trả kết quả đã giải quyết.
2. **Hold hết hạn trong lúc đối soát.** Không gia hạn và không đặt lại `expires_at`. Bản nháp State Machine 0.2.0 giữ Reservation ở `RECONCILIATION_REQUIRED` sau khi Authorize được đối soát, cho đến Confirm hoặc Release. Không dùng `RESUME_CHECKOUT`, vì trở lại `CHECKOUT_PENDING` có thể để expiry worker giải phóng ghế khi deadline cũ đã qua. Hướng này chưa chốt contract.
3. **`reconciliationId`.** Order tạo ID khi lần đầu xử lý `payment.operation-unknown`, gắn với `orderId`, `reservationId`, `paymentIntentId`, `paymentAttemptId`, `paymentOperation`. Order lưu ID trước khi gửi RSV-CMD-06 và dùng lại ID đó cho mọi retry. Reservation lưu ID, trạng thái xử lý và kết quả resolution trong database của mình. Không tạo ID mới khi retry hoặc khi nhận lại event trùng.
4. **Resolve riêng.** Giữ `ResolveReservationReconciliation`. Bản nháp 0.2.0 chỉ còn `CONFIRM` và `RELEASE`. Command này không bỏ qua invariant của Confirm và Release hiện tại.

## Đối chiếu OD-09 cho hold hết hạn

Nguyên văn Decision Log mục 2, đã CLOSED:

- Reservation ban đầu giữ ghế 10 phút. Checkout bắt đầu khi Reservation còn hiệu lực thì được gia hạn một lần tối đa 5 phút.
- Khi kết quả thanh toán chưa xác định, Reservation chuyển `RECONCILIATION_REQUIRED`. Ghế vẫn thuộc Reservation. Expiry worker không giải phóng ghế chỉ vì thời gian đã trôi qua.
- Chỉ giải phóng sau kết quả cuối cùng, ví dụ thanh toán thất bại hoặc authorization đã void thành công.
- Nếu đã capture nhưng Reservation không còn sở hữu ghế, Order vào `COMPENSATING` và hoàn tiền.

Áp dụng được ngay, không cần quyết định mới:

- Trong lúc `RECONCILIATION_REQUIRED`, hết `expires_at` không làm mất quyền sở hữu ghế.
- Không có lần gia hạn thứ hai. Đối soát xong không đặt lại `expires_at`.

Chưa có trong OD-09, cần chủ dự án quyết định trước khi State Machine ghi transition:

Sau khi đối soát xong và Reservation rời `RECONCILIATION_REQUIRED`, nếu `expires_at` đã qua thì xử lý thế nào. Hai hướng đều không mâu thuẫn với câu chữ hiện tại, nên không được tự chọn:

| Tình huống sau đối soát | Hướng A: hạn giữ vẫn có hiệu lực | Hướng B: khoảng đối soát được bảo vệ đến kết quả cuối |
|---|---|---|
| Authorize thành công, `expires_at` đã qua | Không Capture. VOID xong mới giải phóng | Tiếp tục Capture. Ghế vẫn thuộc Reservation cho đến kết quả Capture |
| Capture thành công, `expires_at` đã qua, ghế vẫn thuộc Reservation | Không Confirm. Bù trừ hoàn tiền | Confirm nếu ghế vẫn thuộc Reservation |

CHK-01 vẫn áp dụng cho cả hai hướng: ghế chỉ `BOOKED` sau Capture, và Capture thất bại phải VOID xong mới giải phóng.

Chủ dự án chọn hướng B ngày 2026-12-30: sau đối soát, nếu ghế vẫn thuộc Reservation thì tiếp tục Capture, và Confirm khi Capture đã thành công. Không gia hạn `expires_at`. Đã ghi vào Decision Log mục 8.1.

## Đã đóng ngày 2026-12-30

| Vấn đề | Hướng xử lý |
|---|---|
| Trạng thái Reservation nào chấp nhận RSV-CMD-06 | State Machine quyết định |
| Race giữa RSV-CMD-06 và expiry worker | Giữ quy tắc CHK-02; chi tiết trong State Machine |
| `REFUND` `UNKNOWN` | Bản nháp 0.3.0 giữ Order `COMPENSATING` và theo dõi đối soát Refund trên Saga |
| Hủy trong lúc Payment `UNKNOWN` | Bản nháp 0.3.0 giữ `cancellationRequested` trên Saga |
| Nhiều lần `UNKNOWN` trên một Reservation | Bản nháp 0.14.4: Order cần `CheckoutDecisionPermit` trước Confirm, Release hoặc Expire. Post-confirm anomaly là manual review. Cleanup không gửi Release khi Reservation đã `CONFIRMED` |
| Có tách command `ResolveReservationReconciliation` hay mở rộng Confirm và Release | State Machine quyết định |
| Khi nào tạo `reconciliationId`, ai tạo, Reservation lưu ở đâu | Contract và Database Design v2.1.0 |
| Resolve đến khi Reservation chưa từng nhận Mark | State Machine quyết định |
| Ý nghĩa `RECONCILIATION_REQUIRED` sau khi Payment đã được đối soát | Giữ trạng thái này đến Confirm hoặc Release. `CONTINUE_PROTECTED` không rời trạng thái này. Đã ghi Decision Log mục 8.1 |
