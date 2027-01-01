# SeatFlow — Use Case Specification

| Thuộc tính | Giá trị |
|---|---|
| Phiên bản | 0.2.1 |
| Baseline | [`PRS.md`](../PRS.md) v1.2.0, [`DECISION_LOG.md`](../DECISION_LOG.md), [`User Stories`](../user-stories/README.md) |
| Trạng thái | Đã review, dùng làm đầu vào cho Domain Model |
| Bước tiếp theo | Domain Model và Aggregate Design |

Tài liệu này mô tả tương tác giữa actor và hệ thống. Nó không định nghĩa API path hay DDL. Checkout dùng COM-01: Order gửi REST command; Reservation, Payment và Ticket trả kết quả qua Kafka. HTTP `202 Accepted` chỉ nghĩa là command đã được tiếp nhận. Các event đã được chốt cho checkout là `payment.captured`, `reservation.confirmed`, `order.confirmed` và `tickets.issued`.

## Actor

| Actor | Vai trò |
|---|---|
| Attendee | Tìm sự kiện, giữ ghế, thanh toán, xem vé |
| Organizer | Quản lý địa điểm, sự kiện, suất diễn, hạng vé |
| Gate Staff | Check-in vé tại cổng được phân công |
| Admin | Vai trò, vận hành, thay thế vé khi được ủy quyền |
| System | Hết hạn giữ ghế, đối soát thanh toán, phát hành vé |

## Danh mục

| Use Case | Actor chính | Story |
|---|---|---|
| UC-01 Đăng ký | Attendee | US-01 |
| UC-02 Đăng nhập | Attendee, Organizer, Gate Staff, Admin | US-01, US-02 |
| UC-03 Quản lý sơ đồ địa điểm | Organizer | US-03 |
| UC-04 Tạo Event và Show | Organizer | US-04 |
| UC-05 Cấu hình hạng vé | Organizer | US-05 |
| UC-06 Công bố Show | Organizer | US-06 |
| UC-07 Xem sự kiện đã công bố | Attendee | US-07 |
| UC-08 Xem sơ đồ ghế | Attendee | US-08 |
| UC-09 Giữ ghế | Attendee | US-09 |
| UC-10 Hết hạn giữ ghế | System | US-10 |
| UC-10b Hủy checkout | Attendee | US-10, US-13 |
| UC-11 Bắt đầu checkout | Attendee | US-11 |
| UC-12 Thanh toán | Attendee | US-12 |
| UC-13 Đối soát và bù trừ | System | US-13 |
| UC-14 Phát hành vé | System | US-14 |
| UC-15 Xem vé | Attendee | US-15 |
| UC-16 Thay thế vé | Admin | US-16 |
| UC-17 Check-in | Gate Staff | US-17 |
| UC-18 Quản lý vai trò | Admin | US-18 |
| UC-19 Xem vận hành | Admin | US-19 |

```mermaid
flowchart LR
    attendee[Attendee]
    organizer[Organizer]
    staff[Gate Staff]
    admin[Admin]
    system[System]

    attendee --> UC01[UC-01 Đăng ký]
    attendee --> UC02[UC-02 Đăng nhập]
    organizer --> UC02
    staff --> UC02
    admin --> UC02
    organizer --> UC03[UC-03 Sơ đồ]
    organizer --> UC04[UC-04 Event và Show]
    organizer --> UC05[UC-05 Hạng vé]
    organizer --> UC06[UC-06 Công bố Show]
    attendee --> UC07[UC-07 Xem sự kiện]
    attendee --> UC08[UC-08 Xem ghế]
    attendee --> UC09[UC-09 Giữ ghế]
    system --> UC10[UC-10 Hết hạn]
    attendee --> UC11[UC-11 Checkout]
    attendee --> UC12[UC-12 Thanh toán]
    system --> UC13[UC-13 Đối soát]
    system --> UC14[UC-14 Phát vé]
    attendee --> UC15[UC-15 Xem vé]
    admin --> UC16[UC-16 Thay vé]
    staff --> UC17[UC-17 Check-in]
    admin --> UC18[UC-18 Vai trò]
    admin --> UC19[UC-19 Vận hành]
```

---

## UC-01 Đăng ký

