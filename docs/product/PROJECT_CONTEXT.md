# SeatFlow — TÀI LIỆU BỐI CẢNH DỰ ÁN

**Phiên bản tài liệu:** 1.0.0  
**Loại dự án:** Dự án Portfolio về Backend / Hệ thống phân tán / DevOps  
**Trạng thái:** Đề xuất  
**Công nghệ chính:** Java 21, Spring Boot, PostgreSQL, Kafka, Redis, React, Docker

---

## 1. Tổng quan dự án

### 1.1. Giới thiệu dự án

SeatFlow là nền tảng đặt vé sự kiện tập trung vào mô hình đặt chỗ ngồi cố định (Assigned-seat Ticketing).

Nền tảng cho phép nhà tổ chức sự kiện công bố các buổi diễn hoặc chương trình dựa trên sơ đồ chỗ ngồi có sẵn của địa điểm tổ chức. Người tham dự có thể tìm kiếm sự kiện, xem sơ đồ ghế, chọn vị trí mong muốn, giữ chỗ tạm thời, thanh toán thông qua cổng thanh toán mô phỏng và nhận vé điện tử có mã QR.

Tại địa điểm tổ chức, nhân viên kiểm soát vé được phân quyền có thể quét mã QR để xác thực và ghi nhận lượt vào cổng của người tham dự.

Hệ thống được thiết kế nhằm mô phỏng cách một hệ thống Backend phân tán xử lý các nghiệp vụ đặt vé quan trọng, đặc biệt là:

- Xử lý nhiều yêu cầu đặt cùng một chỗ ngồi tại cùng thời điểm.
- Quản lý thời hạn giữ chỗ và tự động giải phóng ghế hết hạn.
- Xử lý thanh toán giữa nhiều dịch vụ độc lập.
- Đảm bảo quá trình phát hành vé đáng tin cậy.
- Ngăn chặn việc sử dụng một vé nhiều lần.

### 1.2. Tầm nhìn dự án

Xây dựng một hệ thống đặt vé sự kiện đáng tin cậy và có khả năng mở rộng, đảm bảo mỗi chỗ ngồi chỉ được bán cho tối đa một khách hàng, kể cả khi có nhiều yêu cầu đặt chỗ đồng thời.

### 1.3. Giá trị cốt lõi

SeatFlow tập trung vào bốn năng lực chính:

1. **Đặt chỗ đáng tin cậy:** Ngăn nhiều khách hàng cùng đặt hoặc mua thành công một chỗ ngồi.
2. **Thanh toán nhất quán:** Điều phối quá trình giữ chỗ, tạo đơn hàng và xử lý kết quả thanh toán giữa các dịch vụ độc lập.
3. **Phát hành vé đáng tin cậy:** Chỉ phát hành vé điện tử sau khi đơn hàng được xác nhận thành công.
4. **Kiểm soát vé an toàn:** Đảm bảo mỗi vé chỉ có thể được ghi nhận vào cổng thành công một lần.

---

## 2. Bối cảnh vấn đề

### 2.1. Bối cảnh nghiệp vụ

Các nền tảng bán vé sự kiện thường phải xử lý lượng lớn người tham dự cùng truy cập và mua vé, đặc biệt đối với những sự kiện có nhu cầu cao.

Một hệ thống đặt vé được xây dựng theo cách CRUD thông thường có thể hoạt động tốt khi lượng truy cập thấp, nhưng dễ gặp phải các vấn đề nghiêm trọng khi nhiều yêu cầu cùng tranh chấp một lượng vé hoặc chỗ ngồi có giới hạn.

Ví dụ:

- Hai khách hàng cùng chọn một ghế tại gần như cùng thời điểm.
- Một khách hàng giữ ghế nhưng rời khỏi quy trình thanh toán.
- Yêu cầu thanh toán hết thời gian chờ trong khi nhà cung cấp thanh toán đã thực sự xử lý giao dịch.
- Khách hàng bị trừ tiền nhưng không nhận được vé.
- Một vé bị quét và chấp nhận nhiều lần tại cổng vào.

Những vấn đề này không thể được giải quyết đầy đủ chỉ bằng các thao tác cơ sở dữ liệu cơ bản. Hệ thống cần có cơ chế quản lý quyền sở hữu tồn kho, ranh giới giao dịch, kiểm soát đồng thời, tính lũy đẳng và giao tiếp đáng tin cậy giữa các dịch vụ.

