# Budget&Buddy — Bản gộp (nền: Branch B + tính năng của Branch A)

> **Trạng thái kiểm chứng (đọc trước):** code mới chỉ được **rà soát tĩnh** (cú pháp, import, nhất quán kiểu `int`, đối chiếu entity ↔ migration ↔ DTO).
> **Chưa biên dịch, chưa chạy test, chưa chạy app** (môi trường tạo bản này không có Flutter SDK và không tải được Maven). Hãy chạy các bước ở mục 3 và báo lỗi nếu có — nhiều khả năng chỉ là lỗi nhỏ về import/kiểu.

## 1. Có gì mới so với Branch B

| Tính năng (từ A) | Backend | Frontend |
|---|---|---|
| Mục tiêu tiết kiệm (tạo/sửa/xóa, nạp, rút) | `/api/savings-goals` (+ `/{id}/deposit`, `/{id}/withdraw`), migration `V6` | Hồ sơ → **Mục tiêu tiết kiệm** |
| Chi tiêu chuyến đi, chia tiền, ảnh hóa đơn | `/api/trips/{tripId}/expenses`, `/split-summary`, migration `V7` | Chi tiết chuyến đi → **Chi tiêu & chia tiền nhóm** |
| Quyết toán nợ (đơn giản hóa nợ) | `SplitCalculator` (chia dư theo VND nguyên, tổng số dư = 0) | Bấm một khoản nợ → xác nhận → ghi thành khoản chi |

Khác biệt cố ý so với A: ID là `int` (theo B), người dùng lấy từ **phiên đăng nhập** (không tin `userId` do client gửi), chỉ thành viên chuyến đi mới xem/ghi được, sửa/xóa chỉ chủ khoản chi hoặc chủ chuyến.
Logic gốc của B (giao dịch, ngân sách, cảnh báo, push, AI Buddy, auth, Flyway V1–V5) **không bị sửa**. Danh sách file đã đụng tới nằm trong `CHANGES.md`.

## 2. Yêu cầu
- JDK 17, Maven 3.9+
- Docker (cho PostgreSQL) — hoặc PostgreSQL 16 cài sẵn
- Flutter SDK (Dart ≥ phiên bản trong `frontend/pubspec.yaml`; B dùng `withValues` nên cần Flutter ≥ 3.27)
- Khóa Gemini chỉ cần nếu muốn dùng AI thật — **đặt qua biến môi trường/`.env`, không commit**.

## 3. Chạy

### 3.1 Cơ sở dữ liệu
```powershell
docker compose up -d postgres
```
Compose map Postgres ra cổng **5433** (db `budgetbuddydb`). Profile `postgres` của backend mặc định cũng trỏ `localhost:5433`, nên khớp nhau. Flyway tự chạy V1–V7 khi backend khởi động.

### 3.2 Backend (cổng 8081)
```powershell
cd backend
$env:SPRING_PROFILES_ACTIVE="postgres"
mvn spring-boot:run
```
Hoặc đặt `SPRING_DATASOURCE_URL / _USERNAME / _PASSWORD` (xem `.env.example`) rồi `mvn spring-boot:run`.
- Swagger: http://localhost:8081/swagger-ui.html (tag mới: savings goals, trip expenses)
- AI giả lập khi chưa có khóa: `BUDGETBUDDY_AI_MODE=mock` (nếu mode này được B hỗ trợ — **chưa xác minh**).

### 3.3 Frontend
```powershell
cd frontend
flutter pub get
flutter run -d chrome
```
Đăng ký/đăng nhập → tab **Hồ sơ** → *Mục tiêu tiết kiệm*, hoặc *Chuyến đi & Nhóm* → mở chuyến → *Chi tiêu & chia tiền nhóm*.
Chế độ demo (mock repo) dùng khi app được khởi tạo với `MockAuthRepo`; khi đó chi tiêu chuyến đi/tiết kiệm chạy trong bộ nhớ.

### 3.4 Test
```powershell
cd backend
mvn -Dtest=SplitCalculatorTest test      # thuần Java, không cần DB
mvn test                                 # các test cũ của B cần PostgreSQL thật (budgetbuddy_testdb, cổng 5432)
cd ../frontend
flutter analyze
flutter test
```

## 4. Kiểm tra nhanh bằng tay (nghiệm thu chức năng)
1. Tạo chuyến đi, thêm ≥ 2 thành viên (đã đăng ký).
2. Thêm khoản chi 100.000 ₫ chia 3 người → số dư các thành viên cộng lại = 0, không mất 1 ₫ lẻ.
3. Bấm một khoản nợ → xác nhận → nợ giảm/biến mất.
4. Đính ảnh hóa đơn (≤ ~5 MB) → mở lại xem được.
5. Đăng nhập tài khoản khác (không thuộc chuyến) → gọi `/api/trips/{id}/expenses` phải bị từ chối (403/404).

## 5. Giới hạn đã biết (chưa sửa vì ngoài phạm vi "không sửa code của B")
- `anyRequest().permitAll()` và các controller cũ (Transaction/Budget/Category/AiBuddy) vẫn tin `userId` từ request → cần siết bảo mật trước khi coi là hoàn chỉnh.
- AI `executeAction` mặc định `userId=1`; `SAVE_PLAN` lưu lịch trình rỗng.
- `TripDetailPage` của B vẫn là prototype dữ liệu giả; phần chi tiêu thật nằm ở trang mới.
- Báo cáo môn học (CO3103) vẫn thiếu mục Task 4–5 và phần khai báo dùng AI — cần viết thêm.
- Ảnh hóa đơn lưu base64 trong DB (đủ cho đồ án; production nên dùng object storage).
- Số tiền là VND nguyên (không có số lẻ).