- **Actor:** Attendee
- **Tiền điều kiện:** Email chưa được dùng.
- **Luồng chính:**
  1. Attendee mở đăng ký. Ứng dụng chuyển sang Keycloak (OIDC + PKCE).
  2. Keycloak tạo tài khoản. Identity tạo hồ sơ với `id` = `sub` khi có request xác thực đầu tiên.
  3. Hệ thống xác nhận đăng ký thành công.
- **Luồng ngoại lệ:** Email đã tồn tại hoặc dữ liệu không hợp lệ thì từ chối, không tạo tài khoản.
- **Hậu điều kiện:** Tài khoản mới tồn tại trên Keycloak và có thể đăng nhập.

## UC-02 Đăng nhập

- **Actor:** Attendee, Organizer, Gate Staff, Admin
- **Tiền điều kiện:** Tài khoản đã tồn tại.
- **Luồng chính:**
  1. Actor đăng nhập trên Keycloak.
  2. Keycloak cấp phiên và JWT. Ứng dụng gọi API bằng Bearer token.
  3. Gateway và service xác minh JWT, rồi kiểm tra vai trò.
- **Luồng ngoại lệ:**
  - Sai thông tin đăng nhập thì từ chối.
  - Request không có xác thực vào chức năng được bảo vệ thì bị từ chối.
  - Attendee gọi thao tác Organizer thì bị từ chối.
- **Hậu điều kiện:** Actor đã xác thực trong phạm vi vai trò của mình.

## UC-03 Quản lý sơ đồ địa điểm

- **Actor:** Organizer
- **Tiền điều kiện:** Organizer đã đăng nhập và có quyền trên địa điểm.
- **Luồng chính:**
  1. Organizer chọn hoặc tạo địa điểm.
  2. Hệ thống lưu section, hàng và ghế theo một layout version.
  3. Khi sơ đồ thay đổi, hệ thống tạo version mới.
- **Luồng ngoại lệ:** Sửa trực tiếp version đã được Show tham chiếu thì bị từ chối.
- **Hậu điều kiện:** Show cũ vẫn trỏ tới layout version ban đầu. AT-12.

## UC-04 Tạo Event và Show

- **Actor:** Organizer
- **Tiền điều kiện:** Organizer đã đăng nhập. Layout version hợp lệ đã tồn tại.
- **Luồng chính:**
  1. Organizer tạo Event ở `DRAFT`.
  2. Organizer tạo một hoặc nhiều Show, mỗi Show có thời gian bắt đầu, thời gian kết thúc và layout version.
  3. Show bắt đầu ở `DRAFT`, inventory `NOT_STARTED`.
- **Luồng ngoại lệ:** Thiếu thời gian hoặc layout version không hợp lệ thì từ chối.
- **Hậu điều kiện:** Event và Show tồn tại ở `DRAFT`. Vòng đời sau đó chỉ gồm `DRAFT`, `PUBLISHED`, `CANCELLED`, `COMPLETED`.

## UC-05 Cấu hình hạng vé

- **Actor:** Organizer
- **Tiền điều kiện:** Show còn ở trạng thái cho phép cấu hình.
- **Luồng chính:**
  1. Organizer tạo hạng vé với giá VND dạng số nguyên.
  2. Organizer gắn các section được phép bán.
  3. Organizer đặt `max_per_order` từ 1 đến 4.
- **Luồng ngoại lệ:** Giá không phải số nguyên VND, hoặc `max_per_order` ngoài khoảng 1 đến 4, thì từ chối.
- **Hậu điều kiện:** Hạng vé gắn với Show và các section được phép.

## UC-06 Công bố Show

- **Actor:** Organizer
- **Tiền điều kiện:** Show có layout version, hạng vé và cửa sổ bán.
- **Luồng chính:**
  1. Organizer yêu cầu công bố Show.
  2. Hệ thống chuyển Show sang quá trình provision inventory.
  3. Reservation Service tạo Show Seat cho từng ghế của layout version.
  4. Khi provision thành công, inventory là `READY`.
- **Luồng ngoại lệ:**
  - Provision thất bại thì inventory `FAILED` và Show không mở bán.
  - Publish Event không tự công bố mọi Show.
- **Hậu điều kiện:** Show chỉ bán được khi `PUBLISHED`, inventory `READY`, và thời điểm hiện tại nằm trong cửa sổ bán.

## UC-07 Xem sự kiện đã công bố

