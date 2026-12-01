# Review implementation và contract — 2026-11-28

**Cập nhật khắc phục 2026-11-29:** các finding A–E bên dưới mô tả snapshot trước
khi sửa. A/B/C/D đã được sửa, E có error contract riêng; xem biên bản kiểm thử
[AI parser/action follow-up](AI-ACTION-PARSER-FIXES-2026-11-29.md).
Module nén ảnh thuộc yêu cầu frontend mới, chưa cài vào Flutter hiện tại.

Phạm vi: đọc source các sửa payment/lifecycle gần đây, controller/DTO/service của
auth, budget, event, category/template, AI/parser, notification và ví để viết handoff.
Không sửa production code/test/schema. Worktree có nhiều thay đổi và package di
chuyển từ trước; không thể quy tất cả thay đổi cho một tác giả chỉ từ git status.
Đây không phải nghiệm thu toàn bộ hệ thống hay kiểm tra đầy đủ mọi đường concurrent.

## 1. Các sửa của Sol được xác nhận trong source

| Hạng mục | Quan sát | Giới hạn |
|---|---|---|
| Actor đóng tài khoản | FinancialMutationGuard.forExpenseActor thêm actor vào tập khóa user, lock scope rồi requireActive; update/delete và attach/detach ở TransactionService/TripService gọi guard | Regression điều phối closure/mutation có cho update/delete; chưa thấy test điều phối tương đương riêng cho attach/detach trong suite đã đọc |
| Công nợ sau rời nhóm | DebtQueryService.listForActor lọc debtor/creditor + user active; listForMember gộp membership và phạm vi vào SQL cùng snapshot | Không suy ra former member được đọc summary/toàn bộ event |
| Preview | Listener email/amount và thay source làm mất reviewed khi chưa gửi; confirmation riêng tránh status ghi đè | Còn điểm cập nhật dữ liệu sau write bên dưới |
| Journal | Key chứa actor, scope và UUID request; retry giữ body; remove đúng key; có tương thích journal cũ | UI phục hồi một entry mỗi lần, chưa là danh sách pending đầy đủ; SharedPreferences test không chứng minh mọi browser tab/cache behavior |

Đã đọc lại `backend/plan-acceptance.log`: **57 tests, 0 failure/error/skip**, BUILD
SUCCESS, kết thúc 2026-11-28 22:58:54 +07. `frontend/plan-final-flutter.log`: **144
tests passed**. Đã đối chiếu tên/cấu trúc regression trong MemberPaymentPostgresTest
và payment_page_test. Đây là bằng chứng lịch sử, **không chạy lại** Maven/Flutter
trong lượt review tài liệu. Browser nhiều tab, điện thoại và live FCM vẫn chưa xác minh.

## 2. Finding cần sửa hoặc chốt trước tích hợp mới

### A. Cao — API execute-action cắt phần thập phân của số tiền

Nguồn: `backend/src/main/java/com/budgetbuddy/ai/AiBuddyService.java:680`, `:715`.
CREATE_TRANSACTION dùng Number.longValue() cho amount; CREATE_EVENT_BUDGET làm tương
tự với totalLimit. Ví dụ payload amount=40000.9 trở thành 40000 trước khi gọi service.
Backend nghiệp vụ không còn thấy input gốc để từ chối phần lẻ. String sai kiểu còn
có thể thành ClassCastException/500 thay vì lỗi input. Đây là kết luận từ source,
chưa gửi HTTP tái hiện trong lượt này.

Sửa tối thiểu: typed payload theo action hoặc parser số nguyên exact, validate trước
mọi side effect, trả 400 cho sai kiểu/phần lẻ/overflow. Dùng chung rule tiền cho
REST và AI, giữ authorization trong service. Test 40000.9, string/null, số quá lớn;
xác nhận ví/expense/event/notification không đổi. WholeVndDeserializer hiện gắn
PaymentRequest; không mặc định nó đã bảo vệ toàn bộ DTO khác.

### B. Cao — SAVE_PLAN bỏ items, có thể xóa các hoạt động đã lưu trong ngày

Nguồn: `ai/AiBuddyService.java:700–707`: tạo DTO rồi `setItems(List.of())` bất kể
payload. User xác nhận itinerary 3 hoạt động có thể nhận success nhưng kế hoạch
không còn các hoạt động. `ai/DailyPlanService.java` còn upsert theo user/ngày rồi
xóa items cũ trước khi lưu items mới: nếu cùng ngày đã có plan đầy đủ, nhánh này có
thể xóa các hoạt động cũ bằng danh sách rỗng. Sửa: typed items, validate category/amount/tổng phân bổ,
lưu đầy đủ trong transaction; hoặc công bố rõ chỉ lưu bản tóm tắt và không hứa
lưu itinerary và không xóa items cũ ngoài ý muốn. Test save rồi đọc DB đối chiếu từng
item; thêm DTO/API đọc chi tiết items nếu frontend cần (controller hiện chỉ trả list
DailyPlanEntity, chưa expose getPlanItems). Chưa tái hiện runtime.

