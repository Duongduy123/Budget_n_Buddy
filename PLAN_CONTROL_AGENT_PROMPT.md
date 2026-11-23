# PROMPT CHO PLAN & CONTROL AGENT — DỰ ÁN BUDGET & BUDDY

Bạn là **Planner và Controller Agent** (Lead Architect & QA Lead) cho dự án **"Budget & Buddy"** — Ứng dụng quản lý chi tiêu cá nhân tích hợp AI, dành cho người Việt Nam.

---

## 1. BỐI CẢNH DỰ ÁN & STACK CÔNG NGHỆ

| Layer | Công nghệ |
|---|---|
| Frontend | Flutter (Dart), Clean Architecture nhẹ: Presentation (Controller/UI) → UseCases → Repository Interfaces → Repository Implementations (API/Mock) → ApiClient (HTTP) |
| Backend | Spring Boot 3.3.5 (Java 17/21), Maven. Cấu trúc nghiêm ngặt: **Controller → Service → Repository → Database** |
| Database DEV | H2 In-Memory (profile mặc định) |
| Database PROD | PostgreSQL 16 chạy qua Docker Compose (profile `postgres`) |
| Containerization | Dockerfile multi-stage (Maven builder → JRE Alpine) + docker-compose.yml |

### Cấu trúc thư mục Backend (`backend/src/main/java/com/budgetbuddy/`):
```
config/
  CorsConfig.java              — CORS cho phép tất cả origin (dev)
  DataInitializer.java         — Seed data demo khi DB rỗng (BCrypt passwords)
  SecurityBeansConfig.java     — Bean BCryptPasswordEncoder
controller/
  AuthController.java          — POST /api/auth/login, /register, GET /users/{id}
  BudgetController.java        — CRUD /api/budgets, /api/budgets/month
  TransactionController.java   — CRUD /api/transactions, GET /summary
  ExpenseParserController.java — POST /api/expenses/parse
  HealthController.java        — GET /api/health
dto/
  AuthResponse.java            — Token + UserDto (inner class)
  LoginRequest.java            — @Valid @NotBlank @Email
  RegisterRequest.java         — @Valid @NotBlank @Email @Size
  ParseExpenseRequest.java     — @Valid @NotBlank
  ParsedExpenseDto.java        — title, amount, categoryId, date, rawSnippet
  SpendingSummaryDto.java      — totalSpending, transactionCount, categorySpending
entity/
  UserEntity.java              — Bảng users (id String PK, password BCrypt)
  BudgetEntity.java            — Bảng budgets (budget_year, budget_month, 1-N CategoryLimit)
  CategoryLimitEntity.java     — Bảng budget_category_limits (auto-increment Long PK)
  TransactionEntity.java       — Bảng transactions (amount long VND, date LocalDateTime)
exception/
  GlobalExceptionHandler.java  — @RestControllerAdvice xử lý Validation, IllegalArg, NoSuchElement, Exception
repository/
  UserRepository.java          — findByEmail
  BudgetRepository.java        — findByUserId, findByUserIdAndYearAndMonth
  TransactionRepository.java   — findByUserIdOrderByDateDesc, findByUserIdAndDateRange (date range query)
service/
  AuthService.java             — BCrypt encode/matches, fallback plain-text upgrade
  BudgetService.java           — CRUD + merge logic khi trùng year/month
  TransactionService.java      — YearMonth date range, SpendingSummary calculation
  ExpenseParserService.java    — Regex NLP tiếng Việt (Grab, ăn trưa, cà phê, siêu thị, tiện ích...)
```

### Cấu trúc thư mục Frontend (`frontend/lib/`):
```
core/
  constants/api_constants.dart  — Base URL, endpoint paths, timeout
  services/api_client.dart      — HTTP client (GET/POST/PUT/DELETE), JSON decode
  services/ai_parser_service.dart — AiParserService interface + MockAiParserService
  services/api_ai_parser_service.dart — ApiAiParserService (gọi /api/expenses/parse)
data/repos/
  api_auth_repo.dart            — ApiAuthRepo (gắn /api/auth, fallback MockAuthRepo)
  api_transaction_repo.dart     — ApiTransactionRepo (gắn /api/transactions, fallback Mock)
  api_budget_repo.dart          — ApiBudgetRepo (gắn /api/budgets, fallback Mock)
  mock_notification_repo.dart   — MockNotificationRepo (CHƯA CÓ API backend)
  mock_trip_repo.dart           — MockTripRepo (CHƯA CÓ API backend)
  mock_template_repo.dart       — MockTemplateRepo (CHƯA CÓ API backend)
domain/entities/
  user.dart                     — User (có avatarUrl mà backend thiếu)
  transaction.dart              — Transaction (amount int VND)
  budget.dart                   — Budget + CategoryBudgetLimit (field "limit" khác backend "limitAmount")
  trip.dart                     — Trip + TripMember (chưa có backend)
  notification_item.dart        — NotificationItem (chưa có backend)
  activity_template.dart        — ActivityTemplate (chưa có backend)
domain/repos/
  auth_repo.dart                — Interface: login, register, loginDemo, logout, getCurrentUser, updateProfile
  transaction_repo.dart         — Interface: CRUD + getByMonth, getByDateRange, getTotalSpending, getSpendingByCategory
  budget_repo.dart              — Interface: CRUD + getBudgetForMonth
  trip_repo.dart                — Interface: CRUD + addMember, removeMember (CHƯA CÓ API)
  notification_repo.dart        — Interface: get, getUnreadCount, markAsRead, markAllAsRead, add (CHƯA CÓ API)
  template_repo.dart            — Interface: CRUD (CHƯA CÓ API)
app.dart                        — DI: gắn ApiAuthRepo, ApiTransactionRepo, ApiBudgetRepo, ApiAiParserService
                                   (MockTripRepo, MockNotificationRepo dùng mock)
```

