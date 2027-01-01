# SeatFlow — TÀI LIỆU ĐẶC TẢ YÊU CẦU SẢN PHẨM (PRS)

**Phiên bản tài liệu:** 1.2.0  
**Dự án:** SeatFlow  
**Trạng thái:** Baseline MVP — các quyết định OD-01 đến OD-09 đã chốt  
**Tài liệu liên quan:** [`PROJECT_CONTEXT.md`](PROJECT_CONTEXT.md) v1.0.0, [`DECISION_LOG.md`](DECISION_LOG.md)

Phiên bản 1.2.0 bổ sung quy tắc ghế sau Authorize, Expire, Cancel và điều kiện phát hành vé theo Decision Log mục 6. Database Design v2.0.0 không còn là nguồn chuẩn ở các điểm mâu thuẫn với tài liệu này.

---

## 1. Mục đích tài liệu

Tài liệu này xác định các yêu cầu chức năng, quy tắc nghiệp vụ, yêu cầu phi chức năng và tiêu chí nghiệm thu cho phiên bản MVP của SeatFlow.

Đây là tài liệu tham chiếu chính phục vụ quá trình triển khai, kiểm thử và đưa ra các quyết định về kiến trúc hệ thống.

---

## 2. Mục tiêu sản phẩm

Phiên bản MVP cần chứng minh được các năng lực sau:

1. Người dùng có thể tìm kiếm sự kiện và mua vé theo chỗ ngồi cố định.
2. Tồn kho ghế luôn nhất quán khi có nhiều yêu cầu đồng thời.
3. Reservation hết hạn được xử lý an toàn.
4. Đơn hàng và thanh toán có thể được điều phối giữa các dịch vụ độc lập.
5. Vé được phát hành đáng tin cậy sau khi đơn hàng được xác nhận.
6. Quy trình check-in ngăn chặn việc sử dụng vé trùng lặp.

---

## 3. Yêu cầu chức năng

### FR-01: Quản lý tài khoản và xác thực

**Mô tả:** Người dùng có thể xác thực danh tính và truy cập các chức năng theo vai trò được cấp.

**Yêu cầu:**

- FR-01.1: Người dùng có thể đăng ký tài khoản.
- FR-01.2: Người dùng có thể đăng nhập.
- FR-01.3: Hệ thống xác thực các yêu cầu API.
- FR-01.4: Hệ thống hỗ trợ phân quyền dựa trên vai trò (Role-based Access Control).
- FR-01.5: Các thao tác dành cho Organizer và Gate Staff yêu cầu quyền truy cập phù hợp.

**Tiêu chí nghiệm thu:**

- Người dùng chưa xác thực không thể truy cập các chức năng được bảo vệ.
- Attendee không thể thực hiện các thao tác chỉ dành cho Organizer.
- Gate Staff không thể truy cập chức năng check-in ngoài phạm vi được phân quyền.

### FR-02: Quản lý địa điểm tổ chức

**Mô tả:** Nhà tổ chức có thể sử dụng các sơ đồ chỗ ngồi có sẵn của địa điểm để cấu hình sự kiện.

**Yêu cầu:**

- FR-02.1: Hệ thống lưu trữ thông tin các địa điểm tổ chức.
- FR-02.2: Một địa điểm bao gồm các khu vực (Section), hàng ghế (Row) và ghế (Seat).
- FR-02.3: Sơ đồ địa điểm hỗ trợ quản lý phiên bản.
- FR-02.4: Một suất diễn đã công bố phải tham chiếu đến một phiên bản sơ đồ cụ thể.
- FR-02.5: Không được chỉnh sửa trực tiếp phiên bản sơ đồ đã được một suất diễn tham chiếu.

**Tiêu chí nghiệm thu:**

- Mỗi suất diễn phải tham chiếu đến một phiên bản sơ đồ hợp lệ.
- Khi sơ đồ chỗ ngồi thay đổi, hệ thống phải tạo phiên bản mới.
- Các suất diễn hiện có vẫn giữ nguyên tham chiếu đến phiên bản sơ đồ ban đầu.

### FR-03: Quản lý sự kiện và suất diễn

**Mô tả:** Nhà tổ chức có thể tạo sự kiện và cấu hình các suất diễn theo lịch cụ thể.

**Yêu cầu:**

