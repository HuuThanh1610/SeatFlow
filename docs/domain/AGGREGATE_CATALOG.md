# SeatFlow — Aggregate Catalog

| Thuộc tính | Giá trị |
|---|---|
| Phiên bản | 0.2.1 |
| Baseline | [`DOMAIN_MODEL.md`](DOMAIN_MODEL.md), [`PRS.md`](../product/PRS.md) v1.2.0, [`DECISION_LOG.md`](../product/DECISION_LOG.md) |
| Trạng thái | Baseline — duyệt ngày 2026-12-30 |

Mỗi aggregate chỉ được sửa qua root. Aggregate khác tham chiếu bằng ID. Projection, process manager, outbox, inbox và idempotency không phải aggregate nghiệp vụ; xem các mục riêng ở cuối tài liệu.

## Ranh giới aggregate trong checkout

Mỗi khung nhỏ là một aggregate, process manager hoặc projection. Mũi tên đứt là tham chiếu bằng ID.

```mermaid
flowchart TB
    subgraph RS["Reservation Service"]
        subgraph RA["Aggregate: Reservation"]
            res["Reservation (root)"] --> item["Reservation Item"]
        end
        subgraph SA["Aggregate: Show Seat"]
            seat["Show Seat (root)"]
        end
        ssc["Projection: Show Sale Control"]
    end

    subgraph OS["Order Service"]
        subgraph OA["Aggregate: Order"]
            ord["Order (root)"] --> oitem["Order Item"]
        end
        saga["Process manager: Checkout Saga"]
    end

    subgraph PS["Payment Service"]
        subgraph PA["Aggregate: Payment Intent"]
            pi["Payment Intent (root)"] --> pat["Payment Attempt"]
        end
    end

    subgraph TS["Ticket Service"]
        subgraph TA["Aggregate: Ticket"]
            tkt["Ticket (root)"] --> qr["QR hash, Check-in"]
        end
    end

    item -.->|show_seat_id| seat
    seat -.->|current_reservation_id| res
    ord -.->|reservation_id| res
    saga -.->|order_id| ord
    pi -.->|order_id| ord
    tkt -.->|order_item_id| oitem
    tkt -.->|show_seat_id| seat
```

## Identity

### User

- **Root:** User
- **Trong aggregate:** hồ sơ SeatFlow (`id` = Keycloak `sub`, email, display name, status)
- **Ngoài aggregate:** mật khẩu, phiên đăng nhập và platform role thuộc Keycloak ([ADR-0013](../architecture/adr/ADR-0013-keycloak-oidc-jwt-rbac.md))
- **Bất biến:**
  - Email là duy nhất.
  - Request được bảo vệ phải có xác thực.
  - Platform role chỉ quyết định quyền cấp nền tảng.
- **Không sở hữu:** mật khẩu, refresh token, Organizer membership, Staff Assignment, Event, Reservation, Order, Ticket

Ba loại quyền tách riêng:

| Loại quyền | Nơi sở hữu |
|---|---|
| Platform role | Keycloak realm role |
| Membership của User trong Organizer | Event |
| Staff Assignment cho Show và Gate | Event |

Không đưa quyền Organizer hoặc Gate Staff cụ thể thành role toàn cục.

## Venue

### Venue

- **Root:** Venue
- **Trong aggregate:** Gate
- **Bất biến:** Gate thuộc đúng một Venue

### Layout Version

- **Root:** Layout Version
- **Trong aggregate:** Section, Row, Seat vật lý
- **Bất biến:**
  - Một Show tham chiếu đúng một Layout Version.
  - Version đã được Show tham chiếu không bị sửa trực tiếp. Thay đổi sơ đồ tạo version mới.

## Event

### Organizer

- **Root:** Organizer
- **Trong aggregate:** membership của user với Organizer
- **Bất biến:** thao tác Organizer yêu cầu membership còn hiệu lực trong đúng Organizer đó

### Event

- **Root:** Event
- **Trong aggregate:** thông tin công bố của Event
- **Bất biến:**
  - Vòng đời: `DRAFT`, `PUBLISHED`, `CANCELLED`, `COMPLETED`.
  - Publish Event không tự công bố mọi Show.

### Show