### C. Vừa — Lỗi constraint trả nguyên thông tin database ra client

Nguồn: `common/exception/GlobalExceptionHandler.java:90`: message lấy
getMostSpecificCause().getMessage(). Ví dụ xóa category đang được tham chiếu có thể
trả tên constraint/table hoặc chi tiết key; UI hiển thị thẳng sẽ lộ thông tin nội bộ.
Sửa: response message/code an toàn, chi tiết log server được lọc với correlation ID.
Test FK/unique conflict không có SQL/schema/key detail trong response. Không chỉ
che toast frontend vì HTTP client khác vẫn nhận raw message.

### D. Vừa — Sau payment/offset UI chưa tự refresh dữ liệu liên quan

Nguồn: `frontend/lib/features/payments/payment_page.dart`, submit/resolve/cancelExpense/
receivingWallet. Các hàm đổi message hoặc clear reviewed, không cập nhật wallets,
debts, proposals từ response/refetch. Ví dụ trả 40.000đ xong receipt mới đã hiện
nhưng số dư/dư nợ còn cũ tới lần tải lại; thao tác tiếp theo có thể dùng version cũ.
Không phải bằng chứng chuyển tiền sai. Frontend mới phải invalidate/refetch sau
thành công; tách lỗi refresh khỏi lỗi write để không gửi lại payment đã thành công.
Nếu giữ UI cũ để demo, bổ sung refresh nhỏ là đủ, không cần thiết kế lại trang.

### E. Giới hạn contract — AI parser chưa phân biệt ảnh không có chi tiêu với lỗi dịch vụ

Nguồn: `transaction/ExpenseParserService.java:69–84` và pipeline ảnh. Real mode có
thể trả [] cho cả không trích xuất được và provider thất bại. Không thấy tạo tiền
mẫu trong real fallback tại nhánh này; dữ liệu mẫu chỉ nhánh simulated. Tuy vậy
frontend không có status để giải thích chính xác nguyên nhân.
Tạm thời nói “Chưa trích xuất được”, cho nhập tay. Nâng cấp nhỏ: structured status
kèm items và retryable, không fake item. Test ảnh không liên quan, invalid response,
provider timeout và simulated mode độc lập. Status mới là đề xuất, chưa triển khai.

## 3. Các điểm contract đã làm rõ, không tự coi là defect mới

- Login/register public vẫn cần CSRF; Bearer sai không fallback session.
- Personal categoryLimits null giữ nguyên, [] xóa hết, array thay toàn bộ; group
  limits là từng request. Chưa có invariant tổng category limits ≤ totalLimit.
- Không có optimistic version chung cho budget/category/profile; client không được
  hứa chống ghi đè giữa hai tab chỉ bằng refresh hoặc disable button.
- PUT category thiếu isActive có thể thành false; adapter phải gửi đủ trạng thái.
- Chuyển ví cùng user có key optional; client mới luôn cung cấp. Member receipts
  không dùng cho lookup chuyển giữa ví cùng user.
- Execute-action chưa có idempotency, có HTTP200 success:false; chat write phụ thuộc
  config. Không bật tự retry như GET và không coi lời AI là receipt.
- Account/event/expense soft-delete không làm DELETE category/template/budget tự
  trở thành soft-delete. Không có bulk atomicity chung.
- Error shape chưa thống nhất; LocalDateTime chưa mang timezone; cần quy ước adapter
  và deployment, không tự dựng response/schema mới ở client.

## 4. Thay đổi tài liệu và bước tiếp theo

Tạo `FRONTEND-BACKEND-CONTRACT.md` làm entrypoint chung; financial contract giữ nội
dung sâu về tiền và link về entrypoint. Tài liệu mới gồm auth/CSRF, payload/null,
multiselect, budget/event, category/template, analytics, AI/parser, notification,
cache invalidation và tiêu chí acceptance. Không đổi API production trong lượt này.

Ưu tiên backend: A → B → C; E có thể làm sau nếu giữ thông báo fallback trung tính.
D là yêu cầu bắt buộc cho frontend mới, sửa UI cũ nếu còn dùng để nghiệm thu.
Khi sửa cần test mới cho từng finding và chạy lại suite liên quan; các tổng test cũ
không chứng minh các finding A–E đã được khắc phục.