- FR-03.1: Organizer có thể tạo sự kiện.
- FR-03.2: Organizer có thể cấu hình thông tin sự kiện.
- FR-03.3: Một sự kiện có thể bao gồm nhiều suất diễn.
- FR-03.4: Một suất diễn có thời gian bắt đầu và phiên bản sơ đồ địa điểm.
- FR-03.5: Organizer có thể cấu hình các hạng vé.
- FR-03.6: Mỗi hạng vé xác định giá và những khu vực ghế được phép áp dụng.
- FR-03.7: Organizer có thể công bố một suất diễn.
- FR-03.8: Hệ thống cho phép hủy hoặc hoàn tất một suất diễn. Việc còn bán được hay không được xác định bằng trạng thái Show, cửa sổ mở/đóng bán và trạng thái provision inventory.
- FR-03.9: Publish Event không đồng nghĩa mọi Show của Event đó được mở bán.

**Vòng đời của Event:**

- `DRAFT`: Bản nháp.
- `PUBLISHED`: Đã công bố.
- `CANCELLED`: Đã hủy.
- `COMPLETED`: Đã hoàn tất.

**Vòng đời của Show:**

- `DRAFT`: Bản nháp.
- `PUBLISHED`: Đã công bố.
- `CANCELLED`: Đã hủy.
- `COMPLETED`: Đã hoàn tất.

**Vòng đời khởi tạo tồn kho (Provisioning):**

- `NOT_STARTED`: Chưa bắt đầu.
- `PROVISIONING`: Đang khởi tạo.
- `READY`: Đã sẵn sàng.
- `FAILED`: Khởi tạo thất bại.

**Tiêu chí nghiệm thu:**

- Một suất diễn không thể bắt đầu bán vé khi quá trình khởi tạo tồn kho chưa ở trạng thái `READY`.
- Suất diễn đã công bố phải tham chiếu đến phiên bản sơ đồ địa điểm hợp lệ.
- Hệ thống không được bán các ghế không thuộc phạm vi áp dụng của hạng vé tương ứng.

### FR-04: Tìm kiếm và khám phá sự kiện

**Mô tả:** Người tham dự có thể tìm kiếm và xem những sự kiện đã được công bố.

**Yêu cầu:**

- FR-04.1: Người tham dự có thể xem danh sách sự kiện đã công bố.
- FR-04.2: Người tham dự có thể xem các suất diễn khả dụng.
- FR-04.3: Người tham dự có thể xem thông tin chi tiết sự kiện và suất diễn.
- FR-04.4: Người tham dự có thể xem sơ đồ ghế.
- FR-04.5: Người tham dự có thể xem tình trạng khả dụng của ghế.

**Tiêu chí nghiệm thu:**

- Suất diễn ở trạng thái bản nháp hoặc chưa được công bố không hiển thị cho người tham dự thông thường.
- Tình trạng ghế được lấy từ Reservation Service.
- Frontend phải xem dữ liệu tình trạng ghế là một ảnh chụp tại thời điểm truy vấn; trạng thái này có thể thay đổi trước khi yêu cầu giữ chỗ được xử lý.

### FR-05: Giữ chỗ ngồi

**Mô tả:** Người tham dự có thể tạm thời giữ một hoặc nhiều ghế còn khả dụng trong một suất diễn.

**Yêu cầu:**

- FR-05.1: Người tham dự có thể gửi yêu cầu giữ một hoặc nhiều ghế.
- FR-05.2: Hệ thống xác thực tất cả ghế được yêu cầu thuộc đúng suất diễn.
- FR-05.3: Hệ thống xác thực điều kiện bán vé và quyền sử dụng ghế.
- FR-05.4: Hệ thống giữ toàn bộ ghế trong cùng một giao dịch nguyên tử.
- FR-05.5: Reservation ban đầu giữ ghế 10 phút. Nếu checkout bắt đầu khi Reservation còn hiệu lực, hệ thống cho phép gia hạn một lần tối đa 5 phút. Tổng thời gian giữ thông thường tối đa 15 phút.
- FR-05.6: Hệ thống từ chối yêu cầu nếu có ghế không khả dụng.
- FR-05.7: Hệ thống giải phóng Reservation hết hạn một cách an toàn, trừ khi Reservation đang `RECONCILIATION_REQUIRED`.
- FR-05.8: Hệ thống ngăn tiến trình hết hạn cũ giải phóng ghế đang được một Reservation mới sở hữu. Mọi lần giải phóng kiểm tra `current_reservation_id` và trạng thái Show Seat.
- FR-05.9: Request giữ ghế gửi `control_version` mà client đã đọc. Version không khớp projection hiện tại thì hệ thống trả lỗi xung đột.
- FR-05.10: Một Order có tối đa 4 vé. Mỗi Ticket Tier có `max_per_order` từ 1 đến 4. Giới hạn áp dụng là giá trị nhỏ hơn giữa hai mức này.

**Vòng đời Reservation:**