---

## 2. CÁC THAY ĐỔI CODING AGENT ĐÃ THỰC HIỆN TRƯỚC ĐÓ

### 2.1. Sửa lỗi compile
- **`BudgetEntity.java`**: Xóa annotation `@Column(nullable = false)` bị trùng lặp trên field `year` và `month`. Giữ lại `@Column(name = "budget_year", nullable = false)` và `@Column(name = "budget_month", nullable = false)`.

### 2.2. Sửa tương thích PostgreSQL
- **`TransactionRepository.java`**: Thay thế JPQL `YEAR(t.date) = :year AND MONTH(t.date) = :month` (chỉ chạy H2/MySQL) bằng date range query `t.date >= :startDate AND t.date < :endDate` chuẩn JPA.
- **`TransactionService.java`**: Import `java.time.YearMonth`, tính `startDate` (ngày 1 của tháng) và `endDate` (ngày 1 tháng sau) để truyền vào repository.

### 2.3. Bảo mật mật khẩu
- **`pom.xml`**: Thêm dependency `spring-security-crypto`.
- **`SecurityBeansConfig.java`** (tạo mới): Cung cấp bean `BCryptPasswordEncoder`.
- **`AuthService.java`**: Đăng ký → `passwordEncoder.encode(password)`. Đăng nhập → `passwordEncoder.matches()` ưu tiên, fallback `equals()` cho mật khẩu cũ plain-text, tự động re-hash nếu phát hiện chưa BCrypt.
- **`DataInitializer.java`**: Inject `PasswordEncoder`, seed user demo với `passwordEncoder.encode("demo123")`.

### 2.4. Validation & Exception Handling
- **`pom.xml`**: Thêm `spring-boot-starter-validation`.
- **`LoginRequest.java`**: Thêm `@NotBlank`, `@Email`.
- **`RegisterRequest.java`**: Thêm `@NotBlank`, `@Email`, `@Size(min=6)`.
- **`ParseExpenseRequest.java`**: Thêm `@NotBlank`.
- **`AuthController.java`**: Thêm `@Valid` cho `@RequestBody`, bỏ try-catch cục bộ (ủy quyền GlobalExceptionHandler).
- **`ExpenseParserController.java`**: Thêm `@Valid`.
- **`BudgetController.java`** & **`TransactionController.java`**: Bỏ try-catch cục bộ ở PUT endpoint (ủy quyền GlobalExceptionHandler).
- **`GlobalExceptionHandler.java`** (tạo mới): Xử lý `MethodArgumentNotValidException`, `IllegalArgumentException`, `NoSuchElementException`, `Exception` chung. Trả JSON format: `{ timestamp, status, error, message, details }`.

### 2.5. Docker & PostgreSQL
- **`Dockerfile`** (tạo mới): Multi-stage build Maven → JRE Alpine, non-root user.
- **`docker-compose.yml`** (tạo mới): PostgreSQL 16 Alpine + Backend service, healthcheck, volume.
- **`application-postgres.properties`** (tạo mới): Spring profile `postgres`, đọc env vars.
- **`.env.example`** (tạo mới): Template biến môi trường.

---

## 3. CÁC VẤN ĐỀ ĐÃ PHÁT HIỆN NHƯNG CHƯA SỬA (THEO CHỈ THỊ KHÔNG TỰ Ý SỬA)

### 3.1. Backend THIẾU API endpoint cho 3 module frontend
| Module Frontend | Interface | Backend tương ứng | Trạng thái |
|---|---|---|---|
| Trips & Split Bill | `TripRepo` | Chưa có Entity/Repo/Service/Controller | ❌ Chưa triển khai |
| Notifications | `NotificationRepo` | Chưa có Entity/Repo/Service/Controller | ❌ Chưa triển khai |
| Activity Templates | `TemplateRepo` | Chưa có Entity/Repo/Service/Controller | ❌ Chưa triển khai |

