# SeatFlow — Design Consistency Review

| Thuộc tính | Giá trị |
|---|---|
| Ngày | 2026-12-30 |
| Phạm vi | Domain Model → Aggregate Catalog → Domain Relationships → State Machines → Decision Log → Contract → Database Design v2.1.0 |
| Baseline | Checkout State Machines 0.14.4 Approved, Decision Log 1.2.0, Contract 0.5.0 |
| Kết luận | Checkout MVP nhất quán đủ để lập kế hoạch triển khai. Còn lệch tài liệu lịch sử, đã ghi bên dưới |

CHK-01, CHK-02 và CHK-03 vẫn CLOSED.

## 1. Sở hữu dữ liệu

| Dữ liệu | Service sở hữu | Contract | Database v2.1.0 | Kết quả |
|---|---|---|---|---|
| Show Seat, Reservation | Reservation | Order chỉ gửi command | `reservation_db` | Khớp |
| Protection, Reservation reconciliation, cleanup từng ghế | Reservation | RSV-CMD-06/07 | `reservation_protections`, `reservation_reconciliations`, `reservation_cleanup_seats` | Khớp |
| Order, Checkout Saga, anomaly gate, cleanup observation | Order | Saga fields trong SM 0.14.4 | `orders`, `checkout_sagas`, `anomaly_inventory_cleanups` | Khớp |
| Payment Intent, Attempt, Anomaly, Permit | Payment | PAY-CMD-01..08 | `payment_db` | Khớp |
| Ticket | Ticket | `order.confirmed` | `ticket_db` | Khớp |
| Sale control projection | Reservation | ADR-0012 | `show_sale_controls` | Khớp |

Payment không gọi Reservation. Order không sửa Show Seat. Ticket không gọi Payment hoặc Reservation để phát vé.

## 2. Command và điều kiện thực thi

| Command | Guard đã có trong Contract 0.5.0 | Kết quả |
|---|---|---|
| RSV-CMD-03 Confirm | Capture xong, Protection chưa `ACTIVE`, permit `CONFIRM` | Khớp SM 2.2 |
| RSV-CMD-04 Release | Payment an toàn, không anomaly `OPEN`, permit khi quyết định Release | Khớp |
| RSV-CMD-06 Mark | Caller Order, `orderId`, ownership, `protectionId`, `reconciliationId` | Khớp |
| RSV-CMD-07 Resolve | Idempotency trước validation, `expectedReconciliationId`, không `RESUME_CHECKOUT` | Khớp |
| PAY-CMD-02/03 | Finalization `OPEN`, không hủy, không anomaly `OPEN` | Khớp |
| PAY-CMD-04 Void | Finalization `OPEN`, còn authorization, được phép khi đã hủy | Khớp |
| PAY-CMD-05 Refund | `COMPENSATION_COMMITTED`, không anomaly `OPEN` | Khớp |
| PAY-CMD-07 Permit | Serialize với anomaly trên Intent | Khớp |
| PAY-CMD-08 Corrective | Không đi Checkout Saga Outbox | Khớp |

## 3. Event và consumer

| Event | Producer | Consumer | Kết quả |
|---|---|---|---|
| `reservation.*` checkout | Reservation | Order | Khớp topic `seatflow.reservation.events` |
| `payment.*` kể cả anomaly và corrective | Payment | Order | Order phân biệt `workflowType = ANOMALY_REMEDIATION` |
| `order.confirmed` | Order | Ticket | CHK-03 |
| `tickets.issued` / `tickets.issuance-failed` | Ticket | Order | Không đổi Order khỏi `CONFIRMED` |
| `reservation.cleanup-completed` | Reservation | Order | Cập nhật `reservationReleaseStatus` |

Sale-control và provision result vẫn chưa chốt topic. Hai luồng này nằm ngoài checkout.

## 4. Lệch còn lại, không mở lại baseline domain

| Tài liệu | Lệch | Xử lý |
|---|---|---|
| Aggregate Catalog 0.2.0 | Checkout Saga chưa liệt kê `checkoutFinalization`, permit, anomaly gate | Baseline 0.2.0 giữ nguyên. Persistence chi tiết nằm ở SM, Contract và Database v2.1.0 |
| Domain Relationships 0.2.0 | Luồng checkout chưa nêu Mark/Resolve/Permit | Baseline 0.2.0 giữ nguyên. Chi tiết ở Contract 0.5.0 |
| ADR-0008 và Database Flows v2.0.0 | Confirm trước Capture | ADR-0010 và v2.1.0 flows đã thay: Authorize → Capture → Confirm |
| Decision Log mục 1 | Order chưa liệt kê `CANCEL_PENDING`, `PAYMENT_RECONCILIATION_REQUIRED` | Mục 6.2 đã bổ sung hai trạng thái này. Không mở lại OD |
| Database v2.0.0 | Status, money, unique, thiếu protection/anomaly/inbox Reservation | Giữ lịch sử. Không copy sang Flyway |
| Blueprint | Một số dòng còn ghi Draft/v2.0.0 | Đã cập nhật index hiện tại |

## 5. Việc chưa chặn Implementation Planning

- OpenAPI và JSON Schema chưa viết.
- Topic sale-control và provision chưa chốt.
- Contract test REST/Kafka chưa có.
- `SYSTEM_ARCHITECTURE.md` chưa có.

Các mục này thuộc giai đoạn triển khai, sau Implementation Plan.