- `ACTIVE`: Reservation đang giữ ghế hợp lệ.
- `CHECKOUT_PENDING`: Checkout đã bắt đầu, đang xử lý thanh toán.
- `RECONCILIATION_REQUIRED`: Kết quả thanh toán chưa xác định, cần đối soát. Ghế vẫn thuộc Reservation này.
- `CONFIRMED`: Reservation đã được xác nhận.
- `EXPIRED`: Reservation hết hạn và ghế được giải phóng.
- `CANCELLED`: Reservation bị hủy.
- `RELEASED`: Thanh toán thất bại và authorization đã được VOID an toàn; ghế đã được giải phóng.

`ACTIVE` là trạng thái Reservation. `HELD` là trạng thái Show Seat.

**Quy tắc ghế trong thanh toán:**

- Authorize thành công không chuyển ghế sang `BOOKED`.
- Ghế tiếp tục `HELD` trong lúc Capture đang xử lý.
- Capture thành công mới cho phép xác nhận Reservation và chuyển ghế sang `BOOKED`.
- Capture thất bại xác định thì phải VOID authorization trước khi giải phóng ghế.
- Capture `UNKNOWN`, hoặc VOID chưa có kết quả xác định, thì không giải phóng ghế.

**Vòng đời tồn kho ghế:**

- `AVAILABLE`: Có thể đặt.
- `HELD`: Đang được giữ tạm thời.
- `BOOKED`: Đã được bán.
- `BLOCKED`: Bị khóa, không cho phép đặt.

**Tiêu chí nghiệm thu:**

- Một ghế không thể được hai Reservation sở hữu đồng thời.
- Một yêu cầu giữ nhiều ghế phải giữ được toàn bộ ghế hoặc không giữ ghế nào.
- Reservation đã hết hạn không thể được sử dụng để hoàn tất một giao dịch mua mới.
- Ghế chỉ được giải phóng nếu quyền sở hữu hiện tại của ghế vẫn thuộc Reservation đang được xử lý hết hạn.
- Reservation Service không được thực hiện lời gọi đến dịch vụ bên ngoài trong khi đang giữ khóa các hàng dữ liệu trong database.

### FR-06: Quản lý đơn hàng

**Mô tả:** Hệ thống tạo và quản lý đơn hàng mua vé của khách hàng.

**Yêu cầu:**

- FR-06.1: Đơn hàng được tạo từ một Reservation hợp lệ.
- FR-06.2: Một đơn hàng có thể bao gồm một hoặc nhiều mục vé.
- FR-06.3: Mỗi mục đơn hàng lưu lại bản chụp giá tại thời điểm mua.
- FR-06.4: Đơn hàng theo dõi trạng thái thanh toán và xác nhận.
- FR-06.5: Hệ thống ngăn việc tạo nhiều đơn hàng cho cùng một yêu cầu checkout.

**Vòng đời Order:**

- `PENDING_PAYMENT`: Order chờ thanh toán.
- `PAYMENT_PROCESSING`: Đang xử lý thanh toán.
- `CONFIRMED`: Order đã được xác nhận.
- `PAYMENT_FAILED`: Thanh toán thất bại xác định.
- `EXPIRED`: Order hết hạn trước khi thanh toán hoàn tất.
- `CANCELLED`: Order bị hủy.
- `COMPENSATING`: Đang bù trừ sau khi đã có tác động tài chính hoặc nghiệp vụ, ví dụ đã thu tiền nhưng không xác nhận được ghế.
- `COMPENSATED`: Đã hoàn tất bù trừ.
- `CANCEL_PENDING`: Đã yêu cầu hủy trong lúc thanh toán còn đang xử lý.
- `PAYMENT_RECONCILIATION_REQUIRED`: Kết quả thanh toán chưa xác định, Order chờ đối soát.

Không dùng trạng thái `PENDING` hoặc `FAILED` chung chung.

Order chỉ chuyển `CONFIRMED` sau khi nhận đủ `payment.captured` và `reservation.confirmed`. Theo dõi phát hành vé dùng trạng thái riêng `PENDING`, `ISSUED`, `FAILED`, không thay trạng thái chính của Order.

**Tiêu chí nghiệm thu:**

- Đơn hàng không thể được xác nhận nếu chưa có kết quả thanh toán được chấp nhận.
- Các mục đơn hàng phải giữ nguyên giá đã thống nhất tại thời điểm checkout.
- Các yêu cầu checkout gửi lại không được tạo ra đơn hàng trùng lặp.

### FR-07: Xử lý thanh toán

**Mô tả:** Hệ thống xử lý thanh toán mô phỏng cho các đơn hàng của khách hàng.

**Yêu cầu:**