- **Actor:** Attendee
- **Tiền điều kiện:** Không bắt buộc đăng nhập để xem danh sách công khai.
- **Luồng chính:**
  1. Attendee mở danh sách sự kiện.
  2. Hệ thống trả Event `PUBLISHED` và các Show được phép hiển thị.
- **Luồng ngoại lệ:** Show `DRAFT` không xuất hiện.
- **Hậu điều kiện:** Attendee thấy Event công khai. Một Show trong Event đó vẫn có thể chưa mở bán.

## UC-08 Xem sơ đồ ghế

- **Actor:** Attendee
- **Tiền điều kiện:** Show đã công bố.
- **Luồng chính:**
  1. Attendee mở sơ đồ ghế của Show.
  2. Reservation Service trả trạng thái ghế và `control_version`.
- **Luồng ngoại lệ:** Show chưa sẵn sàng bán thì không trả tồn kho như đang mở bán.
- **Hậu điều kiện:** Attendee có ảnh chụp trạng thái ghế tại thời điểm truy vấn. Trạng thái có thể đổi trước khi giữ ghế.

## UC-09 Giữ ghế

- **Actor:** Attendee
- **Tiền điều kiện:** Attendee đã đăng nhập. Show đang bán được. Attendee đã đọc `control_version`.
- **Luồng chính:**
  1. Attendee gửi danh sách ghế và `control_version`.
  2. Hệ thống kiểm tra version, giới hạn 4 vé của Order, và `max_per_order` của từng hạng vé.
  3. Hệ thống khóa các Show Seat theo thứ tự xác định.
  4. Nếu mọi ghế còn giữ được, hệ thống tạo Reservation `ACTIVE`, chuyển ghế sang `HELD`, và đặt hạn 10 phút.
- **Luồng ngoại lệ:**
  - `control_version` cũ thì trả xung đột, không giữ ghế.
  - Một ghế không khả dụng thì toàn bộ yêu cầu thất bại. AT-01, AT-02.
  - Vượt 4 vé hoặc vượt `max_per_order` thì từ chối. AT-16.
  - Gửi lại cùng idempotency key thì trả lại kết quả cũ, không tạo Reservation thứ hai.
- **Hậu điều kiện:** Reservation `ACTIVE`, các ghế `HELD`, `expires_at` sau 10 phút.

## UC-10 Hết hạn giữ ghế

- **Actor:** System
- **Tiền điều kiện:** Reservation đã quá `expires_at`.
- **Luồng chính — chưa có Order:**
  1. Reservation `ACTIVE` đến hạn.
  2. Reservation Service chuyển Reservation sang `EXPIRED`.
  3. Reservation Service giải phóng mọi ghế còn thuộc Reservation đó.
- **Luồng chính — đã có Order:**
  1. Reservation `CHECKOUT_PENDING` đến hạn.
  2. Order Service kiểm tra thanh toán.
  3. Nếu chưa có thanh toán đang xử lý: Order `EXPIRED`, Reservation `EXPIRED`, ghế được giải phóng.
  4. Nếu Payment đã `AUTHORIZED`: yêu cầu VOID và chờ kết quả xác định.
  5. Nếu Payment `UNKNOWN`: Order `PAYMENT_RECONCILIATION_REQUIRED`, Reservation `RECONCILIATION_REQUIRED`, ghế vẫn `HELD`.
- **Luồng ngoại lệ:**
  - Reservation Service không tự giải phóng ghế khi giao dịch thanh toán chưa có kết quả xác định. AT-08, AT-21.
  - Ghế đã thuộc Reservation mới thì worker cũ không đổi quyền sở hữu. AT-04.
- **Hậu điều kiện:** Ghế chỉ được giải phóng khi Reservation Service xác nhận quyền sở hữu và không còn nghĩa vụ thanh toán chưa xử lý. AT-03.

## UC-10b Hủy checkout

- **Actor:** Attendee
- **Tiền điều kiện:** Attendee là chủ Reservation hoặc Order.
- **Luồng chính:**
  1. Nếu thanh toán chưa bắt đầu: Order `CANCELLED`, Reservation `CANCELLED`, ghế được giải phóng.
  2. Nếu Authorize hoặc Capture đang xử lý: Order `CANCEL_PENDING`, Reservation vẫn giữ ghế. AT-22.
  3. Nếu đã Authorize: chỉ giải phóng ghế sau khi VOID được xác nhận.