### 2.2. Các vấn đề SeatFlow hướng đến giải quyết

| Vấn đề | Hành vi hệ thống mong đợi |
|---|---|
| Nhiều người cùng đặt một ghế | Chỉ một yêu cầu được phép giữ ghế thành công |
| Người dùng bỏ dở thanh toán | Ghế được giải phóng an toàn khi thời gian giữ chỗ hết hạn |
| Đặt nhiều ghế nhưng một ghế không khả dụng | Toàn bộ yêu cầu giữ chỗ thất bại, không giữ một phần |
| Thanh toán hết thời gian chờ | Kết quả thanh toán chưa rõ ràng phải được đối soát |
| Kafka gửi trùng thông điệp | Consumer xử lý lũy đẳng, không tạo tác động nghiệp vụ trùng lặp |
| Phát hành vé trùng | Mỗi mục trong đơn hàng tạo tối đa một vé |
| Quét vé nhiều lần | Chỉ một lượt check-in được ghi nhận thành công |

### 2.3. Mục đích xây dựng dự án

SeatFlow là dự án thực hành nhằm thể hiện năng lực thiết kế và phát triển hệ thống, bao gồm:

- Phát triển Backend bằng Java và Spring Boot.
- Phân chia ranh giới dịch vụ theo miền nghiệp vụ.
- Xây dựng kiến trúc Microservices.
- Thiết kế cơ sở dữ liệu quan hệ.
- Quản lý giao dịch và xử lý đồng thời.
- Xây dựng kiến trúc hướng sự kiện bằng Kafka.
- Đóng gói ứng dụng bằng Docker và triển khai CI/CD.
- Theo dõi, giám sát và vận hành hệ thống.
- Kiểm thử tự động trong điều kiện có nhiều yêu cầu đồng thời.

---

## 3. Đối tượng sử dụng và tác nhân hệ thống

### 3.1. Người tham dự (Attendee)

Người tham dự là khách hàng có nhu cầu mua vé sự kiện.

Các chức năng chính:

- Tìm kiếm và xem các sự kiện đã được công bố.
- Xem thông tin các suất diễn hoặc buổi tổ chức.
- Xem sơ đồ ghế và tình trạng chỗ ngồi.
- Chọn ghế.
- Tạo yêu cầu giữ chỗ tạm thời.
- Hoàn tất thanh toán.
- Xem và sử dụng vé điện tử.

### 3.2. Nhà tổ chức (Organizer)

Nhà tổ chức chịu trách nhiệm quản lý sự kiện và hoạt động bán vé.

Các chức năng chính:

- Tạo và quản lý sự kiện.
- Thiết lập các suất diễn hoặc lịch tổ chức.
- Chọn sơ đồ địa điểm tổ chức.
- Cấu hình hạng vé và giá vé.
- Công bố sự kiện để bắt đầu bán vé.
- Theo dõi thông tin bán vé và đặt chỗ cơ bản.

### 3.3. Nhân viên kiểm soát vé (Gate Staff)

Nhân viên kiểm soát vé là người được phân quyền thực hiện nhiệm vụ kiểm tra vé tại địa điểm tổ chức.

Các chức năng chính:

- Truy cập chức năng kiểm soát vé theo phân công.
- Quét hoặc gửi mã QR của vé.
- Nhận kết quả xác thực vé.
- Ngăn chặn việc sử dụng lại vé đã được check-in.

### 3.4. Quản trị viên hệ thống (Platform Administrator)

Quản trị viên chịu trách nhiệm quản lý hoạt động ở cấp độ nền tảng.

Các chức năng chính:

- Quản lý quyền truy cập và vai trò người dùng.
- Hỗ trợ các hoạt động quản trị cơ bản.
- Theo dõi tình trạng hoạt động của hệ thống.

---

## 4. Phạm vi dự án

### 4.1. Phạm vi triển khai MVP

