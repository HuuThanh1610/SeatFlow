# SeatFlow — Domain Relationships

| Thuộc tính | Giá trị |
|---|---|
| Phiên bản | 0.2.0 |
| Baseline | [`DOMAIN_MODEL.md`](DOMAIN_MODEL.md), [`AGGREGATE_CATALOG.md`](AGGREGATE_CATALOG.md), COM-01 |
| Trạng thái | Baseline — duyệt ngày 2026-12-30 |

Tài liệu này mô tả quan hệ giữa context. Command và event checkout nằm ở [`DOMAIN_EVENTS_AND_COMMANDS.md`](DOMAIN_EVENTS_AND_COMMANDS.md).

## 1. Sở hữu và tham chiếu

| Từ | Đến | Kiểu | Nội dung |
|---|---|---|---|
| Event | Venue | ID + đọc API khi cấu hình hoặc công bố | `venue_id`, `layout_version_id` |
| Event | Identity | ID | `user_id` của Organizer và staff |
| Event | Reservation | REST command provision; Kafka event sale control | provisioning snapshot, `source_version` |
| Reservation | Event | ID, nhận từ snapshot; trả kết quả provision qua Kafka | `show_id`, `ticket_tier_id` |
| Reservation | Venue | Chỉ ID, nhận từ snapshot; không gọi API | `venue_seat_id`, `section_id`, `layout_version_id` |
| Order | Reservation | ID + REST command | `reservation_id` |
| Order | Payment | REST command | `order_id` |
| Payment | Order | ID | `order_id` |
| Ticket | Order | ID, nhận từ `order.confirmed` | `order_id`, `order_item_id` |
| Ticket | Event | ID + kiểm tra phân công khi check-in | `show_id`, staff |
| Ticket | Venue | ID + kiểm tra cổng khi check-in | `gate_id`, `venue_seat_id` |
| Ticket | Identity | ID | chủ vé, Gate Staff |

Không có foreign key xuyên database.

## 2. Luồng công bố Show

```mermaid
sequenceDiagram
    actor O as Organizer
    participant E as Event
    participant V as Venue
    participant R as Reservation
    participant K as Kafka

    O->>E: Công bố Show
    E->>E: Xác thực Organizer, Show, Ticket Tier
    E->>V: Đọc Layout Version
    V-->>E: Section, ghế
    E->>E: Tạo provisioning snapshot
    E->>R: REST command provision + snapshot
    R->>R: Tạo Show Seat từ snapshot
    R-->>K: Kết quả provision
    K-->>E: Kết quả provision
    alt Provision thành công
        E->>E: Inventory READY
        E-->>K: Sale-control event
        K-->>R: Sale-control event
        R->>R: Cập nhật projection nếu version mới hơn
    else Provision thất bại
        E->>E: Show không mở bán
    end
```

1. Event xác thực Organizer, Show và các Ticket Tier.
2. Event đọc Layout Version từ Venue.
3. Event tạo provisioning snapshot: `show_id`, `layout_version_id`, danh sách ghế, section eligibility và thông tin Tier cần thiết.
4. Event gửi command provision kèm snapshot sang Reservation.
5. Reservation tạo Show Seat từ snapshot. Reservation không gọi Event hoặc Venue trong bước này.
6. Reservation trả kết quả provision cho Event qua Kafka.
7. Event cập nhật readiness và phát sale-control event. Reservation cập nhật projection nếu version mới hơn.

Show chưa provision đủ thì không bán được. Gửi lại cùng command không tạo Show Seat trùng. Sau khi provision xong, giữ ghế chỉ dùng dữ liệu local của Reservation. Xem [ADR-0012](../architecture/adr/ADR-0012-event-driven-provisioning-snapshot.md).

## 3. Luồng checkout

1. Attendee giữ ghế trên Reservation.
2. Attendee bắt đầu checkout trên Order.
3. Order gửi REST command để Reservation bắt đầu checkout, xác nhận, giải phóng hoặc đánh dấu cần đối soát. Gia hạn nằm trong bước bắt đầu checkout.
4. Order gửi REST command để Payment Authorize, Capture, Void hoặc Refund.
5. Reservation và Payment trả kết quả bằng Kafka.
6. Order chỉ `CONFIRMED` khi có đủ `payment.captured` và `reservation.confirmed`.
7. Order phát `order.confirmed`. Ticket tạo vé và phát `tickets.issued`, hoặc `tickets.issuance-failed` khi thất bại cuối cùng.

HTTP `202 Accepted` chỉ nghĩa là command đã được tiếp nhận.

## 4. Luồng check-in

```mermaid
sequenceDiagram
    actor G as Gate Staff
    participant T as Ticket
    participant E as Event
    participant V as Venue
    participant DB as ticket_db

    G->>T: Quét QR, Show, cổng
    T->>T: Kiểm tra hash QR và cửa sổ check-in
    T->>E: Kiểm tra phân công staff
    E-->>T: Hợp lệ
    T->>V: Kiểm tra cổng
    V-->>T: Hợp lệ
    Note over T,DB: Chỉ mở transaction sau khi các lời gọi trên đã xong
    T->>DB: Mở transaction, khóa Ticket
    alt Ticket vẫn ACTIVE
        T->>DB: Chuyển USED, ghi check-in, commit
        T-->>G: Cho vào cổng
    else Ticket đã USED hoặc VOIDED
        T->>DB: Rollback
        T-->>G: Từ chối
    end
```

1. Gate Staff gửi QR, Show và cổng.
2. Trước transaction, Ticket kiểm tra hash QR, cửa sổ check-in, phân công staff và cổng. Lời gọi Event hoặc Venue nằm ở bước này.
3. Trong một transaction, Ticket khóa vé, kiểm tra lại trạng thái `ACTIVE`, chuyển sang `USED` và ghi một check-in thành công.

Không giữ khóa Ticket trong lúc gọi Event hoặc Venue. Trong MVP, check-in phụ thuộc vào việc hai service này sẵn sàng.

Cửa sổ check-in: từ 2 giờ trước giờ bắt đầu đến 30 phút sau giờ kết thúc Show.

## 5. Những việc context không được làm

- Reservation không gọi Event hoặc Venue khi provision.
- Reservation không gọi Payment để tự chạy checkout.
- Payment không cập nhật Order.
- Order không sửa Show Seat hoặc Reservation Item.
- Ticket không phát vé vì Payment đã Authorize hoặc Capture, nếu Order chưa `CONFIRMED`.
- Không service nào đọc database của service khác.