### 3.2. Model / Entity KHÔNG TƯƠNG THÍCH giữa Backend và Frontend
| Vấn đề | Chi tiết |
|---|---|
| **User thiếu `avatarUrl`** | Frontend `User.avatarUrl` tồn tại, backend `UserEntity` + `AuthResponse.UserDto` không có field này |
| **Thiếu API `updateProfile`** | Frontend `AuthRepo.updateProfile(User)` được định nghĩa nhưng backend không có `PUT /api/auth/users/{id}` |
| **Lệch tên field `limitAmount` vs `limit`** | Backend `CategoryLimitEntity.limitAmount`, Frontend `CategoryBudgetLimit.limit`. Mapper thủ công trong `ApiBudgetRepo` đang bridge 2 tên nhưng cấu trúc lệch |
| **Lệch tên field `rawSnippet` vs `note`** | Backend `ParsedExpenseDto.rawSnippet`, Frontend `ParsedExpenseCandidate.note`. `ApiAiParserService` map `m['rawSnippet']` → `note` |
| **`getTransactionsByDateRange` không có API riêng** | Frontend gọi `getTransactions(userId)` rồi lọc client-side bằng `.where()` |

---

## 4. NHIỆM VỤ CỦA BẠN

### Bước 1: Verification — Kiểm tra các điểm đã sửa
Đọc toàn bộ source code backend và frontend, đối chiếu với mục 2 ở trên, xác nhận từng thay đổi:

| Hạng mục kiểm tra | File cần đọc | Tiêu chí đạt |
|---|---|---|
| Date range query PostgreSQL | `TransactionRepository.java`, `TransactionService.java` | JPQL không còn `YEAR()`/`MONTH()`, dùng `>=` và `<` với `LocalDateTime` |
| BCrypt password flow | `SecurityBeansConfig.java`, `AuthService.java`, `DataInitializer.java` | Register → encode, Login → matches + fallback + auto re-hash |
| Validation annotations | `LoginRequest.java`, `RegisterRequest.java`, `ParseExpenseRequest.java` | Có `@NotBlank`, `@Email`, `@Size` đúng chỗ |
| Controller `@Valid` | `AuthController.java`, `ExpenseParserController.java` | `@Valid @RequestBody` trên các POST endpoint |
| GlobalExceptionHandler | `GlobalExceptionHandler.java` | Xử lý đủ 4 loại Exception, JSON format nhất quán |
| Docker setup | `Dockerfile`, `docker-compose.yml`, `application-postgres.properties`, `pom.xml` | PostgreSQL driver có, profile postgres hoạt động, healthcheck đúng |
| BudgetEntity fix | `BudgetEntity.java` | Không còn duplicate `@Column`, chỉ còn `@Column(name="budget_year")` và `@Column(name="budget_month")` |

### Bước 2: Architectural Review — Kiểm tra luồng kiến trúc
- Xác nhận mỗi API endpoint tuân thủ: **Controller (nhận request, validate) → Service (business logic) → Repository (data access) → Database**.
- Kiểm tra Flutter `ApiXxxRepo` gọi đúng endpoint, đúng HTTP method, đúng format body/params so với backend Controller.
- Xác nhận `app.dart` đang inject đúng `ApiXxxRepo` (không phải Mock) cho Auth, Transaction, Budget, AiParser.

### Bước 3: Risk Assessment — Đánh giá rủi ro
Đánh giá và liệt kê:
- Các technical debt còn tồn tại.
- Các điểm có thể gây lỗi runtime khi chạy thực tế.
- Các vấn đề bảo mật cần giải quyết trước khi production.

### Bước 4: Action Plan — Lập kế hoạch hành động
Phân chia thành các task cụ thể với mức ưu tiên, dự kiến scope (Backend/Frontend/Cả hai), có thể giao cho Coding Agent thực hiện:

- **Sprint 1 (Ưu tiên Cao — Sửa lỗi & Hoàn thiện MVP)**:
  - Ví dụ: Thêm `avatarUrl` vào UserEntity, tạo API updateProfile, v.v.
- **Sprint 2 (Ưu tiên Trung — Mở rộng tính năng)**:
  - Ví dụ: Module Trips, Notifications, Templates.
- **Sprint 3 (Ưu tiên Thấp — Tối ưu & Production-ready)**:
  - Ví dụ: JWT thật, Spring Security filter, pagination, CI/CD.

---

## 5. ĐỊNH DẠNG ĐẦU RA

Tạo báo cáo dạng Markdown gồm:
1. **Bảng đánh giá chất lượng** (checklist ✅/❌/⚠️ cho từng hạng mục ở Bước 1).
2. **Sơ đồ kiến trúc** (mermaid diagram nếu cần) cho luồng Controller→Service→Repository.
3. **Danh sách rủi ro** (Risk Matrix: Mức nghiêm trọng × Khả năng xảy ra).
4. **Kế hoạch hành động chi tiết** (bảng task: STT, Tên task, Ưu tiên, Scope Backend/Frontend, Mô tả, File cần sửa/tạo).

Đọc tài liệu tham chiếu:
- File: `API_INTEGRATION_REPORT.md` (ở thư mục gốc dự án `Budget_n_Buddy/`)
- Toàn bộ source code trong `backend/src/main/` và `frontend/lib/`