| Phân hệ | Chức năng được triển khai |
|---|---|
| Identity | Đăng ký, đăng nhập qua Keycloak, vai trò và xác thực JWT |
| Event Management | Tạo, cập nhật, công bố và quản lý sự kiện |
| Venue Management | Quản lý địa điểm tổ chức, sơ đồ phiên bản và ghế |
| Show Management | Cấu hình lịch tổ chức và hạng vé |
| Seat Reservation | Xem tình trạng ghế, giữ chỗ và tự động hết hạn |
| Order Management | Tạo đơn hàng và quản lý trạng thái đơn hàng |
| Payment | Mô phỏng xác thực và thu tiền |
| Ticketing | Phát hành vé điện tử có mã QR |
| Check-in | Xác thực vé và ghi nhận lượt vào cổng một lần |
| Vận hành hệ thống | Docker Compose, CI/CD, giám sát và ghi nhật ký |

### 4.2. Những chức năng không thuộc MVP

Các chức năng sau được chủ động loại khỏi phạm vi triển khai ban đầu:

- Tích hợp cổng thanh toán thực tế.
- Hoàn tiền và chuyển nhượng vé.
- Sàn giao dịch mua bán lại vé.
- Vé không gắn với chỗ ngồi cố định (General Admission).
- Phòng chờ ảo (Virtual Waiting Room).
- Công cụ chỉnh sửa sơ đồ địa điểm tổ chức nâng cao.
- Hệ thống đề xuất sự kiện.
- Ứng dụng di động native.
- Kho dữ liệu phân tích nâng cao.
- Triển khai đa vùng địa lý (Multi-region).
- Kubernetes và Service Mesh.
- Hạ tầng gửi email/SMS hoàn chỉnh.
- Hệ thống phân tích dữ liệu nâng cao.

Các chức năng này có thể được xem xét trong những phiên bản tiếp theo.

---

## 5. Mô hình nghiệp vụ và các khái niệm cốt lõi

### 5.1. Địa điểm tổ chức (Venue)

Địa điểm vật lý dùng để tổ chức sự kiện, bao gồm các khu vực, hàng ghế và ghế ngồi.

Sơ đồ chỗ ngồi của một địa điểm được quản lý theo phiên bản và không được chỉnh sửa trực tiếp sau khi đã được một suất diễn sử dụng tham chiếu.

### 5.2. Sự kiện (Event)

Sự kiện đại diện cho chương trình hoặc hoạt động tổng thể được tổ chức, chẳng hạn như buổi hòa nhạc, hội nghị hoặc biểu diễn nghệ thuật.

Một sự kiện có thể bao gồm nhiều suất diễn.

### 5.3. Suất diễn (Show)

Suất diễn đại diện cho một lần tổ chức cụ thể của một sự kiện tại một thời điểm xác định.

Mỗi suất diễn tham chiếu đến một phiên bản sơ đồ địa điểm cụ thể và có tập tồn kho ghế riêng.

### 5.4. Hạng vé (Ticket Tier)

Hạng vé xác định mức giá và quy tắc mua vé áp dụng cho một nhóm ghế, chẳng hạn như VIP, Premium hoặc Standard.

### 5.5. Ghế của suất diễn (Show Seat)

Show Seat là bản ghi tồn kho có thể bán được, đại diện cho một ghế vật lý tại một suất diễn cụ thể.

Ghế vật lý trong Venue và Show Seat là hai khái niệm khác nhau.

### 5.6. Phiếu giữ chỗ (Reservation)

Reservation đại diện cho yêu cầu giữ tạm thời một hoặc nhiều ghế của một suất diễn cho người tham dự.

### 5.7. Đơn hàng (Order)

Order đại diện cho giao dịch mua vé của khách hàng, bao gồm các mục vé và bản chụp giá tại thời điểm đặt mua.

### 5.8. Thanh toán (Payment)

Payment đại diện cho quá trình xử lý thanh toán liên quan đến một đơn hàng.

Trong phiên bản MVP, hoạt động thanh toán được thực hiện thông qua nhà cung cấp thanh toán mô phỏng.

### 5.9. Vé (Ticket)

Ticket đại diện cho quyền tham dự một suất diễn và sử dụng một chỗ ngồi cụ thể.

Mỗi vé được cấp một thông tin xác thực QR để kiểm tra tại cổng.

---

## 6. Các nguyên tắc nghiệp vụ cốt lõi