- FR-07.1: Trong phiên bản MVP, mỗi Order chỉ có một Payment Intent.
- FR-07.2: Hệ thống hỗ trợ mô phỏng thanh toán thành công.
- FR-07.3: Hệ thống hỗ trợ mô phỏng thanh toán thất bại.
- FR-07.4: Hệ thống hỗ trợ mô phỏng trường hợp hết thời gian chờ hoặc chưa xác định được kết quả.
- FR-07.5: Mỗi lần thử thanh toán phải được ghi nhận.
- FR-07.6: Yêu cầu thanh toán phải có cơ chế bảo vệ tính lũy đẳng.
- FR-07.7: Kết quả thanh toán chưa rõ ràng có thể được đối soát để xác định trạng thái cuối cùng.
- FR-07.8: MVP dùng hai bước Authorize rồi Capture.
- FR-07.9: `UNKNOWN` là kết quả của Payment Attempt. `REQUIRES_RECONCILIATION` là trạng thái của Payment Intent.
- FR-07.10: MVP chỉ hỗ trợ VND. Số tiền lưu bằng số nguyên.

**Vòng đời Payment Intent:**

- `CREATED`, `PROCESSING`, `AUTHORIZED`, `CAPTURE_PROCESSING`, `CAPTURED`, `FAILED`, `CANCELLED`, `VOID_PENDING`, `VOIDED`, `REQUIRES_RECONCILIATION`, `REFUND_PENDING`, `REFUNDED`.

**Vòng đời Payment Attempt:**

- `CREATED`, `PROCESSING`, `SUCCEEDED`, `FAILED`, `UNKNOWN`, `CANCELLED`.
- Thao tác: `AUTHORIZE`, `CAPTURE`, `VOID`, `REFUND`.

**Tiêu chí nghiệm thu:**

- Thanh toán thất bại rõ ràng không được phép xác nhận đơn hàng.
- Kết quả `UNKNOWN` không được xem là thất bại chắc chắn.
- Không được giải phóng tồn kho chỉ vì yêu cầu thanh toán bị hết thời gian chờ.
- Quy trình đối soát phải xác định kết quả thanh toán cuối cùng trước khi thực hiện các hành động bù trừ có thể gây mất an toàn cho tồn kho.

### FR-08: Phát hành vé điện tử

**Mô tả:** Hệ thống phát hành vé điện tử cho các đơn hàng đã được xác nhận.

**Yêu cầu:**

- FR-08.1: Quá trình phát hành vé được bắt đầu sau khi đơn hàng được xác nhận.
- FR-08.2: Mỗi mục trong đơn hàng tạo tối đa một vé.
- FR-08.3: Mỗi vé được liên kết với một suất diễn và một ghế cụ thể.
- FR-08.4: Mỗi vé chứa thông tin xác thực QR dạng mã định danh ngẫu nhiên.
- FR-08.5: Database chỉ lưu mã băm của thông tin xác thực QR, không lưu mã gốc.
- FR-08.6: Quá trình phát hành vé phải hỗ trợ xử lý lũy đẳng.
- FR-08.7: Ticket `VOIDED` được thay thế nếu chưa từng `USED`. Ticket cũ không bị xóa. Ticket mới có QR mới và lưu `replaces_ticket_id`. Mỗi Ticket gốc được thay thế tối đa một lần. Mỗi Show Seat chỉ có một Ticket `ACTIVE`.
- FR-08.8: Không phát vé cho Order đang `COMPENSATING` hoặc đã `COMPENSATED`.
- FR-08.9: Ticket Service phát vé khi nhận `order.confirmed`. Event này chỉ được publish sau khi Order đã nhận đủ `payment.captured` và `reservation.confirmed`.
- FR-08.10: Toàn bộ vé của một Order được tạo trong một transaction. Thành công thì publish `tickets.issued`.
- FR-08.11: Không cần Admin duyệt để Ticket Service được phát vé.

**Vòng đời Ticket:**

- `ACTIVE`: Vé còn hiệu lực.
- `USED`: Vé đã được sử dụng.
- `VOIDED`: Vé đã bị vô hiệu hóa.

**Tiêu chí nghiệm thu:**

- Vé không thể được phát hành cho đơn hàng chưa xác nhận.
- Việc nhận lại nhiều lần sự kiện `order.confirmed` không được tạo vé trùng lặp.
- Thông tin xác thực QR gốc không được lưu dưới dạng văn bản thuần trong database.
- Một ghế của cùng một suất diễn không được phát hành vé nhiều lần.

### FR-09: Kiểm soát vé tại cổng

**Mô tả:** Nhân viên kiểm soát vé được phân quyền có thể xác thực vé tại lối vào sự kiện.