- **Root:** Show
- **Trong aggregate:** Ticket Tier, section eligibility, Sale Window, trạng thái provision inventory
- **Tham chiếu ngoài:** `event_id`, `venue_id`, `layout_version_id`
- **Bất biến:**
  - Vòng đời: `DRAFT`, `PUBLISHED`, `CANCELLED`, `COMPLETED`. `SALES_CLOSED` không phải trạng thái vòng đời.
  - Giá Tier là số nguyên VND.
  - `max_per_order` từ 1 đến 4.
  - Show chỉ bán được khi `PUBLISHED`, inventory `READY`, và đang trong cửa sổ bán.
  - Provision thất bại thì Show không mở bán.

### Staff Assignment

- **Root:** Staff Assignment
- **Bất biến:** Gate Staff chỉ check-in Show và cổng được phân công

## Reservation

### Show Seat

- **Root:** Show Seat, độc lập với Reservation
- **Thuộc tính chính:** `show_seat_id`, `show_id`, `venue_seat_id`, `status`, `current_reservation_id`
- **Bất biến:**
  - Unique theo `(show_id, venue_seat_id)`.
  - Trạng thái: `AVAILABLE`, `HELD`, `BOOKED`, `BLOCKED`.
  - `AVAILABLE` và `BLOCKED` không có `current_reservation_id`.
  - `HELD` và `BOOKED` phải có `current_reservation_id`.
  - Giải phóng hoặc xác nhận phải khớp Reservation đang sở hữu ghế.
  - Ghế đã thuộc Reservation mới thì worker cũ không đổi quyền sở hữu.

### Reservation

- **Root:** Reservation
- **Trong aggregate:** Reservation Item
- **Reservation Item:** `show_seat_id`, `ticket_tier_id`, `unit_price_snapshot` và thông tin cần để tạo Order Item. `show_seat_id` chỉ là tham chiếu; Item không chứa entity Show Seat.
- **Bất biến:**
  - Giữ nhiều ghế theo nguyên tắc toàn bộ hoặc không ghế nào.
  - Tối đa 4 ghế, đồng thời không vượt `max_per_order` của từng Tier.
  - `expires_at` là hạn giữ ghế có thẩm quyền.
  - Giữ ban đầu 10 phút. Checkout được gia hạn một lần tối đa 5 phút.
  - Trạng thái: `ACTIVE`, `CHECKOUT_PENDING`, `RECONCILIATION_REQUIRED`, `CONFIRMED`, `EXPIRED`, `CANCELLED`, `RELEASED`.
  - `RECONCILIATION_REQUIRED` không bị giải phóng chỉ vì hết giờ.
  - Authorize thành công không chuyển Reservation sang `CONFIRMED` và không chuyển ghế sang `BOOKED`.
  - Capture thành công mới được xác nhận Reservation và chuyển ghế `HELD` sang `BOOKED`.

Giữ nhiều ghế cập nhật một Reservation và nhiều Show Seat trong cùng một transaction local của Reservation Service. Đây là transaction boundary ở mức ứng dụng, chọn có chủ đích để giữ được toàn bộ hoặc không ghế nào. Nó không biến Reservation và Show Seat thành một aggregate lớn. Không gọi service khác khi đang giữ khóa.

## Order

### Order

- **Root:** Order
- **Trong aggregate:** Order Item với snapshot giá
- **Tham chiếu ngoài:** `reservation_id`, `show_id`, `user_id`
- **Bất biến:**
  - Một Reservation tạo tối đa một Order.
  - Tối đa 4 Order Item.
  - Trạng thái chính: `PENDING_PAYMENT`, `PAYMENT_PROCESSING`, `CONFIRMED`, `PAYMENT_FAILED`, `EXPIRED`, `CANCELLED`, `COMPENSATING`, `COMPENSATED`, `CANCEL_PENDING`, `PAYMENT_RECONCILIATION_REQUIRED`.
  - Chỉ chuyển `CONFIRMED` sau khi có đủ `payment.captured` và `reservation.confirmed`.
  - Theo dõi phát hành vé bằng `PENDING`, `ISSUED`, `FAILED`. Đây không phải trạng thái chính của Order.
  - Order `COMPENSATING` hoặc `COMPENSATED` không phát vé.
  - Phát vé thất bại không đổi trạng thái chính của Order. Order vẫn `CONFIRMED`, trạng thái phát hành là `FAILED`.

