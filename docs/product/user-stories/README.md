# SeatFlow — User Story Specification

| Thuộc tính | Giá trị |
|---|---|
| Phiên bản | 0.1.0 |
| Baseline | [`PRS.md`](../PRS.md) v1.2.0, [`DECISION_LOG.md`](../DECISION_LOG.md) |
| Trạng thái | Đã review, dùng làm đầu vào cho Use Case |
| Bước tiếp theo | [`Use Case Specification`](../use-cases/README.md) đã review |

Mỗi story có acceptance criteria. Các tiêu chí dùng mã AT trong PRS khi story bao phủ kịch bản nghiệm thu đó.

## Epic

| Epic | Actor | Phạm vi |
|---|---|---|
| E1 | Attendee, Admin | Tài khoản và phân quyền |
| E2 | Organizer | Địa điểm, sự kiện, suất diễn, hạng vé |
| E3 | Attendee | Tìm sự kiện và xem ghế |
| E4 | Attendee | Giữ ghế |
| E5 | Attendee | Checkout và thanh toán |
| E6 | Attendee, Admin | Vé và thay thế vé |
| E7 | Gate Staff | Check-in |
| E8 | Admin | Quản trị nền tảng |

---

## E1 — Tài khoản và phân quyền

### US-01 Đăng ký và đăng nhập

Là Attendee, tôi muốn đăng ký và đăng nhập để mua vé.

- Đăng ký tạo được tài khoản mới.
- Đăng nhập sai bị từ chối.
- API được bảo vệ từ chối request không có xác thực.

### US-02 Phân quyền theo vai trò

Là hệ thống, tôi muốn kiểm tra vai trò để Attendee, Organizer, Gate Staff và Admin chỉ làm đúng việc của mình.

- Attendee không gọi được thao tác Organizer.
- Gate Staff không check-in ngoài phạm vi được phân công.
- Thao tác Admin yêu cầu vai trò quản trị.

---

## E2 — Organizer

### US-03 Dùng sơ đồ địa điểm có phiên bản

Là Organizer, tôi muốn gắn Show với một phiên bản sơ đồ để ghế của Show không đổi khi sơ đồ được cập nhật.

- Show đã công bố tham chiếu đúng một layout version.
- Đổi sơ đồ tạo version mới.
- Show cũ giữ version ban đầu. AT-12.

### US-04 Tạo Event và Show

Là Organizer, tôi muốn tạo Event và nhiều Show, mỗi Show có thời gian bắt đầu, kết thúc và layout version.

- Event và Show bắt đầu ở `DRAFT`.
- Vòng đời mỗi loại là `DRAFT`, `PUBLISHED`, `CANCELLED`, `COMPLETED`.

### US-05 Cấu hình hạng vé

Là Organizer, tôi muốn đặt giá VND, khu vực ghế được áp dụng, và `max_per_order` từ 1 đến 4 cho từng hạng vé.

- Giá lưu là số nguyên VND.
- Ghế ngoài khu vực của hạng vé không được bán theo hạng đó.

### US-06 Công bố Show và khởi tạo tồn kho

Là Organizer, tôi muốn công bố một Show để Reservation tạo tồn kho ghế.

- Publish Event không tự mở bán mọi Show.
- Show chỉ bán được khi Show `PUBLISHED`, inventory `READY`, và đang trong cửa sổ bán.
- Provision thất bại thì Show không mở bán.

---

## E3 — Khám phá

### US-07 Xem sự kiện đã công bố

Là Attendee, tôi muốn xem Event và Show đã công bố.

- Show `DRAFT` không hiện với Attendee.
- Event `PUBLISHED` vẫn có thể chứa Show chưa mở bán.

### US-08 Xem sơ đồ ghế

Là Attendee, tôi muốn xem ghế và tình trạng hiện tại.

- Tình trạng ghế lấy từ Reservation Service.
- Dữ liệu ghế là ảnh chụp tại thời điểm truy vấn.
- API trả `control_version`.

---

## E4 — Giữ ghế

### US-09 Giữ một hoặc nhiều ghế

Là Attendee, tôi muốn giữ các ghế đã chọn.

- Reservation mới ở `ACTIVE`. Mỗi ghế được giữ chuyển sang `HELD`.
- Hết hạn ban đầu là 10 phút.
- Request gửi `control_version`. Version cũ bị từ chối.
- Một ghế không thuộc hai Reservation cùng lúc. AT-01.
- Nếu một ghế không giữ được, không ghế nào bị giữ. AT-02.
- Quá 4 ghế trong một Order, hoặc vượt `max_per_order` của hạng vé, thì bị từ chối. AT-16.
- Gửi lại cùng idempotency key không tạo Reservation thứ hai.