**Yêu cầu:**

- FR-09.1: Gate Staff có thể gửi thông tin xác thực QR.
- FR-09.2: Hệ thống kiểm tra sự tồn tại và trạng thái của vé.
- FR-09.3: Hệ thống xác thực suất diễn và quyền kiểm soát cổng.
- FR-09.4: Hệ thống chuyển trạng thái vé từ `ACTIVE` sang `USED` một cách nguyên tử.
- FR-09.5: Hệ thống ghi nhận bản ghi check-in thành công.
- FR-09.6: Các lần quét lặp lại phải bị từ chối nếu vé đã được sử dụng.
- FR-09.7: Check-in mở trước giờ bắt đầu Show 2 giờ và đóng sau giờ kết thúc Show 30 phút. MVP không cho tùy chỉnh cửa sổ này.

**Tiêu chí nghiệm thu:**

- Chỉ Gate Staff được phân quyền mới có thể check-in vé.
- Một vé chỉ có một lượt check-in thành công.
- Nhiều thiết bị quét cùng một vé đồng thời không thể cùng được chấp nhận.
- Vé không hợp lệ, bị vô hiệu hóa hoặc đã sử dụng phải bị từ chối.

### FR-10: Quản trị hệ thống

**Mô tả:** Quản trị viên có thể thực hiện các thao tác quản lý ở cấp độ nền tảng.

**Yêu cầu:**

- FR-10.1: Quản trị viên có thể quản lý vai trò người dùng.
- FR-10.2: Quản trị viên có thể kiểm tra các thông tin vận hành cơ bản.
- FR-10.3: Các thao tác quản trị phải được phân quyền và có khả năng truy vết.

---

## 4. Quy tắc nghiệp vụ

| Mã | Quy tắc |
|---|---|
| BR-01 | Một Show chỉ sử dụng một phiên bản Venue Layout. |
| BR-02 | Một ghế vật lý có thể có tồn kho riêng cho nhiều Show khác nhau. |
| BR-03 | Một Show Seat chỉ có tối đa một Reservation sở hữu tại một thời điểm. |
| BR-04 | Reservation chứa nhiều ghế phải được xử lý nguyên tử. |
| BR-05 | Thời điểm hết hạn được xác định bởi trường `expires_at` có thẩm quyền của Reservation. |
| BR-06 | Redis không phải nguồn dữ liệu có thẩm quyền về tồn kho ghế. |
| BR-07 | Bản chụp giá phải nhất quán trong toàn bộ quá trình checkout. |
| BR-08 | Payment `UNKNOWN` không tương đương Payment `FAILED`. |
| BR-09 | Chỉ Order đã xác nhận mới được phép phát hành vé. |
| BR-10 | Một Order Item chỉ tạo tối đa một Ticket. |
| BR-11 | Một Ticket chỉ được check-in thành công một lần. |
| BR-12 | Một Service không được truy cập trực tiếp database của Service khác. |
| BR-13 | Consumer xử lý thông điệp bất đồng bộ phải chịu được việc nhận thông điệp trùng lặp. |
| BR-14 | Các quy trình liên dịch vụ phải xác định rõ cách xử lý lỗi và các hành động bù trừ. |

---

## 5. Yêu cầu phi chức năng

### NFR-01: Tính nhất quán dữ liệu

Hệ thống phải bảo vệ được quyền sở hữu tồn kho và tính chính xác của giao dịch mua vé.

Quy tắc quan trọng nhất:

**Một Show Seat không bao giờ được phép bán thành công cho nhiều hơn một khách hàng.**

### NFR-02: An toàn khi xử lý đồng thời

Reservation Service phải xử lý an toàn các yêu cầu giữ chỗ được gửi cùng thời điểm.

Phiên bản MVP sử dụng giao dịch PostgreSQL và cơ chế khóa hàng dữ liệu (Row-level Locking), đồng thời khóa ghế theo một thứ tự xác định để giảm nguy cơ deadlock.

### NFR-03: Tính lũy đẳng (Idempotency)

Các thao tác có khả năng được gửi lại phải ngăn chặn việc tạo ra tác động nghiệp vụ trùng lặp.

Các thao tác cần được bảo vệ bao gồm:

- Tạo Reservation.
- Bắt đầu Checkout.
- Xử lý Payment.
- Tiêu thụ sự kiện Kafka.
- Phát hành Ticket.
- Thực hiện Check-in.

### NFR-04: Độ tin cậy

Hệ thống phải có khả năng xử lý các tình huống:

- Kafka gửi thông điệp trùng lặp.
- Thông điệp đến chậm.
- Dịch vụ tạm thời không khả dụng.
- Thanh toán hết thời gian chờ.
- Reservation hết hạn.
- Lỗi xảy ra giữa các dịch vụ trong một quy trình nghiệp vụ.

### NFR-05: Bảo mật

Hệ thống phải cung cấp:

- Xác thực và phân quyền.
- Phân quyền dựa trên vai trò.
- Lưu trữ mật khẩu an toàn.
- Giao tiếp dịch vụ với dịch vụ được bảo vệ.
- Mã QR sử dụng thông tin xác thực ngẫu nhiên, khó đoán.
- Bảo vệ chức năng check-in khỏi truy cập trái phép.
- Kiểm tra và xác thực dữ liệu đầu vào.

### NFR-06: Khả năng bảo trì

- Mỗi Microservice tự quản lý logic nghiệp vụ của mình.
- Mỗi dịch vụ tự sở hữu database riêng.
- Các hợp đồng giao tiếp giữa dịch vụ phải được quản lý phiên bản.
- Logic nghiệp vụ cần có khả năng kiểm thử độc lập.
- Các quyết định kiến trúc cần được tài liệu hóa.

### NFR-07: Khả năng quan sát hệ thống (Observability)

Hệ thống cần cung cấp:

- Nhật ký ứng dụng có cấu trúc.
- Mã định danh tương quan giữa các yêu cầu (Correlation ID).
- Theo dõi luồng xử lý xuyên suốt nhiều dịch vụ (Distributed Tracing).
- Kiểm tra tình trạng hoạt động của dịch vụ.
- Chỉ số giám sát cho quy trình giữ chỗ và checkout.
- Theo dõi các sự kiện xử lý lỗi hoặc bị trì hoãn.

### NFR-08: Khả năng kiểm thử

Hệ thống cần hỗ trợ:

- Unit Test.
- Integration Test.
- Kiểm thử database bằng Testcontainers.
- Contract Test.
- End-to-end Test.
- Concurrency Test.
- Load Test cho các API quan trọng.

---

## 6. Các luồng nghiệp vụ quan trọng

### Luồng A: Công bố sự kiện

1. Organizer tạo một Event.
2. Organizer cấu hình một Show.
3. Organizer chọn phiên bản Venue Layout.
4. Organizer cấu hình Ticket Tier và điều kiện áp dụng cho từng nhóm ghế.
5. Event Service gửi yêu cầu khởi tạo tồn kho.
6. Reservation Service tạo các bản ghi Show Seat tương ứng.
7. Reservation Service thông báo kết quả khởi tạo tồn kho.
8. Show chỉ được phép bắt đầu bán vé khi đáp ứng đầy đủ điều kiện công bố và tồn kho ở trạng thái `READY`.

### Luồng B: Giữ chỗ và thanh toán

1. Attendee mở một Show đã được công bố.
2. Frontend truy vấn tình trạng ghế.
3. Attendee chọn ghế cần mua.
4. Frontend gửi yêu cầu Reservation.
5. Reservation Service xác thực và khóa các bản ghi tồn kho được yêu cầu.
6. Reservation Service giữ toàn bộ ghế trong một giao dịch nguyên tử.
7. Order Service tạo Order từ Reservation.
8. Payment Service thực hiện thanh toán mô phỏng.
9. Khi thanh toán thành công, Order được xác nhận.
10. Ticket Service nhận sự kiện xác nhận đơn hàng.
11. Ticket Service phát hành các vé điện tử.
12. Attendee có thể xem các vé đã được phát hành.

### Luồng C: Reservation hết hạn

1. Reservation được tạo kèm thời điểm hết hạn.
2. Attendee không hoàn tất quy trình checkout.
3. Tiến trình xử lý hết hạn tìm các Reservation đã đến hạn.
4. Tiến trình xác minh quyền sở hữu ghế hiện tại.
5. Hệ thống chỉ giải phóng những ghế vẫn đang thuộc Reservation đó.
6. Reservation được chuyển sang trạng thái `EXPIRED`.
7. Các ghế được giải phóng trở lại trạng thái có thể đặt.

### Luồng D: Thanh toán chưa xác định được kết quả

1. Order chuyển sang trạng thái đang xử lý thanh toán.
2. Nhà cung cấp thanh toán mô phỏng trả về kết quả chưa xác định.
3. Payment Service ghi nhận trạng thái `UNKNOWN`.
4. Hệ thống không mặc định rằng giao dịch đã thất bại.
5. Quy trình đối soát kiểm tra kết quả cuối cùng từ nhà cung cấp.
6. Hệ thống thực hiện chuyển trạng thái Order và xử lý tồn kho phù hợp sau khi đã xác định được kết quả thanh toán.

