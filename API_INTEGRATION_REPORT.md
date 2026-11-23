# BÁO CÁO CHI TIẾT KIỂM TRA GẮN KẾT API BACKEND LÊN FRONTEND
**Dự án**: Budget & Buddy (Quản lý chi tiêu cá nhân tích hợp AI)  
**Thời gian kiểm tra**: 09/11/2026  
**Kiến trúc hệ thống**:
- **Backend (Spring Boot 3.3.5)**: Controller -> Service -> Repository -> Database (PostgreSQL / H2).
- **Frontend (Flutter)**: Presentation (Controller/UI) -> UseCases -> Repository Interfaces -> Repository Implementations (API / Mock) -> ApiClient (HTTP).

---

## 1. TỔNG QUAN TÌNH TRẠNG KẾT NỐI API & TÀI NGUYÊN (RESOURCES)

Hệ thống frontend hiện tại có **6 Domain Repositories** và **1 AI Parser Service**. Việc gắn kết thực tế vào dependency injection tại `frontend/lib/app.dart` như sau:

| STT | Tài nguyên (Resource / Feature) | Frontend Interface | Đã gắn API Implementation? | Backend Controller / Service tương ứng | Trạng thái kết nối |
|:---:|:---|:---|:---:|:---|:---:|
| 1 | **Xác thực người dùng (Auth)** | `AuthRepo` | `ApiAuthRepo` | `AuthController` -> `AuthService` -> `UserRepository` | Hoạt động (Có điểm cần lưu ý) |
| 2 | **Giao dịch chi tiêu (Transactions)** | `TransactionRepo` | `ApiTransactionRepo` | `TransactionController` -> `TransactionService` -> `TransactionRepository` | Hoạt động hoàn toàn |
| 3 | **Hạn mức ngân sách (Budgets)** | `BudgetRepo` | `ApiBudgetRepo` | `BudgetController` -> `BudgetService` -> `BudgetRepository` | Hoạt động hoàn toàn |
| 4 | **Trích xuất chi tiêu NLP (AI Parser)** | `AiParserService` | `ApiAiParserService` | `ExpenseParserController` -> `ExpenseParserService` | Hoạt động hoàn toàn |
| 5 | **Chuyến đi & Chia tiền (Trips)** | `TripRepo` | **Chưa có API** (`MockTripRepo`) | **Backend chưa có Controller/Service/Repo/Entity** | Dùng Mock dữ liệu |
| 6 | **Thông báo (Notifications)** | `NotificationRepo` | **Chưa có API** (`MockNotificationRepo`) | **Backend chưa có Controller/Service/Repo/Entity** | Dùng Mock dữ liệu |
| 7 | **Mẫu chi tiêu (Templates)** | `TemplateRepo` | **Chưa có API** (`MockTemplateRepo`) | **Backend chưa có Controller/Service/Repo/Entity** | Dùng Mock dữ liệu |

---

## 2. BÁO CÁO CÁC TÀI NGUYÊN CHƯA CÓ API TƯƠNG ỨNG Ở BACKEND

Theo nguyên tắc **không tự ý tạo thêm API endpoint mới khi chưa được yêu cầu**, dưới đây là danh sách chi tiết các tính năng mà frontend đang dùng dữ liệu mock do backend chưa hỗ trợ:

### 2.1. Quản lý Chuyến đi (Trips & Split Bill)
- **Frontend Interface**: `TripRepo` (`frontend/lib/domain/repos/trip_repo.dart`)
- **Các phương thức frontend đang gọi**:
  - `getTrips(String userId)`: Lấy danh sách chuyến đi của người dùng.
  - `getTripById(String id)`: Xem chi tiết chuyến đi, phân chia chi phí.
  - `addTrip(Trip trip)`: Tạo chuyến đi mới.
  - `updateTrip(Trip trip)`: Cập nhật thông tin chuyến đi.
  - `deleteTrip(String id)`: Xóa chuyến đi.
  - `addMember(String tripId, TripMember member)`: Thêm thành viên vào chuyến đi.
  - `removeMember(String tripId, String userId)`: Xóa thành viên khỏi chuyến đi.
- **Tình trạng Backend**: Backend hoàn toàn chưa có Entity, Repository, Service và Controller cho bảng `trips` và `trip_members`.