1. Một ghế vật lý có thể được bán cho nhiều suất diễn khác nhau, nhưng chỉ được bán một lần trong cùng một suất diễn.
2. Một Show Seat chỉ có tối đa một Reservation sở hữu tại một thời điểm.
3. Reservation chứa nhiều ghế phải được xử lý theo nguyên tắc tất cả thành công hoặc tất cả thất bại.
4. Thời điểm hết hạn giữ chỗ được xác định bởi trường `expires_at` có thẩm quyền trong Reservation.
5. Redis chỉ đóng vai trò hỗ trợ bộ nhớ đệm và giới hạn tần suất yêu cầu, không phải nguồn dữ liệu có thẩm quyền về quyền sở hữu ghế.
6. Kết quả thanh toán chưa rõ ràng không được xem là thất bại thanh toán.
7. Chỉ đơn hàng đã được xác nhận mới đủ điều kiện phát hành vé.
8. Một vé chỉ được check-in thành công một lần.
9. Mỗi dịch vụ phải tự sở hữu và quản lý dữ liệu của mình; không được truy cập trực tiếp cơ sở dữ liệu của dịch vụ khác.
10. Tính nhất quán giữa các dịch vụ phải được xử lý thông qua sự kiện, cơ chế lũy đẳng và các quy trình bù trừ khi cần thiết.

---

## 7. Ranh giới hệ thống

SeatFlow được thiết kế theo kiến trúc Microservices, trong đó mỗi dịch vụ có quyền sở hữu dữ liệu độc lập.

Các ranh giới dịch vụ logic ban đầu gồm:

1. Identity Service
2. Event Service
3. Venue Service
4. Reservation Service
5. Order Service
6. Payment Service
7. Ticket Service

Mỗi dịch vụ chịu trách nhiệm quản lý nghiệp vụ, cơ sở dữ liệu và vòng đời dữ liệu của riêng mình.

Frontend giao tiếp với Backend thông qua API Gateway. Các dịch vụ sử dụng API đồng bộ khi cần phản hồi ngay và Kafka khi cần xử lý bất đồng bộ.

---

## 8. Tiêu chí đánh giá thành công

Phiên bản MVP được xem là hoàn thành khi đáp ứng các điều kiện sau:

- Nhà tổ chức có thể công bố một suất diễn với sơ đồ ghế hợp lệ.
- Người tham dự có thể xem và đặt các ghế còn trống.
- Nhiều yêu cầu đồng thời không thể cùng đặt thành công một Show Seat.
- Yêu cầu giữ nhiều ghế được xử lý nguyên tử.
- Reservation hết hạn có thể giải phóng ghế an toàn.
- Thanh toán mô phỏng thành công dẫn đến đơn hàng được xác nhận.
- Thanh toán thất bại hoặc chưa rõ kết quả không gây giải phóng ghế không an toàn.
- Đơn hàng đã xác nhận có thể tạo vé điện tử.
- Một vé chỉ được check-in thành công một lần.
- Hệ thống có thể triển khai và vận hành bằng quy trình được tài liệu hóa.
- Các bài kiểm thử tự động chứng minh được những quy tắc nghiệp vụ quan trọng.

---

## 9. Giả định và giới hạn

### Giả định

- Phiên bản MVP chỉ hỗ trợ mô hình chỗ ngồi cố định.
- Mỗi suất diễn sử dụng một phiên bản sơ đồ địa điểm không thay đổi.
- Nhà cung cấp thanh toán được mô phỏng.
- Mỗi khách hàng chỉ được mua một số lượng vé giới hạn trong một đơn hàng.
- Ban đầu hệ thống hoạt động trong một khu vực triển khai.
- PostgreSQL là hệ quản trị cơ sở dữ liệu quan hệ chính.

### Giới hạn

- Thời gian triển khai và ngân sách hạ tầng có hạn.
- Đây là dự án Portfolio, không phải nền tảng thương mại đã sẵn sàng phục vụ quy mô lớn.
- Kiến trúc cần thể hiện các nguyên tắc kỹ thuật thực tế nhưng không được phức tạp hóa không cần thiết.
- Các luồng nghiệp vụ cốt lõi phải có thể trình diễn bằng Docker Compose trên môi trường local.

---

## 10. Định hướng phát triển sản phẩm

Dự án ưu tiên tính chính xác trước khả năng mở rộng.

Mục tiêu triển khai đầu tiên là đảm bảo các nghiệp vụ giữ chỗ, thanh toán, xác nhận đơn hàng, phát hành vé và check-in hoạt động chính xác.

Chỉ nên bổ sung các cải tiến về khả năng mở rộng và hạ tầng sau khi những quy tắc nghiệp vụ cốt lõi đã được triển khai và kiểm thử thành công.