- **Luồng ngoại lệ:** Capture đã thành công thì không hủy như thao tác thông thường. Nếu không hoàn tất nghiệp vụ thì đi quy trình bù trừ.
- **Hậu điều kiện:** Ghế chỉ được giải phóng khi không còn authorization hoặc capture chưa xử lý xong.

## UC-11 Bắt đầu checkout

- **Actor:** Attendee
- **Tiền điều kiện:** Reservation `ACTIVE` và còn hạn. Attendee là chủ Reservation.
- **Luồng chính:**
  1. Attendee bắt đầu checkout.
  2. Hệ thống tạo Order `PENDING_PAYMENT` từ snapshot giá của Reservation.
  3. Reservation chuyển `CHECKOUT_PENDING`.
  4. Nếu chưa từng gia hạn, hệ thống gia hạn tối đa 5 phút.
- **Luồng ngoại lệ:**
  - Reservation hết hạn hoặc không thuộc Attendee thì từ chối.
  - Gửi lại checkout không tạo Order thứ hai. AT-05.
- **Hậu điều kiện:** Có đúng một Order cho lần checkout đó. Tổng thời gian giữ không vượt quá 15 phút trong luồng thông thường. AT-14.

## UC-12 Thanh toán

- **Actor:** Attendee
- **Tiền điều kiện:** Order `PENDING_PAYMENT`. Reservation `CHECKOUT_PENDING`.
- **Luồng chính:**
  1. Hệ thống tạo một Payment Intent `CREATED` cho Order.
  2. Order gửi REST command Authorize. Payment trả `202 Accepted` khi đã tiếp nhận. Intent chuyển `PROCESSING` rồi `AUTHORIZED` nếu thành công.
  3. Ghế vẫn `HELD`. Reservation chưa `CONFIRMED`. AT-19.
  4. Order gửi REST command Capture. Payment trả `202 Accepted`. Intent chuyển `CAPTURE_PROCESSING` rồi `CAPTURED`.
  5. Payment publish `payment.captured`. Order gửi REST command xác nhận Reservation. Reservation publish `reservation.confirmed` sau khi ghế thành `BOOKED`.
  6. Order chỉ chuyển `CONFIRMED` khi đã nhận đủ `payment.captured` và `reservation.confirmed`.
- **Luồng ngoại lệ:**
  - Authorize thất bại xác định: Order không thành `CONFIRMED`. AT-07.
  - Capture thất bại xác định: phải VOID authorization trước khi giải phóng ghế. VOID chưa xong thì ghế vẫn `HELD`. AT-20.
  - Attempt trả `UNKNOWN`: Intent thành `REQUIRES_RECONCILIATION`, Reservation thành `RECONCILIATION_REQUIRED`, Order thành `PAYMENT_RECONCILIATION_REQUIRED`. Ghế chưa được giải phóng. AT-08.
  - REST Capture bị timeout: Order không kết luận thất bại, không gửi Capture mới với idempotency key khác. AT-24.
- **Hậu điều kiện thành công:** Order `CONFIRMED`, sẵn sàng cho UC-14. AT-06, AT-23.

## UC-13 Đối soát và bù trừ

- **Actor:** System
- **Tiền điều kiện:** Payment Intent `REQUIRES_RECONCILIATION`, hoặc đã capture nhưng Reservation không còn giữ ghế.
- **Luồng chính:**
  1. Hệ thống hỏi lại nhà cung cấp mô phỏng để lấy kết quả cuối cùng.
  2. Nếu thanh toán thất bại xác định và không còn nghĩa vụ thanh toán, hệ thống giải phóng ghế còn thuộc Reservation đó.
  3. Nếu đã capture nhưng Reservation không còn sở hữu ghế, Order chuyển `COMPENSATING`, hoàn tiền, rồi `COMPENSATED`.
- **Luồng ngoại lệ:** Chưa có kết quả cuối cùng thì không giải phóng ghế và không phát vé.
- **Hậu điều kiện:** Không phát vé cho Order `COMPENSATING` hoặc `COMPENSATED`. AT-15.

## UC-14 Phát hành vé

- **Actor:** System
- **Tiền điều kiện:** Order Service đã nhận đủ `payment.captured` và `reservation.confirmed`, đã chuyển Order sang `CONFIRMED`, và đã publish `order.confirmed`.
- **Luồng chính:**
  1. Ticket Service nhận `order.confirmed`.
  2. Ticket Service kiểm tra schema, phiên bản event và inbox `event_id`.
  3. Trong một transaction, hệ thống tạo toàn bộ Ticket `ACTIVE` của Order, mỗi Order Item một vé, QR mới, chỉ lưu hash.
  4. Hệ thống publish `tickets.issued`.