### US-10 Hết hạn giữ ghế

Là hệ thống, tôi muốn giải phóng ghế khi Reservation hết hạn.

- Ghế chỉ được giải phóng khi vẫn thuộc Reservation đó. AT-03, AT-04.
- Reservation `RECONCILIATION_REQUIRED` không bị giải phóng chỉ vì hết giờ. AT-08.
- Sau khi hết hạn hoặc hủy, ghế có thể được giữ lại bởi Reservation khác.

---

## E5 — Checkout và thanh toán

### US-11 Bắt đầu checkout

Là Attendee, tôi muốn tạo Order từ Reservation còn hiệu lực.

- Order bắt đầu ở `PENDING_PAYMENT`.
- Reservation chuyển `CHECKOUT_PENDING` và được gia hạn một lần tối đa 5 phút. AT-14.
- Gửi lại checkout không tạo Order trùng. AT-05.
- Giá trên Order Item là giá đã snapshot.

### US-12 Thanh toán mô phỏng

Là Attendee, tôi muốn thanh toán để Order được xác nhận.

- Mỗi Order có một Payment Intent.
- Luồng thành công đi qua authorize rồi capture.
- Authorize hoặc capture thất bại xác định thì Order không được `CONFIRMED`. AT-07.
- Kết quả attempt `UNKNOWN` làm Payment Intent `REQUIRES_RECONCILIATION` và Reservation `RECONCILIATION_REQUIRED`. AT-08.
- Authorize thành công chưa chuyển ghế sang `BOOKED`. Ghế vẫn `HELD` cho đến khi Capture thành công. AT-19.
- Capture thành công thì Order chỉ `CONFIRMED` sau khi có cả `payment.captured` và `reservation.confirmed`. AT-06, AT-23.

### US-13 Đối soát và bù trừ

Là hệ thống, tôi muốn đối soát thanh toán chưa rõ kết quả trước khi giải phóng ghế hoặc hoàn tiền.

- Chỉ giải phóng ghế sau kết quả cuối cùng và khi không còn nghĩa vụ thanh toán chưa xử lý.
- Nếu đã capture nhưng Reservation không còn giữ ghế, Order vào `COMPENSATING`, hoàn tiền, và không phát vé. AT-15.
- Capture thất bại xác định phải VOID xong mới giải phóng ghế. AT-20.
- Hết hạn trong lúc thanh toán `UNKNOWN` không giải phóng ghế. AT-21.

---

## E6 — Vé

### US-14 Phát hành vé

Là Attendee, tôi muốn nhận vé QR sau khi Order được xác nhận.

- Chỉ Order `CONFIRMED` mới phát vé.
- Mỗi Order Item tạo tối đa một vé.
- Nhận lại `order.confirmed` không tạo vé trùng. AT-09.
- Database chỉ lưu hash của QR.

### US-15 Xem vé

Là Attendee, tôi muốn xem vé và mã QR của mình.

- Chỉ chủ vé xem được vé đó.

### US-16 Thay thế vé đã vô hiệu

Là Admin hoặc nhân sự được ủy quyền, tôi muốn thay Ticket `VOIDED` chưa từng `USED`.

- Ticket cũ giữ `VOIDED`.
- Ticket mới có QR mới và `replaces_ticket_id`.
- Mỗi Ticket gốc chỉ được thay một lần.
- Ticket `USED` không được thay. AT-18.
- Một Show Seat chỉ có một Ticket `ACTIVE`.

---

## E7 — Check-in

### US-17 Check-in tại cổng

Là Gate Staff, tôi muốn quét QR để ghi nhận một lượt vào.

- Chỉ Gate Staff được phân công mới check-in được.
- Check-in chỉ mở từ 2 giờ trước giờ bắt đầu đến 30 phút sau giờ kết thúc Show. AT-17.
- Lần quét đầu chuyển vé `ACTIVE` sang `USED` và tạo một check-in. AT-10.
- Hai thiết bị quét cùng lúc chỉ một lần thành công. AT-11.
- Vé sai Show, `VOIDED`, hoặc `USED` bị từ chối.

---

## E8 — Quản trị

### US-18 Quản lý vai trò

Là Admin, tôi muốn gán và thu hồi vai trò người dùng.

- Thay đổi vai trò được phân quyền và truy vết được.

### US-19 Xem tình trạng vận hành

Là Admin, tôi muốn xem thông tin vận hành cơ bản của hệ thống.

- Chỉ Admin truy cập được thông tin này.

---

## Chưa đưa vào story

Use case chi tiết, domain event, và DDL v2.1.0 chưa thuộc tài liệu này. Các điểm sơ đồ checkout chưa có trong Decision Log mục 6 cũng chưa thành acceptance criteria.