### 2.2. Hệ thống Thông báo (Notifications)
- **Frontend Interface**: `NotificationRepo` (`frontend/lib/domain/repos/notification_repo.dart`)
- **Các phương thức frontend đang gọi**:
  - `getNotifications(String userId)`: Lấy danh sách thông báo.
  - `getUnreadCount(String userId)`: Đếm số lượng thông báo chưa đọc.
  - `markAsRead(String notificationId)`: Đánh dấu đã đọc 1 thông báo.
  - `markAllAsRead(String userId)`: Đánh dấu đã đọc tất cả.
  - `addNotification(NotificationItem notification)`: Thêm thông báo mới.
- **Tình trạng Backend**: Backend chưa có Entity, Repository, Service và Controller cho `notifications`.

### 2.3. Mẫu hoạt động chi tiêu (Activity Templates)
- **Frontend Interface**: `TemplateRepo` (`frontend/lib/domain/repos/template_repo.dart`)
- **Các phương thức frontend đang gọi**:
  - `getTemplates()`: Lấy danh sách mẫu hoạt động chi tiêu nhanh.
  - `addTemplate(ActivityTemplate template)`: Lưu mẫu chi tiêu tùy chỉnh.
  - `updateTemplate(ActivityTemplate template)`: Sửa mẫu chi tiêu.
  - `deleteTemplate(String id)`: Xóa mẫu chi tiêu.
- **Tình trạng Backend**: Backend chưa có Controller/Service/Entity để lưu trữ template vào Database (hiện tại tính năng này đang chạy hoàn toàn local trên client).

---

## 3. BÁO CÁO CÁC ĐIỂM KHÔNG TƯƠNG THÍCH VỀ MODEL / ENTITY GIỮA FRONTEND VÀ BACKEND

Theo quy định **không tự ý sửa model/entity**, dưới đây là các sự không tương thích và độ lệch cấu trúc (data format / schema mismatch) được phát hiện:

### 3.1. Đối với User & Auth (`UserEntity` vs `User` domain model)
1. **Thiếu trường `avatarUrl`**:
   - Frontend entity `User` có trường `avatarUrl` (chuỗi URL ảnh đại diện).
   - Backend `UserEntity` và `AuthResponse.UserDto` hiện tại **không có** trường `avatarUrl`.
   - *Hệ quả*: Khi đăng nhập/lấy user từ API, `avatarUrl` luôn nhận giá trị `null`, frontend phải fallback về avatar mặc định.
2. **Cập nhật thông tin cá nhân (`updateProfile`)**:
   - Frontend `AuthRepo` định nghĩa phương thức `Future<User> updateProfile(User user)`.
   - Tuy nhiên, trong `ApiAuthRepo.dart` (dòng 88-91), phương thức này chưa gọi API mà chỉ chuyển tiếp qua `_fallbackRepo.updateProfile(user)`.
   - Backend `AuthController` hiện chỉ có:
     - `POST /api/auth/login`
     - `POST /api/auth/register`
     - `GET /api/auth/users/{id}`
     - **Chưa có** `PUT /api/auth/users/{id}` hoặc `PUT /api/auth/profile` để cập nhật thông tin user (`name`, `currency`, cài đặt thông báo).
3. **Cơ chế Token xác thực**:
   - Backend trả về `AuthResponse` chứa `{ "token": "jwt_...", "user": {...} }`.
   - `ApiClient` trên Flutter hiện chưa lưu giữ header `Authorization: Bearer <token>` vào các request tiếp theo (hiện backend chưa bật filter kiểm tra token).

---

### 3.2. Đối với Ngân sách (`BudgetEntity` / `CategoryLimitEntity` vs `Budget` / `CategoryBudgetLimit`)
1. **Lệch tên trường hạn mức danh mục (`limitAmount` vs `limit`)**:
   - Backend entity `CategoryLimitEntity` dùng tên thuộc tính: `limitAmount` (kiểu `long`).
   - Frontend domain `CategoryBudgetLimit` dùng tên thuộc tính: `limit` (kiểu `int`).
   - *Đánh giá*: Trong `ApiBudgetRepo.dart` đã có mapper xử lý trung gian:
     ```dart
     limit: (m['limitAmount'] as num?)?.toInt() ?? (m['limit'] as num?)?.toInt() ?? 0
     ```
     và khi đẩy lên backend (`_toJson`):
     ```dart
     'categoryLimits': b.categoryLimits.map((lim) => {
       'categoryId': lim.categoryId,
       'limitAmount': lim.limit,
     }).toList()
     ```
     Do đó API vẫn parse được nhưng đây là điểm không nhất quán về tên trường giữa 2 bên.