- **Luồng ngoại lệ:**
  - Order chưa `CONFIRMED` thì không có `order.confirmed` để phát vé. AT-23.
  - Nhận lại `order.confirmed` không tạo Ticket trùng. AT-09.
  - Lỗi giữa chừng thì rollback toàn bộ vé của Order và cho phép retry.
- **Hậu điều kiện:** Mỗi Order Item có tối đa một Ticket. Mỗi Show Seat có tối đa một Ticket `ACTIVE`. Không cần Admin duyệt.

## UC-15 Xem vé

- **Actor:** Attendee
- **Tiền điều kiện:** Attendee đã đăng nhập và là chủ vé.
- **Luồng chính:**
  1. Attendee mở danh sách vé.
  2. Hệ thống trả vé và QR để sử dụng.
- **Luồng ngoại lệ:** Người khác không xem được vé không thuộc mình.
- **Hậu điều kiện:** Chủ vé xem được vé `ACTIVE` của mình.

## UC-16 Thay thế vé

- **Actor:** Admin hoặc nhân sự được ủy quyền
- **Tiền điều kiện:** Ticket đang `VOIDED` và chưa từng `USED`. Ticket gốc chưa từng được thay thế.
- **Luồng chính:**
  1. Actor yêu cầu thay vé.
  2. Hệ thống giữ Ticket cũ ở `VOIDED`.
  3. Hệ thống tạo Ticket mới `ACTIVE`, QR mới, và lưu `replaces_ticket_id`.
- **Luồng ngoại lệ:** Ticket `USED`, hoặc đã được thay một lần, thì từ chối. AT-18.
- **Hậu điều kiện:** Show Seat chỉ còn một Ticket `ACTIVE`.

## UC-17 Check-in

- **Actor:** Gate Staff
- **Tiền điều kiện:** Gate Staff đã đăng nhập và được phân công cho Show và cổng.
- **Luồng chính:**
  1. Gate Staff gửi QR, Show và cổng.
  2. Hệ thống kiểm tra hash QR, trạng thái vé, Show, quyền staff và cửa sổ check-in.
  3. Trong một transaction, vé chuyển `ACTIVE` sang `USED` và hệ thống ghi một check-in thành công.
- **Luồng ngoại lệ:**
  - Ngoài cửa sổ từ 2 giờ trước giờ bắt đầu đến 30 phút sau giờ kết thúc thì từ chối. AT-17.
  - Vé `USED`, `VOIDED`, sai Show, hoặc QR không hợp lệ thì từ chối. AT-10.
  - Hai lần quét đồng thời chỉ một lần thành công. AT-11.
- **Hậu điều kiện:** Vé `USED` có đúng một check-in thành công.

## UC-18 Quản lý vai trò

- **Actor:** Admin
- **Tiền điều kiện:** Admin đã đăng nhập.
- **Luồng chính:**
  1. Admin gán hoặc thu hồi vai trò.
  2. Hệ thống lưu thay đổi và dấu vết thao tác.
- **Luồng ngoại lệ:** Người không phải Admin bị từ chối.
- **Hậu điều kiện:** Vai trò mới có hiệu lực cho các request sau.

## UC-19 Xem vận hành

- **Actor:** Admin
- **Tiền điều kiện:** Admin đã đăng nhập.
- **Luồng chính:**
  1. Admin mở thông tin vận hành cơ bản.
  2. Hệ thống trả trạng thái phục vụ theo dõi.
- **Luồng ngoại lệ:** Người không phải Admin bị từ chối.
- **Hậu điều kiện:** Không thay đổi dữ liệu nghiệp vụ.

---

## Ngoài phạm vi tài liệu này

Event Catalog checkout nằm ở [`DOMAIN_EVENTS_AND_COMMANDS.md`](../../domain/DOMAIN_EVENTS_AND_COMMANDS.md) 0.5.0. Database Design hiện tại là [`v2.1.0`](../../database/v2.1.0/README.md). Domain Model nằm ở [`docs/domain/`](../../domain/DOMAIN_MODEL.md). COM-01 đã chốt cách giao tiếp: REST cho command, Kafka cho event.
