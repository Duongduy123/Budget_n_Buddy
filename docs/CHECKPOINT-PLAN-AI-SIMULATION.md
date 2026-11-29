# Plan / AI simulation checkpoint — 2026-11-29

## Phạm vi và implementation

- Một plan/user/ngày, nhiều hoạt động; CREATE từ chối tồn tại, APPEND giữ items cũ,
  REPLACE thay items khi không completed/linked expense. Ngân sách cuối được chọn
  rõ ràng, tổng tính từ items, không tự tăng. Plan không tạo expense hay chuyển tiền.
- Khóa user trước tìm plan, kiểm tra active sau khóa, giữ đến commit; version kiểm
  tra APPEND/REPLACE. Tăng version mỗi operation thành công kể cả amount=0. Receipt
  theo actor/key, fingerprint semantic payload; replay trước stale check. Failure
  rollback cả metadata/items/receipt. GET detail snapshot và GET receipt chỉ cho actor.
- V15 unique user/date + receipt table + version; dừng nếu duplicates, không sửa
  V1/V5 hay xóa dữ liệu cũ. Bỏ index thường trùng cột; unique index thay vai trò tra cứu.
- Parser yêu cầu STOP, bỏ thought parts, đọc text parts; từ chối trailing JSON.
  AI_BLOCKED/NO_EXPENSE không thử model khác; lỗi retryable fallback tối đa danh sách
  hai model hiện tại. Provider base URL/timeout tiêm bằng config cho test loopback.
- HTTP missing/null/blank ảnh trả INVALID_IMAGE/retryable=false như Base64 sai.
- Flutter có dialog thêm/thay thế và pending journal riêng theo actor/key. Mode/key
  từ model không phải đồng thuận; chỉ retry không hỏi lại khi journal khớp payload.
  Account đổi giữa load/dialog không được gửi request. Chỉ conflict nghiệp vụ xác
  định mới bỏ pending để xem lại; IDEMPOTENCY_CONFLICT không tự sinh key thay thế.
- Picker bỏ nén mặc định, nhận diện JPEG/PNG từ bytes, báo format không hỗ trợ.
  Module nén >1 MiB + toast chất lượng là yêu cầu cho frontend mới, chưa được cài.

## Simulation và bằng chứng

- DailyPlanPostgresTest: simultaneous CREATE (1 success/1 conflict), user lock giữ
  qua commit, simultaneous REPLACE cùng version (1 stale), duplicate APPEND cùng key,
  replay cũ, key khác nội dung, budget/history guard, receipt privacy; trigger DB gây
  lỗi insert sau xóa items rồi kiểm tra snapshot rollback và retry cùng key.
- MilestoneHttpAcceptanceTest: save/invalid replacement/replace/append/replay thực
  qua HTTP, GET detail có version/items, GET receipt outsider404. Các kiểm tra tiền
  thập phân và financial suites trước đó tiếp tục chạy.
- Migration test: schema riêng V14 có duplicate plans; V15 bị chặn, 2 rows còn nguyên,
  DDL version không apply dở. Upgrade V9 đến V15 giữ balances/history/constraints.
- GeminiImageHttpSimulationTest: HTTP server loopback, real-mode pipeline dùng fake
  key; STOP hợp lệ, MAX_TOKENS rồi fallback STOP, missing/invalid/trailing JSON, blocked,
  NO_EXPENSE không fallback, timeout HTTP bounded và HTTP blank-image matrix. Không
  override phương thức gọi provider trong suite này, không kết nối Google.
- Flutter test: dialog APPEND/REPLACE, không tin key từ AI, response mất giữ journal,
  retry đúng payload/key và chỉ xóa journal của request; MIME dựa bytes.
- Backend final: `backend/checkpoint-sim-final.log`, **88 tests, 15 suites**, zero
  failures/errors/skips, đối chiếu 15 Surefire XML. DB riêng localhost:55432/bb_test.

## Review và giới hạn

- Đã đối chiếu version + receipt dưới user lock, không gọi AI khi giữ khóa, conflict
  không tự đổi mode, rollback không giữ key, receipt cũ không bị ghi đè bởi plan mới.
- Lần chạy đầu DB test không còn tồn tại nên không kết nối được; đã dừng run, tạo lại
  container bb-payments-acceptance riêng 55432. Không động DB app5433/backend8081.
- Widget test đầu timeout vì pumpAndSettle chờ spinner trong lúc dialog đang mở;
  test đổi sang pump thời gian hữu hạn cho dialog. Production không thay cơ chế loading
  để làm test pass. Log thất bại được giữ.
- Chưa benchmark live Gemini/OCR, chưa manual browser/điện thoại/live FCM. Chưa triển
  khai toàn bộ test P1/P2 (ảnh hỏng chỉ còn header, byte/pixel boundary đầy đủ, lỗi FK
  HTTP, mọi nhánh account switch, browser storage thật). Không coi simulation là OCR
  acceptance. Pending plan vẫn có giới hạn liệt kê/khôi phục khi mất chat cache ở UI cũ.
- Không thêm idempotency cho CREATE_TRANSACTION/CREATE_EVENT_BUDGET. Không commit,
  tag, deploy hay chốt toàn bộ sản phẩm. Phạm vi checkpoint là backend plan/parser
  và integration tự động; contract mới ở DAILY-PLAN-FRONTEND-CONTRACT.md.

Full Flutter: `frontend/checkpoint-flutter-reviewed.log`, **153 tests passed**.
Kiểm tra local links, UTF-8, code fences và whitespace scoped pass. Lần analyzer
đầu còn các lint thiếu braces; đã sửa, không thay hành vi. Kết quả analyzer cuối
được ghi trong `frontend/checkpoint-analyze-reviewed.log`.

Kết quả analyzer cuối: **No issues found**. Có thể lưu checkpoint với phạm vi
“backend plan/parser và frontend integration đã kiểm chứng tự động”; không ghi
“AI/OCR hoặc toàn bộ sản phẩm đã nghiệm thu”. Chưa tạo Git commit/tag.