### Luồng E: Check-in vé

1. Gate Staff đăng nhập vào hệ thống.
2. Gate Staff gửi thông tin xác thực QR.
3. Ticket Service xác thực thông tin vé và quyền truy cập.
4. Ticket Service kiểm tra trạng thái hiện tại của vé.
5. Hệ thống chuyển trạng thái vé từ `ACTIVE` sang `USED` một cách nguyên tử.
6. Hệ thống tạo bản ghi check-in thành công.
7. Các lần quét tiếp theo bị từ chối.

---

## 7. Quyền sở hữu dữ liệu

| Dịch vụ | Dữ liệu chịu trách nhiệm quản lý |
|---|---|
| Identity Service | Hồ sơ người dùng SeatFlow. Keycloak giữ xác thực, vai trò nền tảng và phiên đăng nhập |
| Event Service | Sự kiện, suất diễn, hạng vé và cấu hình bán vé |
| Venue Service | Địa điểm, phiên bản sơ đồ, khu vực, hàng ghế và ghế vật lý |
| Reservation Service | Tồn kho Show Seat, Reservation, Reservation Item và bản chiếu trạng thái bán vé |
| Order Service | Order, Order Item và trạng thái checkout |
| Payment Service | Payment Intent, Payment Attempt và thông tin giao dịch với nhà cung cấp |
| Ticket Service | Ticket, mã băm thông tin xác thực QR và bản ghi check-in |

Không dịch vụ nào được phép truy vấn trực tiếp database của dịch vụ khác.

Thông tin liên dịch vụ phải được trao đổi qua API hoặc các sự kiện tích hợp bất đồng bộ.

COM-01, chốt cho MVP: REST dùng để gửi command; Kafka dùng để thông báo kết quả và sự kiện nghiệp vụ. HTTP `202 Accepted` chỉ nghĩa là yêu cầu đã được tiếp nhận. Timeout của REST command không được kết luận nghiệp vụ thất bại. Chi tiết nằm trong [`DECISION_LOG.md`](DECISION_LOG.md) mục 7.

---

## 8. Các kịch bản kiểm thử nghiệm thu MVP

| Mã | Kịch bản | Kết quả mong đợi |
|---|---|---|
| AT-01 | Hai người dùng cùng đặt một ghế tại một thời điểm | Chỉ một Reservation thành công |
| AT-02 | Người dùng yêu cầu nhiều ghế nhưng có một ghế không khả dụng | Toàn bộ yêu cầu thất bại |
| AT-03 | Một Reservation hết hạn | Các ghế vẫn thuộc Reservation đó được giải phóng |
| AT-04 | Tiến trình hết hạn cũ chạy sau khi Reservation mới đã sở hữu ghế | Quyền sở hữu mới không bị thay đổi |
| AT-05 | Yêu cầu checkout được gửi lại | Không tạo Order trùng |
| AT-06 | Thanh toán thành công | Order chuyển sang `CONFIRMED` |
| AT-07 | Thanh toán thất bại rõ ràng | Order không được xác nhận |
| AT-08 | Kết quả thanh toán là `UNKNOWN` | Reservation chuyển `RECONCILIATION_REQUIRED`; ghế không bị giải phóng chỉ vì hết giờ giữ chỗ; không phát hành vé |
| AT-13 | Giữ ghế quá 10 phút và chưa checkout | Reservation hết hạn và ghế trở lại trạng thái đặt được, nếu không đang đối soát |
| AT-14 | Checkout bắt đầu khi Reservation còn hiệu lực | Được gia hạn một lần tối đa 5 phút |
| AT-15 | Capture thành công nhưng Reservation không còn sở hữu ghế | Order vào `COMPENSATING`, hoàn tiền, không phát vé |
| AT-16 | Mua 3 vé VIP khi `max_per_order` của VIP là 2 | Yêu cầu bị từ chối |
| AT-17 | Check-in trước giờ mở cửa 2 giờ hoặc sau giờ đóng 30 phút | Check-in bị từ chối |
| AT-18 | Thay thế Ticket `VOIDED` chưa từng `USED` | Ticket cũ giữ `VOIDED`, Ticket mới có QR mới, Show Seat chỉ còn một Ticket `ACTIVE` |
| AT-19 | Authorize thành công, Capture chưa xong | Ghế vẫn `HELD`, Reservation chưa `CONFIRMED` |
| AT-20 | Capture thất bại xác định nhưng VOID chưa xong | Ghế chưa được giải phóng |
| AT-21 | Hết hạn giữ ghế khi thanh toán đang `UNKNOWN` | Reservation và Order chuyển trạng thái đối soát, ghế vẫn `HELD` |
| AT-22 | Hủy khi Authorize hoặc Capture đang xử lý | Order `CANCEL_PENDING`, ghế chưa được giải phóng |
| AT-23 | Order nhận `payment.captured` nhưng chưa nhận `reservation.confirmed` | Order chưa `CONFIRMED`, chưa phát vé |
| AT-24 | Order gửi Capture rồi bị timeout REST | Order không kết luận Capture thất bại; không gửi Capture mới với idempotency key khác |
| AT-09 | Sự kiện `order.confirmed` được tiêu thụ nhiều lần | Không phát hành Ticket trùng |
| AT-10 | Cùng một vé được quét hai lần | Chỉ lần check-in hợp lệ đầu tiên thành công |
| AT-11 | Hai thiết bị quét cùng một vé đồng thời | Chỉ một lượt check-in thành công |
| AT-12 | Show đã công bố tham chiếu đến phiên bản sơ đồ cũ | Sơ đồ của Show không bị thay đổi |