## Payment

### Payment Intent

- **Root:** Payment Intent
- **Trong aggregate:** Payment Attempt
- **Tham chiếu ngoài:** `order_id`
- **Bất biến:**
  - Một Order có một Payment Intent trong MVP.
  - Luồng thành công: Authorize rồi Capture.
  - Attempt có thao tác `AUTHORIZE`, `CAPTURE`, `VOID`, `REFUND`.
  - `UNKNOWN` thuộc Attempt. `REQUIRES_RECONCILIATION` thuộc Intent.
  - Capture timeout không tạo Attempt Capture mới với idempotency key khác.
  - Capture thất bại xác định phải Void trước khi Reservation được giải phóng ghế.

## Ticket

### Ticket

- **Root:** Ticket
- **Trong aggregate:** QR Credential hash, Check-in thành công
- **Tham chiếu ngoài:** `order_id`, `order_item_id`, `show_id`, `show_seat_id`
- **Bất biến:**
  - Mỗi Order Item có tối đa một Ticket.
  - Mỗi Show Seat có tối đa một Ticket `ACTIVE`.
  - Chỉ lưu hash QR, không lưu mã gốc.
  - Toàn bộ Ticket của một Order được tạo trong một transaction.
  - Check-in chuyển `ACTIVE` sang `USED` cùng lúc với bản ghi check-in thành công.
  - Một Ticket chỉ có một check-in thành công.
  - Ticket `VOIDED` chưa từng `USED` được thay tối đa một lần. Ticket mới có QR mới và `replaces_ticket_id`.
  - Ticket `USED` không được thay.

Check-in attempt là bản ghi kiểm toán, không phải aggregate root. Lần quét thất bại không lưu QR gốc.

## Process Manager

### Checkout Saga

- **Sở hữu:** Order Service
- **Loại:** workflow điều phối dài hạn, không phải aggregate nghiệp vụ. Có thể có bản ghi persistence riêng để lưu tiến trình.
- **Quan hệ:** một Order có một Saga
- **Trách nhiệm:** theo dõi Authorize, Capture, xác nhận Reservation, timeout, reconciliation và compensation
- **Quy tắc:**
  - Saga không sửa database của service khác.
  - Mỗi bước gửi REST command, rồi chờ Kafka event kết quả.
  - Timeout không được kết luận bước đó thất bại.
  - Saga ghi nhận kết quả Payment và Reservation trước khi cho Order `CONFIRMED`.

Order Aggregate giữ trạng thái đơn hàng, Order Item, tổng tiền và trạng thái phát hành vé. Saga chỉ giữ tiến trình điều phối.

## Local Projections

### Show Sale Control

- **Sở hữu:** Reservation Service
- **Nguồn sự thật:** Show trong Event Service
- **Nội dung:** trạng thái bán, Sale Window, trạng thái inventory và các Tier được phép bán
- **Quy tắc:**
  - Chỉ nhận `source_version` mới hơn version hiện tại.
  - Cập nhật phải chống event trùng và event đến sai thứ tự.
  - Thiếu projection, inventory chưa `READY`, hoặc không đủ điều kiện bán thì từ chối giữ ghế.
  - Client gửi `control_version` đã đọc. Version cũ bị từ chối.

## Transaction xuyên aggregate

| Việc | Aggregate tham gia | Phạm vi transaction |
|---|---|---|
| Giữ ghế | Reservation + các Show Seat được yêu cầu | Một transaction trong `reservation_db` |
| Hết hạn hoặc giải phóng | Reservation + Show Seat còn thuộc Reservation đó | Một transaction trong `reservation_db` |
| Xác nhận ghế | Reservation + Show Seat đang `HELD` | Một transaction trong `reservation_db` |
| Phát vé | Các Ticket của cùng Order | Một transaction trong `ticket_db` |
| Check-in | Ticket + Check-in | Một transaction trong `ticket_db` |
| Checkout | Order, Reservation, Payment, Ticket | Không có transaction xuyên database. Dùng Saga, REST command và Kafka event |

## Không phải aggregate

- Checkout Saga: process manager
- Show Sale Control: local projection
- Outbox, inbox, idempotency, history: hạ tầng
- Redis cache
