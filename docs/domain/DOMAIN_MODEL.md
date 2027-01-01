# SeatFlow — Domain Model

| Thuộc tính | Giá trị |
|---|---|
| Phiên bản | 0.2.1 |
| Baseline | [`PRS.md`](../product/PRS.md) v1.2.0, [`DECISION_LOG.md`](../product/DECISION_LOG.md), [`Use Cases`](../product/use-cases/README.md) |
| Trạng thái | Baseline — duyệt ngày 2026-12-30 |
| Bước tiếp theo | Checkout State Machine. Event Catalog draft: [`DOMAIN_EVENTS_AND_COMMANDS.md`](DOMAIN_EVENTS_AND_COMMANDS.md) |

Tài liệu này định nghĩa ngôn ngữ miền và ranh giới bounded context. Nó không định nghĩa API path, event payload hay DDL.

Database Design v2.0.0 chỉ là tài liệu lịch sử. Ở điểm mâu thuẫn, PRS và Decision Log thắng.

## 1. Ngôn ngữ miền

| Thuật ngữ | Nghĩa |
|---|---|
| Venue | Địa điểm vật lý |
| Layout Version | Một phiên bản sơ đồ ghế của Venue. Show đã công bố giữ nguyên version ban đầu |
| Section / Row / Seat | Khu vực, hàng và ghế vật lý trong một Layout Version |
| Gate | Cổng check-in của Venue |
| Event | Chương trình tổng thể. Có thể có nhiều Show |
| Show | Một lần tổ chức cụ thể của Event, gắn một Layout Version |
| Ticket Tier | Hạng vé của một Show: giá VND nguyên, section được bán, `max_per_order` |
| Sale Window | Cửa sổ mở/đóng bán của Show |
| Show Seat | Tồn kho bán được của một ghế vật lý tại một Show. Khác với ghế vật lý |
| Reservation | Quyền giữ một hoặc nhiều Show Seat cho một Attendee |
| Order | Giao dịch mua vé, tạo từ một Reservation hợp lệ |
| Checkout Saga | Process manager điều phối checkout do Order Service sở hữu. Không phải aggregate |
| Provisioning Snapshot | Bộ dữ liệu Show, ghế và Tier mà Event gửi cho Reservation để tạo tồn kho |
| Payment Intent | Một lần thanh toán logic của một Order |
| Payment Attempt | Một lần Authorize, Capture, Void hoặc Refund |
| Ticket | Quyền tham dự một Show tại một Show Seat |
| QR Credential | Mã xác thực vé. Hệ thống chỉ lưu hash |
| Check-in | Một lần vào cổng thành công của một Ticket |
| Sale Control Projection | Bản chiếu cục bộ trong Reservation về điều kiện bán của Show |

`ACTIVE` là trạng thái Reservation. `HELD` là trạng thái Show Seat.

## 2. Bounded Context

Mỗi service là một bounded context và sở hữu database riêng. Tham chiếu liên context chỉ bằng ID.

| Context | Service | Trách nhiệm |
|---|---|---|
| Identity | Identity Service | Hồ sơ người dùng. Xác thực, phiên và platform role do Keycloak |
| Venue | Venue Service | Venue, Layout Version, section, ghế vật lý, cổng |
| Event | Event Service | Organizer, Event, Show, Ticket Tier, cửa sổ bán, phân công staff |
| Reservation | Reservation Service | Show Seat, Reservation, sale-control projection |
| Order | Order Service | Order, Order Item, Checkout Saga, theo dõi phát hành vé |
| Payment | Payment Service | Payment Intent, Payment Attempt, đối soát với nhà cung cấp mô phỏng |
| Ticket | Ticket Service | Ticket, QR hash, check-in |

API Gateway không phải bounded context nghiệp vụ.

## 3. Context Map

```mermaid
flowchart LR
    identity[Identity]
    venue[Venue]
    event[Event]
    reservation[Reservation]
    order[Order]
    payment[Payment]
    ticket[Ticket]

    event -->|đọc layout| venue
    event -->|provision snapshot command| reservation
    event -->|sale control event| reservation
    reservation -->|kết quả provision| event
    order -->|REST command| reservation
    order -->|REST command| payment
    reservation -->|Kafka event| order
    payment -->|Kafka event| order
    order -->|order.confirmed| ticket
    ticket -->|tickets.issued / tickets.issuance-failed| order
    ticket -->|kiểm tra phân công staff| event
    ticket -->|kiểm tra cổng| venue
```

Quan hệ:

- Event là nguồn vòng đời Show. Reservation giữ projection để giữ ghế không gọi Event hoặc Venue.
- Event lấy layout từ Venue và gửi provisioning snapshot cho Reservation. Reservation không gọi ngược Event hoặc Venue khi provision.
- Order điều phối checkout. Reservation và Payment không tự sửa Order.
- Reservation không gọi Payment. Payment không tự cập nhật Order.
- Ticket chỉ phát vé sau `order.confirmed`. Ticket không gọi lại Payment hoặc Reservation để xác nhận lần hai.
- Identity cung cấp `user_id` bằng Keycloak `sub`. Các context khác không sở hữu tài khoản.

Chi tiết quan hệ nằm ở [`DOMAIN_RELATIONSHIPS.md`](DOMAIN_RELATIONSHIPS.md). Aggregate nằm ở [`AGGREGATE_CATALOG.md`](AGGREGATE_CATALOG.md).

## 4. Bất biến xuyên context

1. Một Show Seat chỉ có tối đa một Reservation sở hữu tại một thời điểm.
2. Một ghế vật lý có tồn kho riêng cho từng Show.
3. Giá được snapshot vào Reservation Item và Order Item. Checkout không lấy giá Tier đang sửa.
4. Authorize thành công không chuyển ghế sang `BOOKED`.
5. Order chỉ `CONFIRMED` khi đã có `payment.captured` và `reservation.confirmed`.
6. Chỉ Order `CONFIRMED` mới phát vé.
7. Một Ticket chỉ check-in thành công một lần.
8. Payment `UNKNOWN` không phải `FAILED`.
9. Redis không phải nguồn quyền sở hữu ghế.

## 5. Ngoài phạm vi tài liệu này

- Máy trạng thái chi tiết.
- OpenAPI và JSON Schema. Event Catalog draft nằm ở [`DOMAIN_EVENTS_AND_COMMANDS.md`](DOMAIN_EVENTS_AND_COMMANDS.md).
- Database Design v2.1.0.
