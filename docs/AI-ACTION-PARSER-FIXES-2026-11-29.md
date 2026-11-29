# AI action, parser và payment refresh — 2026-11-29

**Follow-up:** phần plan đã được nâng thành CREATE/APPEND/REPLACE có version/key;
GET detail items đã có; parser kiểm tra finishReason và HTTP blank image thống nhất.
Các giới hạn mô tả bên dưới là snapshot trước follow-up. Đọc contract hiện hành tại
[daily plan contract](DAILY-PLAN-FRONTEND-CONTRACT.md) và bằng chứng mới tại
[checkpoint simulation](CHECKPOINT-PLAN-AI-SIMULATION.md).

Phạm vi được duyệt: khắc phục 5 finding trong frontend/backend contract review;
giữ các thay đổi có sẵn của worktree. Không migration, không đổi V1. Không commit.

## Thay đổi và review từng nhóm

1. **Tiền qua execute-action:** ExactNumbers chỉ nhận integer, kiểm tra phạm vi
   trước khi chuyển kiểu; amount/totalLimit bắt buộc dương. Tiền plan không âm,
   ID phải nguyên dương trong phạm vi int. Không cắt phần lẻ hoặc ép string.
   Unit test xác nhận input sai không gọi transaction/event service; HTTP/PostgreSQL
   xác nhận amount=40000.9 trả 400, balance/expense/event/notification không đổi.
2. **SAVE_PLAN:** map đủ từng item, bắt buộc list không rỗng, category thật thuộc actor
   hoặc hệ thống; service kiểm tra mọi item và tổng trước khi sửa entity/xóa items.
   Tổng items bằng allocatedAmount và không vượt totalBudget; replacement cùng ngày
   vẫn một transaction. HTTP/PostgreSQL chứng minh lưu 1 item, invalid replacement
   giữ title/items cũ, valid replacement thành 2 items đúng tổng. Không thêm workflow
   metadata-only hoặc xóa hết items. GET plans vẫn chưa có endpoint items riêng.
3. **Constraint error:** handler trả 409 RESOURCE_CONFLICT với message cố định;
   không chuyển root-cause DB vào HTTP. Unit test cố tình đưa secret SQL/key vào
   exception rồi kiểm tra không xuất hiện trong response.
4. **Payment UI:** tách refreshData khỏi perform để refresh sau write trong cùng
   trạng thái busy; refreshAfterWrite giữ receipt/thành công khi GET lỗi và báo rõ.
   Áp dụng submit, proposal resolve, receiving route và cancel expense. Widget test
   xác nhận số dư mới được tải, refresh lỗi không phát sinh POST thứ hai, journal
   request thành công được xóa đúng; retry refresh chỉ GET. Luồng journal cũ vẫn pass.
5. **Ảnh:** kiểm tra Base64, byte size, MIME JPEG/PNG và dimensions từ metadata
   trước provider. Phân biệt 422 NO_EXPENSE, 400 INVALID_IMAGE, 413 IMAGE_TOO_LARGE,
   502 INVALID_MODEL_OUTPUT, 503 AI_UNAVAILABLE, 504 AI_TIMEOUT. Empty output hợp lệ
   không thử fallback thành chi tiêu giả. Invalid item làm thất bại toàn extraction,
   không âm thầm giữ partial results. Provider error không đưa body/credential ra client.
   Flutter adapter nhận structured ApiException và hiển thị riêng lỗi ảnh bằng tiếng
   Việt. Image timeout client 100s, đủ hai lần provider timeout 45s cộng overhead thông
   thường; không phải bảo đảm latency. Không thay text parser fallback hiện tại.

## Contract và phạm vi chưa xác minh

- `FRONTEND-BACKEND-CONTRACT.md` là contract hiện hành; financial contract cập nhật
  refresh behavior. Review cũ giữ lịch sử, có link tới biên bản này.
- Nén ảnh mới chỉ là yêu cầu contract: trigger **>1 MiB**, target ≤1 MiB, bắt buộc toast
  khi đã nén/resize; preview, orientation, giữ rõ chữ, progress/cancel và failure UX.
- Backend ceiling cấu hình mặc định 4 MiB decoded và 24 triệu pixel, tách khỏi trigger
  frontend. Đây là giới hạn bảo vệ ban đầu, chưa có benchmark provider/OCR xác nhận.
- Chưa chạy browser/điện thoại/live Gemini/live FCM; test provider dùng stub offline,
  không chứng minh chất lượng OCR thực. Không cài thư viện JavaScript vào Flutter.
- Không thêm idempotency cho execute-action, không đóng các điểm ngoài 5 finding
  như API đọc plan items, optimistic version hay chuẩn hóa toàn bộ action payload.

## Bằng chứng kiểm thử

- `backend/ai-contract-fixes-acceptance.log`: clean Maven, 77 tests, zero
  failures/errors/skips; gồm 8 suite PostgreSQL/HTTP liên quan + 5 suite AI/parser/unit.
  DB riêng localhost:55432/bb_test; không thao tác DB ứng dụng 5433.
- `frontend/ai-contract-fixes-flutter.log`: full Flutter 150 tests passed.
- Lần Maven chạy trong sandbox không mở được dependency-cache lock; lần chạy được
  cấp quyền dùng cache đã thành công. Không phải lỗi compile hoặc regression.
- Lần clean Maven cuối sau review: `backend/ai-contract-fixes-final.log`, **77 tests
  pass**, 13 suite, không failure/error/skip; đối chiếu trực tiếp 13 Surefire XML.
  Bao gồm chỉnh parser validation và cấu hình image ceiling cuối cùng.
- Scoped Flutter analyzer: `frontend/ai-contract-fixes-analyze-final.log`, **No issues
  found**. Lần analyzer trước có một lint thiếu braces trong test, đã sửa; không
  thay đổi hành vi. Full Flutter 150 pass ở trạng thái production source cuối;
  chỉnh frontend sau đó chỉ thêm braces cho test lint.
- Kiểm tra whitespace cho các file tracked bị sửa và kiểm tra UTF-8, code fences,
  liên kết local của contract/review đều pass. Không phát hiện thêm lỗi chặn trong
  phạm vi review này; các giới hạn live/manual và API ngoài phạm vi vẫn còn như trên.