2. **Khóa chính ID của `CategoryLimitEntity`**:
   - Backend: `CategoryLimitEntity.id` là kiểu `Long` auto-increment (`@GeneratedValue(strategy = GenerationType.IDENTITY)`).
   - Frontend: `CategoryBudgetLimit` không lưu `id` của bản ghi con mà chỉ có `budgetId`, `categoryId`, `limit`. Khi update danh sách category limits, backend dùng `clear()` và `addAll()` nên cơ chế đồng bộ hiện tại vẫn hoạt động ổn định.

---

### 3.3. Đối với Giao dịch (`TransactionEntity` vs `Transaction`)
1. **Định dạng thời gian (`date`)**:
   - Backend dùng `java.time.LocalDateTime` (định dạng ISO-8601 không kèm timezone, ví dụ `2026-11-09T14:30:00`).
   - Frontend gửi chuỗi `tx.date.toIso8601String()`.
   - Cả 2 bên đều tương thích qua ISO-8601 string.
2. **Lọc khoảng thời gian tùy ý (`getTransactionsByDateRange`)**:
   - Frontend `TransactionRepo` có phương thức:
     ```dart
     Future<List<Transaction>> getTransactionsByDateRange(String userId, DateTime start, DateTime end);
     ```
   - Trong `ApiTransactionRepo.dart`, phương thức này đang thực hiện bằng cách gọi `getTransactions(userId)` để tải toàn bộ giao dịch về rồi dùng lệnh `.where(...)` của Dart để lọc trên RAM, thay vì gọi API endpoint nhận query params `start` và `end`.

---

### 3.4. Đối với Bóc tách chi tiêu AI (`ParsedExpenseDto` vs `ParsedExpenseCandidate`)
1. **Lệch tên trường ghi chú bóc tách (`rawSnippet` vs `note`)**:
   - Backend `ParsedExpenseDto` trả về: `title`, `amount`, `categoryId`, `date`, `rawSnippet`.
   - Frontend entity `ParsedExpenseCandidate` có các trường: `title`, `categoryId`, `amount`, `date`, `note`, `isUncertain`, `uncertaintyReason`.
   - `ApiAiParserService.dart` đã ánh xạ `m['rawSnippet']` vào thuộc tính `note`. Dữ liệu trao đổi thông suốt.

---

## 4. KẾT QUẢ KIỂM TRA ĐỒNG BỘ KIẾN TRÚC TẦNG TẠI BACKEND

Đã kiểm tra cấu trúc mã nguồn backend tuân thủ nghiêm ngặt mô hình 4 tầng:
```
Controller (REST API) -> Service (Business Logic) -> Repository (Spring Data JPA) -> Database (PostgreSQL)
```
- **Controller**:
  - `AuthController`: Tiếp nhận request DTO có `@Valid`, gọi `AuthService`.
  - `TransactionController`: Tiếp nhận CRUD giao dịch, gọi `TransactionService`.
  - `BudgetController`: Tiếp nhận CRUD ngân sách tháng, gọi `BudgetService`.
  - `ExpenseParserController`: Tiếp nhận text, gọi `ExpenseParserService`.
  - `HealthController`: Kiểm tra trạng thái hệ sinh thái.
- **Service**:
  - `AuthService`: Xử lý BCrypt mã hóa mật khẩu, kiểm tra tài khoản qua `UserRepository`.
  - `TransactionService`: Thực hiện tính toán khoảng ngày `YearMonth`, truy vấn date range và tính tổng chi tiêu qua `TransactionRepository`.
  - `BudgetService`: Xử lý lưu, cập nhật và đồng bộ `CategoryLimit` qua `BudgetRepository`.
  - `ExpenseParserService`: Phân tích quy tắc ngôn ngữ tiếng Việt (Grab, cafe, siêu thị,...).
- **Repository**:
  - Kế thừa `JpaRepository`, các câu query JPQL đã được chuẩn hóa `date >= :startDate AND date < :endDate`, tương thích chuẩn PostgreSQL.

---

## 5. ĐỀ XUẤT CHO BƯỚC TIẾP THEO

1. **Về các tài nguyên chưa có API**: Khi người dùng quyết định mở rộng backend, có thể thiết kế thêm các Controller/Service/Entity tương ứng cho:
   - Resource `trips` (`TripController`, `TripService`, `TripRepository`).
   - Resource `notifications` (`NotificationController`, `NotificationService`, `NotificationRepository`).
   - Resource `templates` (`TemplateController`, `TemplateService`, `TemplateRepository`).
2. **Về User Profile**: Xem xét cho phép bổ sung API `PUT /api/auth/users/{id}` để cập nhật thông tin cá nhân và trường `avatarUrl` vào `UserEntity`.