---

## 9. Các giới hạn kỹ thuật của MVP

Các công nghệ dự kiến sử dụng:

- Java 21.
- Spring Boot.
- PostgreSQL.
- Kafka.
- Redis.
- React và TypeScript.
- Docker Compose.
- GitHub Actions.
- JUnit 5, Mockito, Testcontainers.
- Playwright và k6.
- OpenTelemetry, Prometheus, Grafana và Tempo.

Phiên bản Spring Boot và Spring Cloud cần được lựa chọn theo một cặp phiên bản tương thích trước khi bắt đầu triển khai.

---

## 10. Quyết định nghiệp vụ đã chốt

OD-01 đến OD-09 đã đóng. Nội dung chính thức nằm trong [`DECISION_LOG.md`](DECISION_LOG.md).

| Mã | Quyết định | Trạng thái |
|---|---|---|
| OD-01 | Tối đa 4 vé trên mỗi Order | CLOSED — DECIDED |
| OD-02 | `max_per_order` của Tier từ 1 đến 4; áp dụng giá trị nhỏ hơn giữa giới hạn Order và Tier | CLOSED — DECIDED |
| OD-03 | Event và Show có vòng đời riêng; publish Event không mở bán mọi Show | CLOSED — DECIDED |
| OD-04 | Sale-control projection có version tăng dần; giữ ghế gửi `control_version` | CLOSED — DECIDED |
| OD-05 | Check-in mở trước Show 2 giờ, đóng sau khi Show kết thúc 30 phút | CLOSED — DECIDED |
| OD-06 | Được thay thế Ticket `VOIDED` chưa từng `USED`, tối đa một lần | CLOSED — DECIDED |
| OD-07 | Chỉ VND, số tiền là số nguyên | CLOSED — DECIDED |
| OD-08 | Không tự động xóa dữ liệu giao dịch; log 30 ngày, metric 15 ngày, trace 7 ngày, audit 365 ngày | CLOSED — DECIDED |
| OD-09 | Giữ ghế 10 phút, gia hạn một lần 5 phút; `UNKNOWN` không tự giải phóng ghế | CLOSED — DECIDED |

---

## 11. Tiêu chí hoàn thành (Definition of Done)

Một chức năng chỉ được xem là hoàn thành khi đáp ứng các điều kiện:

1. Các yêu cầu nghiệp vụ liên quan đã được triển khai.
2. Những quy tắc nghiệp vụ quan trọng được bảo vệ bằng logic ứng dụng hoặc ràng buộc dữ liệu phù hợp.
3. Unit Test và Integration Test liên quan đã chạy thành công.
4. Đã xem xét các tình huống lỗi và cơ chế gửi lại yêu cầu.
5. API Contract và quyền sở hữu dữ liệu đã được tài liệu hóa.
6. Nhật ký và thông báo lỗi có thể hỗ trợ việc truy vết.
7. Chức năng có thể được trình diễn trong môi trường local.
8. Các tài liệu liên quan đã được cập nhật.

---

## 12. Quản lý và cập nhật tài liệu

Tài liệu này là cơ sở yêu cầu sản phẩm cho phiên bản MVP.

Mọi thay đổi về phạm vi dự án, quy tắc nghiệp vụ hoặc tiêu chí nghiệm thu cần được cập nhật trong phiên bản tài liệu mới.

Các chi tiết triển khai kỹ thuật cần được quản lý trong những tài liệu riêng, bao gồm:

- System Architecture.
- Database Design và ERD.
- API Specification.
- Event-Driven Architecture.
- Test Strategy.
- Deployment và DevOps Documentation.
