# Hợp đồng tích hợp frontend–backend Budget&Buddy

> Monorepo addendum (2026-12-02): this `docs/` contract is canonical; copied `frontend/docs/backend-reference/` files are historical snapshots. The [GroupBudget domain addendum](group-budget/GROUP_BUDGET_DOMAIN_CONTRACT.md) approves standalone finance and independent member selection from multiple accessible groups. Existing group/member/financial APIs are reused; the capability still defaults OFF in current source. The [final extension plan](MVP_FINAL_EXTENSION_PLAN.md) specifies the API handoff. **Update 2026-12-02:** `GET /api/finance/statistics` is now implemented — see the final MVP delivery addendum at the end of this file (D1-A gross recorded accounting retained; D2-A Wallet Movement History deferred, out of scope). Preserve `trip_id`, classify with `group_budget_id`.

Cập nhật: 2026-11-29. Đối chiếu controller, DTO và service trong checkout hiện tại.
Đây là điểm vào cho frontend mới. Chi tiết tiền, công nợ và bù trừ nằm trong
[financial action contract](FRONTEND-FINANCIAL-ACTION-CONTRACT.md).
Báo cáo kiểm tra và giới hạn bằng chứng: [review](FRONTEND-BACKEND-CONTRACT-REVIEW.md).

**Cách đọc:** “Hiện có” mô tả source; “Frontend cần” là tiêu chí tích hợp;
“Cần bổ sung backend” chưa phải API có thể gọi. Không suy ra tính năng đã nghiệm thu
chỉ vì được ghi trong tài liệu này. URL bên dưới tính từ `/api`.

## 1. HTTP, dữ liệu và xử lý lỗi

- Base URL lấy từ cấu hình môi trường; không hardcode hostname/cổng production.
  JSON dùng `Content-Type: application/json`. Không mặc định mọi response có body:
  DELETE thường trả 204; GET ngân sách tháng chưa có cũng trả 204.
- ID là ID do server cấp. Không dùng index, tên, email hay ID giả làm khóa tài nguyên.
  Mọi picker phải lấy danh sách hợp lệ từ API và lưu ID; tên chỉ để hiển thị.
- Không gửi nguyên response entity ngược lên server. Adapter tạo allowlist trường
  request; loại `id`, owner/actor, số dư tính toán, metadata xóa và audit nếu không
  thuộc DTO ghi của endpoint. Đây không thay thế kiểm tra backend.
- Tiền nghiệp vụ mới là VND nguyên, gửi JSON number không format. Giá trị 0 chỉ hợp
  lệ ở những trường cho phép, như phần chia hoặc số dư mở ví; không làm tròn âm thầm.
  Client JavaScript phải chặn số vượt giới hạn integer chính xác; không coi toàn bộ
  Java Long là biểu diễn chính xác được bằng JavaScript Number.
- Ngày event là `YYYY-MM-DD`; năm/tháng ngân sách là số, tháng 1–12.
  Transaction/parser dùng LocalDateTime, không có offset: không tự thêm `Z` rồi đổi
  ngày. Quy ước múi giờ thống nhất khi triển khai còn cần chốt; không coi các trường
  này là UTC instant. Chuyển timezone tùy tiện có thể đổi tháng của giao dịch.
- Error hiện chưa có envelope/code ổn định cho mọi endpoint. Adapter chấp nhận
  `message`, `error`, `details` (field → message), body rỗng hoặc không phải JSON.
  Không dùng regex thông báo tiếng Anh làm logic nghiệp vụ lâu dài.
- 400: dữ liệu sai; 401: xác thực lại; 403: quyền hoặc CSRF; 404: không khả dụng;
  409: xung đột/quy tắc/phiên bản. Không coi mọi 403 là hết phiên, mọi 404 là đã xóa,
  hoặc mọi 409 là “giao dịch chắc chắn chưa tồn tại”. Một số endpoint legacy dùng
  400 cho lỗi quyền; xử lý quyền vẫn phải dựa vào server, không tự mở khóa chức năng.
- Network error, timeout, 5xx: kết quả write có thể chưa rõ. Giữ payload/key nếu có
  idempotency. GET lookup trả 404 chưa chứng minh request gốc không còn chạy.
  Không tự retry POST không có cơ chế chống trùng. Không hiển thị raw SQL/stack trace.
- Danh sách hiện thường là array, chưa có hợp đồng phân trang chung. Không tự gửi
  `page/size` rồi giả định server đã phân trang; 100 receipt gần nhất không phải toàn
  bộ lịch sử. Hiển thị giới hạn này nếu dùng để tra cứu, không dùng để tổng kết sổ sách.

Nguồn: `config/SecurityConfig.java`, `common/exception/GlobalExceptionHandler.java`,
controller/DTO trong từng module dưới `backend/src/main/java/com/budgetbuddy/`.

## 2. Đăng nhập, phiên, hồ sơ và đổi account

Hiện có hai cách xác thực: cookie session và Bearer. Backend chọn Authorization
header nếu có; Bearer sai không fallback sang session dù cookie còn hợp lệ.

Luồng web dùng session:

1. GET `/auth/csrf` với credentials/cookie được bật; nhận `{token, headerName}`.
2. Gửi token bằng đúng header đó (hiện `X-XSRF-TOKEN`) cùng cookie khi POST login,
   register và các request thay đổi dữ liệu. Public login/register vẫn chịu CSRF.
3. POST `/auth/login` hoặc `/auth/register`; response có `token` và `user`.
   Backend đổi session ID. GET `/auth/me` khi khởi động lại để xác nhận account.
4. Sau session mới/logout, lấy lại CSRF khi cần. Không retry mù một write khi lỗi
   chưa được xác định là CSRF. Không gửi Bearer cũ kèm session mới.

Session idle hiện 15 phút. Cookie `SESSION` HttpOnly, SameSite=Lax; CORS cho phép
credentials theo origin cấu hình. Cross-origin không đồng nghĩa cross-site:
frontend/backend khác site có thể bị SameSite chặn cookie; phải chốt deployment
và test thực tế, không chỉ đổi `credentials: include`. Không tắt CSRF để chữa CORS.
Client Bearer đã xác thực được miễn CSRF ở các API được bảo vệ; bootstrap
login/register vẫn phải theo hành vi thực tế của SecurityConfig.

- GET/PUT `/auth/me`; GET/PUT `/auth/users/{id}` chỉ cho chính user.
  PUT `/auth/users/{id}/password` dùng DTO `ChangePasswordRequest`, không gửi vào
  form profile chung. Không tự giả định có refresh-token hay reset-password API.
- Logout: POST `/auth/logout?deviceToken=...` hỗ trợ thu hồi subscription của thiết
  bị hiện tại; URL-encode token, không log URL chứa token. Thực hiện khi credential
  còn dùng được; xóa token SDK ở client không phải bằng chứng DB đã revoke.
- Khi logout/401/đổi account: xóa dữ liệu hiển thị, cache/query theo account, hủy hoặc
  bỏ qua response cũ bằng identity/generation. Không hiển thị receipt/chat account A
  khi B vừa login. Request đang bay phải giữ credential/actor của chính request đó.
- Journal tài chính chưa rõ kết quả phải được cách ly theo account; không cho B
  đọc/retry journal A, không xóa mù journal A khi logout vì mất khả năng phục hồi.
  Không lưu bearer, password, ảnh hóa đơn vào journal thanh toán.
- Đóng tài khoản: dùng preflight rồi DELETE như financial contract; không chỉ logout
  ở client. Kiểm tra preflight thành công không đảm bảo DELETE tiếp theo thành công.

Nguồn: `auth/AuthController.java`, `common/security/RequestAuthenticationFilter.java`.

## 3. Ngân sách cá nhân và chọn nhiều category

Hiện có GET `/budgets`, GET `/budgets/month?year=2026&month=11`, POST `/budgets`,
PUT/DELETE `/budgets/{id}`. POST là upsert theo actor + tháng, hiện trả 201 cả khi
cập nhật ngân sách tháng đã tồn tại; không dùng HTTP 201 để suy ra “tạo thêm bản ghi”.

```json
{
  "year": 2026,
  "month": 11,
  "totalLimit": 3000000,
  "categoryLimits": [
    {"categoryId": 12, "limit": 1000000},
    {"categoryId": 18, "limit": 500000}
  ]
}
```

ID trên chỉ minh họa. `year` và `month` phải đi cùng nhau, bắt buộc khi POST.
Khi cập nhật ngân sách hiện có:

| `categoryLimits` | Hành vi hiện có |
|---|---|
| Không gửi hoặc null | Giữ danh sách cũ |
| `[]` | Xóa toàn bộ limits |
| Danh sách có phần tử | Thay toàn bộ, không merge từng phần tử |

Frontend phải hiển thị đủ các phần tử sẽ giữ trước khi gửi replacement; bỏ chọn
category phải loại cả amount khỏi payload. Không trùng ID; từng limit dương;
category thuộc actor hoặc hệ thống. Category inactive đã có trong ngân sách được
backend cho giữ, không được thêm mới tùy tiện. Không thay ID cũ bằng category cùng tên.
Source hiện không kiểm tra tổng category limits ≤ totalLimit: đây **chưa phải**
invariant backend. Nếu UX muốn giới hạn này cần thống nhất và bổ sung backend/test.
Chưa có version/ETag cho chỉnh ngân sách: hai tab có thể ghi đè cấu hình; refresh
trước sửa giúp UX nhưng không tạo bảo đảm chống lost update.

Nguồn: `budget/BudgetDto.java`, `budget/BudgetService.java`.

## 4. Event, thành viên, ngân sách nhóm

`/events` và `/trips` là alias cùng resource; chọn một alias trong adapter, không
tạo hai cache/entity khác nhau. Không nhầm eventId với groupBudgetId bên trong DTO.

| Thao tác | Endpoint / body quan trọng |
|---|---|
| Danh sách/chi tiết/tạo/sửa/archive | `/events`, `/events/{id}` theo HTTP method |
| Thành viên và tổng hợp | GET `/{id}/members`, `/{id}/members/summary` |
| Thêm/xóa member | POST `/{id}/members`; DELETE `/{id}/members/{userId}` |
| Rời nhóm | POST `/{id}/leave` |
| Chuyển owner | POST `/{id}/transfer-ownership`, `{"userId": successorId}` |
| Tổng ngân sách nhóm | GET/PUT `/{id}/budget`, PUT body `{"totalLimit": ...}` |
| Limits nhóm | GET `/{id}/budget/categories`; PUT `/{id}/budget/categories/{categoryId}` body `{"limit": ...}`; DELETE cùng path |
| Giao dịch và phần chia | GET `/{id}/transactions`; GET `/{id}/transactions/{txId}/splits` |
| Attach/detach giao dịch | POST/DELETE `/{id}/transactions/{txId}` |

Các path `/{id}` trong bảng đều có prefix `/events`.
Owner quản trị nhóm; quyền từ server, không từ ownerId route client. Chủ giao dịch
có quyền sửa/attach/detach theo kiểm tra service; quyền owner xóa giao dịch nhóm
không có nghĩa owner được sửa tùy ý chi tiêu của thành viên khác.
Không dùng endpoint `/settle` cũ: hiện bị chặn, thanh toán qua debts/payments.

Group totalLimit có thể null để tracking-only, khác ngân sách cá nhân bắt buộc limit
dương khi tạo. Group category limits cập nhật từng category, không phải replacement
array như ngân sách cá nhân. Nếu UI chỉnh 5 mục, đó là nhiều request độc lập: hiển thị
mục thành công/thất bại và tải lại; không quảng cáo lưu all-or-nothing.
Tương tự thêm nhiều member không có bulk transaction contract.
Rời nhóm không xóa nợ; giữ lối vào `/debts/mine` và receipt. Proposal của former member
cần truy cập theo eventId đã biết; chưa có endpoint proposal toàn cục tương đương mine.

Nguồn: `event/TripController.java`, `event/TripService.java`, DTO trong `event/dto`.

## 5. Category, template, ví và báo cáo

- `/categories` và `/templates`: GET danh sách khả dụng; POST, PUT/DELETE `/{id}`.
  Không sửa/xóa dữ liệu hệ thống hay của user khác. Category PUT dùng boolean
  `isActive`: nếu chỉ gửi name, primitive mặc định false có thể vô hiệu hóa category;
  luôn gửi trạng thái mong muốn. DELETE category hiện là xóa cứng, có thể bị FK chặn.
  Không suy ra mọi DELETE toàn hệ thống đều là soft delete.
- Template chỉ điền form, không chứng minh category còn khả dụng hoặc đã tạo expense.
  `suggestedAmount` là gợi ý; user phải kiểm tra amount/category/wallet trước lưu.
  `null` trong update template thường là giữ nguyên, không phải clear field.
- `/wallets/transfer` là chuyển giữa ví cùng actor, body gồm `fromWalletId`,
  `toWalletId`, `amount`, `idempotencyKey`; response là danh sách WalletDto.
  Backend hiện cho thiếu key; frontend mới **phải gửi key** để có chống trùng.
  Không dùng lookup receipt `/wallet-transfers/by-request-key` cho luồng này.
- `/wallets/{id}/sync` chưa có tích hợp external thực: không hiện “đồng bộ ngân hàng
  thành công” giả. Nhãn liên kết ví không phải bằng chứng chuyển tiền ra ngoài hệ thống.
- GET `/transactions`, `/transactions/summary`, `/transactions/analytics` hiện còn
  yêu cầu query `userId` dù server thay bằng actor. `/ai/buddy/plans` đã bỏ yêu cầu này. Adapter
  gửi actorId để tương thích, tuyệt đối không coi đó là cơ chế chọn user khác.
- Summary nhận year/month; analytics nhận months mặc định 6. Transaction list ưu tiên
  startDate/endDate nếu cả hai có mặt; không trộn hai kiểu lọc rồi đoán kết quả.
- Dùng analytics DTO (`monthlyTrend`, `categoryBreakdown`, `dailyTrendCurrentMonth`,
  `totalWalletBalance`...), không suy ra tổng tài sản từ danh sách expense hoặc 100
  receipt. Chi tiêu, chuyển tiền và trả nợ là các khái niệm khác nhau; không cộng
  payment lần nữa vào expense. Biểu đồ phải có empty/loading/error, không biến lỗi
  tải thành “chi tiêu bằng 0”. Không vẽ data demo thay response thật trong production.

## 6. AI Buddy và trích xuất chi tiêu

Hiện có POST `/ai/buddy/chat`, `/recommend-activities`, `/execute-action` và GET
`/ai/buddy/plans`. Chat nhận `message`, `history` (role `user`/`buddy`, content,
timestamp), các context như dailyBudget/groupSize/activitySetting và ảnh tùy chọn.
Actor do server gán lại. History phía client không phải dữ liệu tài chính hay quyền
đáng tin; số dư, nợ và quyền vẫn phải lấy/kiểm tra từ database.

Response chat có `replyText`, `nextStep`, `quickOptions`, `suggestedPlaces`,
`itinerary`, `proposedAction`, `agentStepsTrace`, `agentMode`. Frontend cần:

- Render text an toàn, không chạy HTML/script/tool từ lời AI. Chỉ mở URL qua scheme
  allowlist; không đưa trace kỹ thuật ra luồng sản phẩm thông thường.
- Chỉ enable action type được hỗ trợ, với payload đầy đủ và user xác nhận. Không suy
  ra giao dịch thành công từ câu “đã tạo”; cần resource ID/response API rồi fetch lại.
- `/execute-action` nhận `{actionType,payload}`; code hiện xử lý CREATE_TRANSACTION,
  SAVE_PLAN, CREATE_EVENT_BUDGET. Không dùng SET_BUDGET chỉ vì có trong comment DTO.
  HTTP 200 có thể chứa `success:false`; kiểm tra body. SAVE_PLAN có idempotency riêng;
  CREATE_TRANSACTION/CREATE_EVENT_BUDGET chưa có, timeout phải đối soát trước gửi mới.
- SAVE_PLAN dùng CREATE/APPEND/REPLACE, tối đa một plan/user/ngày, khóa + version +
  request key. Có API detail kèm items và lookup receipt. Dialog hỏi thêm hay thay
  thế; không để AI tự quyết định đồng thuận. Xem wire contract, budget, lỗi và recovery
  trong [daily plan contract](DAILY-PLAN-FRONTEND-CONTRACT.md).
- Tiền trong execute-action phải là JSON integer, không chấp nhận string/phần lẻ/
  null/overflow; CREATE_TRANSACTION.amount và CREATE_EVENT_BUDGET.totalLimit bắt buộc
  dương. Không dựa vào backend tự sửa hay làm tròn dữ liệu AI.
- `agent-auto-write` mặc định false nhưng cấu hình có thể bật write trong chat.
  Deployment cho UX xác nhận phải giữ false. Không tuyên bố `/chat` luôn read-only
  ở mọi cấu hình; backend cần kiểm thử riêng nếu cho phép auto-write.
- Giá hoạt động là ước tính; itinerary không phải expense đã lưu. Không tự thay
  category không hợp lệ bằng ID 1 hoặc danh mục đầu tiên. Lời khuyên ngoài nghiệp vụ
  cần từ chối an toàn; bộ lọc frontend không phải hàng rào authorization.

Parser là luồng **nháp → user review → lưu expense**:

| Endpoint | Body | Kết quả hiện có |
|---|---|---|
| POST `/expenses/parse` | `{"text":"..."}` | Array ParsedExpenseDto |
| POST `/expenses/parse-image` | `imageBase64`, `imageMimeType`, `hint` tùy chọn | Cùng array; không phải multipart |

ParsedExpenseDto có title, amount, categoryId có thể null, date, rawSnippet. Không có
transactionId vì parse chưa lưu. Giữ đúng các dòng user chọn; bỏ chọn không được gửi
âm thầm; không lưu đồng thời tổng hóa đơn và mọi dòng hàng gây đếm đôi.
Cho sửa category/amount/date/wallet; validate lại ID từ API. Nếu lưu từng dòng bằng
POST `/transactions`, phải track thành công/thất bại riêng, không retry cả batch.

Ảnh thành công giữ response array cũ; lỗi trả `{status, code, message, retryable}`:

| HTTP | code | Frontend hiển thị / xử lý |
|---|---|---|
| 422 | NO_EXPENSE | Không tìm thấy khoản chi có thể đọc được; chọn ảnh khác hoặc nhập tay. Không retry tự động cùng ảnh |
| 422 | AI_BLOCKED | AI không thể xử lý ảnh do bộ lọc provider; chọn ảnh khác/nhập tay, không đổi model để vượt chặn |
| 400 | INVALID_IMAGE | Base64 sai, MIME không khớp hoặc không nhận diện được JPEG/PNG; chọn lại |
| 413 | IMAGE_TOO_LARGE | Vượt dung lượng hoặc số pixel backend; crop/tối ưu/chọn lại |
| 502 | INVALID_MODEL_OUTPUT | Kết quả AI sai cấu trúc/tiền không hợp lệ; cho retry hoặc nhập tay |
| 503 | AI_UNAVAILABLE | Thiếu cấu hình/provider lỗi/mất kết nối; thử lại hoặc nhập tay |
| 504 | AI_TIMEOUT | Provider quá thời gian; thử lại hoặc nhập tay |

NO_EXPENSE ở đây nghĩa là không trích xuất được khoản chi đọc được, không phải kết
luận tuyệt đối ảnh không có giao dịch. Một output sai không được chuyển thành NO_EXPENSE.
Lỗi được hiển thị riêng trong UI hiện tại; không gộp về danh sách rỗng. `retryable`
cho biết có thể thử lại, không yêu cầu client lặp vô hạn. Parser không ghi expense.
Simulated mode chỉ dùng test/demo có nhãn; vẫn kiểm tra input ảnh trước khi tạo mẫu.
Missing/null/blank imageBase64 qua validation HTTP cũng trả INVALID_IMAGE với
retryable=false. Malformed JSON body vẫn thuộc contract lỗi request body chung.
Backend yêu cầu finishReason=STOP, bỏ thought parts và từ chối JSON trailing data.
NO_EXPENSE/AI_BLOCKED không thử model dự phòng; output sai/network/timeout fallback
có giới hạn. Simulation chạy ai.mode=real, provider-base-url trỏ loopback và
provider-timeout-ms nhỏ. Đây là cấu hình server tin cậy, không nhận từ user;
production giữ URL HTTPS mặc định. Simulation không chứng minh độ chính xác OCR thật.

### Nén ảnh trên frontend mới

Flutter cũ đã bỏ resize/nén mặc định 1024px/quality 80, đọc MIME từ bytes và báo rõ
định dạng không hỗ trợ trước gửi. Đây chưa phải module nén theo threshold; ảnh lớn
vẫn có thể nhận IMAGE_TOO_LARGE từ backend.

- Threshold kích hoạt: **lớn hơn 1 MiB = 1.048.576 bytes**, tính trên bytes ảnh gốc,
  không trên chuỗi Base64. Đúng 1 MiB không kích hoạt chỉ vì dung lượng.
- Mục tiêu sau nén ≤ 1 MiB; giữ tỷ lệ và orientation. Không resize mọi hóa đơn dài
  xuống 1920px hoặc giảm chất lượng vô hạn chỉ để đạt dung lượng. Cho xem ảnh đầu ra,
  giữ ảnh gốc trong phiên và cho crop/chọn lại. Không upscale ảnh nhỏ.
- Sau khi thực sự nén/resize, bắt buộc toast: “Ảnh đã được nén từ … xuống …. Chất
  lượng có thể giảm; vui lòng kiểm tra chữ và số tiền.” Không báo “giữ 80% chất lượng”
  chỉ vì encoder dùng quality=0.8. Nếu nén lỗi thì báo lỗi, không báo đã nén thành công.
- Web JavaScript ưu tiên browser-image-compression, worker khi được hỗ trợ, có
  progress/cancel; Flutter dùng adapter phù hợp nền tảng. Module nén frontend mới
  là yêu cầu handoff, chưa được cài thêm vào Flutter trong đợt sửa backend này.
- Backend hiện nhận JPEG/PNG, MIME phải khớp nội dung. Không gửi WebP/HEIC trực tiếp;
  convert sang định dạng hỗ trợ trước gửi. Base64 thuần, không có data-URL prefix.
- Server kiểm tra riêng: mặc định **4 MiB decoded bytes**, **24 triệu pixel**,
  cấu hình `budgetbuddy.ai.image-max-bytes`/`image-max-pixels` (env tương ứng
  `BUDGETBUDDY_AI_IMAGE_MAX_BYTES`/`BUDGETBUDDY_AI_IMAGE_MAX_PIXELS`). Đây là ceiling
  bảo vệ ban đầu, chưa được chứng minh tối ưu bằng benchmark AI. Không coi threshold
  frontend 1 MiB là hard limit backend. Reverse proxy cần body limit phù hợp Base64
  tăng khoảng 1/3 cộng JSON; không chỉ cấu hình multipart cho API JSON này.
- Test threshold 1 MiB−1/đúng/+1; ảnh chữ nhỏ/hóa đơn dài/ảnh xoay; hủy/nén lỗi/vẫn
  quá lớn; toast chỉ sau thành công. Đo độ chính xác tiền và latency trước/sau nén
  bằng provider thật trước khi chốt cấu hình production.

Nguồn: `ai/AiBuddyController.java`, `ai/AiBuddyService.java`, `ai/AgentToolExecutor.java`,
`transaction/ExpenseParserController.java`, `transaction/ExpenseParserService.java`.

## 7. Notification và thiết bị

- GET `/notifications`, `/notifications/unread-count`, `/notifications/{id}`;
  PATCH hoặc PUT `/{id}/read`, `/read-all` dưới `/notifications`.
  Read-all trả `updatedCount`. Đọc notification không phải xác nhận đã nhận tiền.
- POST `/push-subscriptions` gửi `token`, `deviceType`, `userAgent`; các alias legacy
  không cần dùng trong client mới. Token thuộc thiết bị/SDK, không phải access token.
  Xung đột token thuộc user khác phải xử lý 409, không yêu cầu backend ghi đè owner.
- Duy trì token hiện hành qua refresh và logout, kể cả cache ban đầu null nhưng SDK
  vừa resolve được token. DELETE thất bại không được làm mất token cần gửi logout.
- Notification trong DB được ghi cùng payment transaction; push delivery bất đồng
  bộ. Push thất bại/chậm không rollback payment, push trùng không được chạy lại payment.
  Dùng notification ID để chống hiển thị trùng; mở deep link thì fetch lại có xác thực.
- Khi mất quyền event, chuyển sang đường own-debt/receipt thích hợp hoặc báo không
  còn truy cập; không hiển thị toàn bộ dữ liệu nhóm từ payload push/cache cũ.
- Từ chối quyền notification vẫn cho dùng app. Không lưu/log registration token,
  ảnh hóa đơn, credential trong analytics hoặc error toast. Browser permission,
  service worker và live FCM cần test thiết bị riêng.

## 8. Đồng bộ cache và tiêu chí nghiệm thu frontend mới

| Sau thành công | Tải lại / invalidate |
|---|---|
| Tạo/sửa/xóa/attach/detach expense | Expense, splits, nợ, ví, summary, analytics, budget liên quan |
| Payment | Receipt, hai số dư có quyền đọc, dư nợ/lượt trả, proposals, notifications |
| Offset resolve | Proposal, nợ, eligibility; không tự thay số dư ví |
| Limit/member/owner thay đổi | Budget, limits, members, quyền nút; không tự suy ra đã hết nợ |
| Profile/logout/closure | Profile/preferences hoặc toàn bộ cache account tùy hành động |

Nếu write đã thành công nhưng refresh lỗi, hiển thị “Đã lưu; chưa tải được dữ liệu mới”;
không retry write để chữa GET lỗi. Đừng để response GET cũ ghi đè state sau mutation.

Tiêu chí bắt buộc ngoài financial tests đã ghi ở tài liệu chuyên biệt:

1. Session login/register có CSRF; reload, hết phiên, Bearer sai kèm cookie hợp lệ,
   CORS đúng deployment; response cũ sau đổi account không rò dữ liệu.
2. 204 không crash JSON parser; field error, non-JSON error và network timeout có UX đúng.
3. Personal limits null/[]/replacement; bỏ chọn category/member không còn ID thừa;
   group bulk có partial failure phải báo đúng từng mục.
4. Category rename giữ isActive; dữ liệu hệ thống read-only; lỗi FK không hiện SQL.
5. AI unrelated text, ảnh không có hóa đơn, provider lỗi, payload/action lạ,
   success:false và mất response khi execute đều không tự tạo/nhân đôi chi tiêu.
6. Sau write, số liệu được refresh; refresh lỗi không gửi lại write. Empty chart
   khác load failure; date gần ranh tháng không đổi ngày do timezone ngoài ý muốn.
7. Notification duplicate/deep link sau rời nhóm, token refresh/logout/đổi account,
   permission denied, manual browser nhiều tab và thiết bị thật.

Các thay đổi DTO/status/enum sau này phải cập nhật contract, adapter và test cùng
lượt. OpenAPI hỗ trợ khám phá field/path nhưng comment cũ không thay thế service
behavior; chưa có API versioning hay generated client được nghiệm thu trong review này.


## Parser and plan recovery revision 2026-11-29

- SAVE_PLAN title validation and retained SUCCEEDED journals follow
  [daily plan contract](DAILY-PLAN-FRONTEND-CONTRACT.md#recovery-revision-2026-11-29).
  A completed journal is not deleted immediately after success.
- Image validation checks JPEG/PNG decoding after byte/pixel limits. Decode failure
  returns 400 INVALID_IMAGE before provider calls; a decoded image with no readable
  expense returns 422 NO_EXPENSE.
- When real text AI is configured with credentials, text and image use the same
  whole-array output validation: positive JSON integer amounts within signed long,
  nonblank textual titles, no trailing JSON. One invalid item rejects the whole
  output; valid items are never returned as a partial extraction.
- Real text provider invalid output/failure does not fall back to regex. Retryable
  failures try the configured model list, then return INVALID_MODEL_OUTPUT (502),
  AI_TIMEOUT (504) or AI_UNAVAILABLE (503); NO_EXPENSE/AI_BLOCKED (422) stop fallback.
  These responses use `{status, code, message, retryable}`. Frontends must handle
  them for `/expenses/parse` as well as `/expenses/parse-image`.
- Offline/simulated or unconfigured text parsing retains the existing rule-based
  parser. It produces drafts requiring review; this revision does not establish
  accuracy for ambiguous natural-language amounts.
- Existing >1 MiB frontend compression/toast requirements remain unchanged.


## Exact VND inputs and session decision ? 2026-11-29

- Cookie sessions remain valid after a password change by explicit product decision;
  users are not forced to log in again. Bearer token revocation remains as implemented.
- Typed HTTP Long/long inputs use strict integer deserialization globally. Monetary
  JSON strings, fractional/exponent tokens (including 40000.0), and long overflow
  return 400; no rounding or truncation. Map-based AI actions and JsonNode tool calls
  must validate separately; all write-tool money fields now do so before proposals
  and before auto-write. Positive/zero rules remain endpoint-specific.
- Frontend manual VND fields accept plain digits with surrounding whitespace only,
  no signs, grouping punctuation, decimals, suffixes or arbitrary stripped characters.
  Invalid input must not become zero/default or a different amount. Offline natural
  language parsing separately supports correctly grouped thousands and budget
  shorthand only when the final VND value is integral (40.5k = 40500).
- Frontend monetary JSON adapters reject non-integer/negative/out-of-safe-range money
  rather than calling toInt. JS-safe frontend range is 0..9007199254740991; backend
  signed-long limits remain unchanged. Out-of-range responses must show a data error,
  never silently round. Read-only chart axis/ID conversions are not monetary inputs.
- AI transfer_wallet is currently incomplete in proposal mode: TRANSFER_WALLET is
  emitted but execute-action has no matching handler. Do not advertise this as an
  operational confirmed action or enable auto-write as a workaround. See transfer
  review in MONEY-AND-TRANSFER-REVIEW-2026-11-29.md.


## GroupBudget metadata - GB-01 (implementation candidate, not accepted)

Canonical resource `/api/group-budgets`; integer group IDs differ from Event IDs.
List defaults to `kind=STANDALONE`; alternatives EVENT_LINKED and ALL. Active membership only.
POST requires name (trimmed 1..255), tag FAMILY/FRIENDS/WORK/TRAVEL/CELEBRATION/OTHER, optional totalLimit (null or positive whole VND). Server assigns owner; no Event dates or client ownerId.
GET/PATCH /{id}; PUT /{id}/budget requires totalLimit (null explicitly selects tracking-only).
Members GET/POST /{id}/members (userId and/or email must agree), DELETE /{id}/members/{uid}, POST /{id}/leave, POST /{id}/transfer-ownership {userId}. OWNER manages; MEMBER reads/leaves; OWNER transfers before leaving. Rejoin reuses membership row.
Category limits GET /{id}/budget/categories and PUT/DELETE /{id}/budget/categories/{cid}; PUT requires positive integer limit. Standalone limits are configuration only until GB-04.
DELETE /{id} archives standalone metadata. Linked group returns 409 EVENT_ARCHIVE_REQUIRED.
GroupDto: id,name,tag,ownerId,totalLimit,eventId (nullable),kind,actorRole,createdAt,updatedAt. Preserve separate ID/cache namespaces. Event/group names independent after initialization.
Creation is not idempotent: prevent duplicate submit and reconcile ambiguous POST outcome; no automatic retry. Per-member/per-category requests have independent outcomes; refresh after mutation.
Standalone financial operations are unavailable in GB-01. Any groupBudgetId in transaction JSON is rejected (including null); never retry by dropping it and silently creating a personal expense. No standalone debt/payment/allocation API is promised.
This contract section awaits GB-01 runtime acceptance; see GB-01 execution report for gaps.


### Membership ownership JSON (GB-01 acceptance addition)

GroupBudget and Event/Trip member list/add responses expose role plus booleans owner (legacy) and isOwner (additive alias). Both flags are derived from role == OWNER and always equal. Neither flag is independently persisted or writable authority. Ownership transfer atomically updates membership roles and group.ownerId (and linked Event ownership); refresh membership/group responses after transfer. Former owner serializes MEMBER/false/false; successor OWNER/true/true. Existing consumers of owner remain compatible; consumers of isOwner receive an explicit field. Creation GroupDto itself retains ownerId/actorRole; these membership aliases do not change its shape.


### GB-01.1 error contract

Group member add by ID/email: unavailable or nonexistent account returns 404 MEMBER_NOT_FOUND with the same message for closed and nonexistent accounts; blank/malformed email or conflicting ID/email returns 400. Legacy /events and /trips errors retain existing behavior.
Transaction POST/PUT with explicit groupBudgetId (integer or null) returns 409 GROUP_FINANCE_NOT_ENABLED during GB-01. Omitting groupBudgetId retains personal/Event behavior. Malformed JSON remains 400. A rejected scope never creates/updates transactions or changes wallets; do not retry by dropping the scope. Envelope for recognized phase restriction: {status:409,code:"GROUP_FINANCE_NOT_ENABLED",message:"Standalone group finance is not enabled"}.


## GB-02 transaction scope (supersedes GB-01 blanket restriction)

Transaction responses (entity and TransactionDto) include nullable groupBudgetId. Group IDs and Event/Trip IDs remain distinct.
Create: omitted/both-null scope is personal. Legacy tripId-only derives groupBudgetId; Event-linked groupBudgetId-only derives tripId. Both nonnull must identify the same association. Explicit null for one with nonnull other is 400 INVALID_SCOPE.
Update: omit both fields to retain association; explicitly null one field with other omitted (or both null) detaches to personal. A nonnull field derives its mirror; conflicting dual IDs reject 400 INVALID_SCOPE. Server retains required valid tripId for every Event group. Scope-only changes do not change wallet balances and retire old allocations without rewriting their historical Trip.
Standalone nonnull groupBudgetId is still 409 GROUP_FINANCE_NOT_ENABLED; explicit groupBudgetId:null now has personal/detach semantics, rather than the GB-01 blanket 409. Archived scopes reject writes. Paid/offset/settled expenses remain immutable. Do not drop a rejected scope to retry as personal.
Existing Event aliases preserve ID semantics. GET /group-budgets/{gid}/transactions returns authorized whole-group expenses for Event-linked groups; POST/DELETE /group-budgets/{gid}/transactions/{tid} attach/detach through shared Event financial logic. Standalone variants remain unavailable. Expense global DELETE is soft deletion; group DELETE on a transaction is detach only.
No new create idempotency guarantee. Refresh affected expenses, summaries and debts after accepted association changes. groupBudgetId and tripId inputs must follow the same displayed confirmation; no client-side conversion of one ID namespace into the other.


### GB-02.1 - attach/detach and group expense responses

- POST `/api/events/{eventId}/transactions/{transactionId}`, the `/api/trips` alias, and POST `/api/group-budgets/{groupId}/transactions/{transactionId}` attach an owned expense. A same-scope attach is a no-op after backend locking and authorization, including paid expenses: it does not reset manual allocations, create splits, alter obligations, or enqueue alerts. It is not a general idempotency guarantee for expense creation. Use the explicit transaction update/split inputs to edit allocation.
- Route-specific DELETE detaches only from the source identified by the route. If the expense has moved, HTTP 409 `FINANCIAL_SCOPE_CHANGED` requires reloading expense and group data. Never retry automatically against a different group. Generic PUT with explicit null scope keeps its documented detach meaning.
- Group transaction GET/list and POST/attach responses use the existing `TransactionDto`, matching Event routes. `groupBudgetId` and `tripId` are separate ID namespaces; splitMode, participantUserIds and splitAmounts are mutation inputs and are absent from these responses.
- Standalone group financial GET/POST/DELETE remains HTTP 409 `GROUP_FINANCE_NOT_ENABLED`. Archived group routes return 404; group access requires active membership. A departure during a list request may yield an empty list after the prior access check; the final query never authorizes using a cached active flag.
- On successful actual attach/detach, reload affected old/new expense lists, summaries, allocations and debts. Association-only changes do not move wallet money. Permission or stale-source failures must preserve existing state; display the returned error and reload before another user decision.


## GB-03 canonical financial scope (implementation candidate, public capability OFF)

- GroupBudget is the scope for allocations, debts and offsets. `DebtBalance` and offset `Proposal` add required integer `groupBudgetId`; `eventId` is nullable for standalone groups. Event-linked values remain real Event IDs. Never substitute a group ID for an Event ID. Existing payment request bodies, keys, fingerprints, receipt and destination shapes are unchanged.
- Canonical routes: GET `/api/group-budgets/{group}/debts`, `/summary`, `/members/summary`, `/transactions/{transaction}/splits`; GET/POST `/debt-offset-proposals` and GET `/debt-offset-proposals/preview?counterpartyUserId=...`. POST proposal reuses `{counterpartyUserId,idempotencyKey,expectedPlan}`. Global proposal resolve, debt payment, receiving-wallet and receipt APIs are unchanged.
- Summary includes `groupBudgetId,totalLimit,totalSpent,remainingBudget,activeMemberCount,totalOutstandingDebt,unallocatedAmount`; tracking-only limit/remaining are null. Payments and offsets reduce outstanding debt, never spending. Member summary retains paid/share/net/contribution counts plus outstanding payable/receivable and active state. Do not use netBalance for settlement/archive eligibility.
- Broad reads require active membership. Former members use group debts (only own obligations), `/debts/mine`, receipt history and own-party proposals. Cached membership never authorizes later debts. Metadata/expense views for archived groups remain unavailable; authorized settlement/replay/history stays available.
- Same-scope attach remains a no-op under authorization/locks. Group attach/detach uses the same transaction writer; stale route source returns 409 `FINANCIAL_SCOPE_CHANGED`. Scope-only moves do not change wallet balances; old splits retire with their original group/Event. Explicit allocation edits are separate actions.
- Public `budgetbuddy.groups.standalone-financial-enabled` defaults false; only isolated acceptance tests enable it. No frontend public activation is authorized. When disabled, new standalone expense mutations return 409 `GROUP_FINANCE_NOT_ENABLED`; existing debt/receipt settlement and history remain available. Authorized existing standalone expense lists remain readable; empty metadata-only standalone expense lists still return the phase capability error.
- Standalone archive rejects any remaining obligations, including reciprocal net-zero debts. Linked groups return 409 `EVENT_ARCHIVE_REQUIRED` for direct group archive; archive the Event instead. Archive retains rows and atomically makes pending proposals STALE with notifications. No wallet transfer occurs during archive. Repeat successful standalone archive has no duplicate effects.
- Reject fractional VND (including 40000.9). A third successful payment must clear remaining debt. On 409 reload the debt/destination/consent and ask the user to review. Retry uncertain payment/proposal submissions with exactly the original key/body; do not change fingerprints or silently reallocate consent.
- After financial success refresh affected expenses, split/contribution summaries, debts, proposals, both actor-visible wallet data and notifications. No foreign wallet balance is returned. Group error responses use status/code/message; pre-controller auth errors retain existing compatibility shape.


GB-03.1 clarification: broad group summary/member-summary/split reads return 404 GROUP_NOT_FOUND for missing or archived groups and 403 GROUP_ACCESS_DENIED for unauthorized readers of active groups. Historical payers and active-allocation participants remain in member summaries even without a membership row, with active=false; this grants no broad-read permission. Deleted expenses and retired allocations are excluded. Historical own-debt/receipt/proposal recovery rules remain unchanged.

GB-04 clarification (group alerts, no new endpoint): group budget alert notifications (`GROUP_OVERRUN`, `GROUP_CATEGORY_OVERRUN`) now also cover standalone groups and use the same scope keys and notification contract as Event alerts. Spending is the lifetime total of live (non-deleted) expenses of the group across all dates; payments, offsets and archive never change it. A null total limit is tracking-only (no total alert; category limits may still alert); there is no monthly reset or forecast for standalone groups. Equality with the limit is a breach; one notification per active member per breach episode; recovery is silent. Event alerts keep the Trip name in the title, standalone alerts use the group name. Archived groups produce no new alerts; earlier notifications remain readable. Standalone finance stays disabled unless the test-only capability is enabled; alert delivery for standalone groups is therefore not publicly reachable yet.

GB-05S.1 authentication/CSRF contract (corrects the earlier GB-05S paragraph; no new endpoint):
- Cookie-authenticated unsafe requests need `X-XSRF-TOKEN` from `GET /api/auth/csrf`, bound to the `SESSION` cookie of that request. Clients without a browser cookie jar must keep the cookie and token together.
- `POST /api/auth/login` and `POST /api/auth/register` are public but **still require the CSRF token, even when an `Authorization` header is present**; an arbitrary bearer on these endpoints gives no exemption.
- The validated-bearer exemption applies to protected routes: a request authenticated by a bearer token that the server validated is exempt. An invalid or non-bearer `Authorization` header authenticates nobody (401) and never becomes cookie authentication.
- Login/register rotate the session ID (`changeSessionId`). The current implementation does **not** guarantee that the CSRF token is invalidated or rotated (a token fetched before registration was observed to remain valid with the renewed cookie), so clients must not rely on either behavior: after any authentication or session change, refetch `/api/auth/csrf` and associate the current token with the current `SESSION` cookie.
- Handle 401 (re-authenticate) and a CSRF 403 (refetch token, then retry only an explicitly safe operation) separately; never replay a financial request with a new idempotency key after recovery.
- In the release profile the web origin must be one of the explicit HTTPS origins (no wildcard, loopback, credentials, path, query or fragment) in `BUDGETBUDDY_ALLOWED_ORIGINS`; session cookies are `Secure`, `HttpOnly`, `SameSite=Lax`; OpenAPI/Swagger are disabled. `SameSite=Lax` can withhold cookies on cross-site requests even when CORS allows the origin, so the deployment topology needs browser verification.


## Final MVP delivery addendum (2026-12-02) — statistics, activation, member import

Approved decisions: **D1-A** (Personal Budget keeps *gross recorded expense* accounting; no allocated-share budget accounting) and **D2-A** (Wallet Movement History is deferred to Future Development and has no table, recorder, endpoint or UI in this MVP). Everything below reuses the existing financial engine.

### `GET /api/finance/statistics?year=YYYY&month=M` (new)

Authenticated actor only (no `userId` parameter; a supplied `userId` is ignored). `year` and `month` are optional **together**: both omitted → the current month in `Asia/Ho_Chi_Minh`; only one supplied, `month` outside 1..12 or `year` outside 2000..2100 → `400`. All money values are whole-VND JSON integers (never strings or decimals); counts are integers. `asOf` is an offset-bearing ISO-8601 timestamp (`+07:00`). Read in one `REPEATABLE_READ` read-only transaction.

```json
{
  "period": {"year": 2026, "month": 12, "startDate": "2026-12-01", "endDateExclusive": "2027-01-01", "timezone": "Asia/Ho_Chi_Minh"},
  "currency": "VND",
  "asOf": "2026-12-02T10:15:30.123456+07:00",
  "recordedExpenses": {"gross": 500000, "transactionCount": 1},
  "outstanding": {
    "receivables": 400000, "payables": 0, "receivableCount": 2, "payableCount": 0,
    "counterparties": [
      {"userId": 12, "name": "Member B", "receivable": 250000, "payable": 0, "debtCount": 1},
      {"userId": 13, "name": "Member C", "receivable": 150000, "payable": 0, "debtCount": 1}
    ]
  },
  "debtRepayments": {"received": 0, "sent": 0, "receivedCount": 0, "sentCount": 0}
}
```

| Field | Meaning / source | Boundary |
|---|---|---|
| `recordedExpenses.gross`, `transactionCount` | Live (non-deleted) expenses recorded by the actor with expense `date` in the half-open local month. **Same repository aggregate as `/transactions/summary` and personal budget utilization** (D1-A). A group expense paid by the actor counts in full (500000 even if the actor's own share is 100000). | Not a wallet-debit/cash-flow claim; wallet-less expenses are included as recorded expenses and imply no wallet movement. Repayments never change it. |
| `outstanding.receivables` / `payables` | Sum of positive `remaining_amount` in `group_debt_balances` where the actor is creditor / debtor. | **Current snapshot**, independent of the selected period, current membership or archive state; not netted. Settled obligations (remaining 0) are absent but remain in history (`/debts/mine`, receipts). Partial repayment leaves the remainder. |
| `outstanding.counterparties[]` | Per other user, aggregated over all groups: `receivable` (they owe the actor), `payable` (the actor owes them), `debtCount`. Rows with both 0 are omitted. `name` is `null` for a closed account. | Detail/settlement uses the existing `/debts/mine` and payment APIs. |
| `debtRepayments.received` / `sent` (+counts) | Confirmed `DEBT_PAYMENT` receipts where the actor is recipient / sender and the UTC creation time maps into the Asia/Ho_Chi_Minh calendar month, computed over **all** receipts (not the 100-row `recentReceipts` list). | Money movements only — **not income, not expenses**. `DIRECT_TRANSFER` receipts are excluded. Same-key replay is one receipt, counted once. |

Semantics the client must keep: repayments received are not ordinary income; repayments sent are not new expenses and do not reduce gross recorded expense or budget utilization; outstanding amounts are today's snapshot even when an older period is selected; do not present `gross` as complete actual wallet cash flow. There are no wallet-movement, allocated-share or cash-coverage fields.

### Standalone finance activation (runtime option)

`budgetbuddy.groups.standalone-financial-enabled` still defaults **false** (public activation is separate from integration validation and owner acceptance). It is set through `BUDGETBUDDY_GROUPS_STANDALONE_FINANCIAL_ENABLED` (see `backend/.env.example`). Isolated runtime: `BBIT_STANDALONE_FINANCE=true bash scripts/compose-smoke/runtime.sh up <run-id>`; the effective value is written to `backend/target/bbit-runs/<id>/runtime.txt` (`standalone_finance=`) and printed by `status`. Default (unset) = false, so old smoke expectations hold. OFF mode still rejects new standalone expense writes with `409 GROUP_FINANCE_NOT_ENABLED` and keeps existing-debt settlement/replay readable.

### Member import (no new endpoint)

Existing APIs are sufficient (verified against source, no deficiency found): `GET /api/group-budgets?kind=ALL` (active, unarchived memberships), `GET /api/group-budgets/{id}/members` (requires active membership; rows carry `userId,name,email,role,owner/isOwner,joinedAt` for standalone and Event-linked groups alike), then `POST /api/group-budgets/{target}/members` with `{"userId":N}` (or `/api/trips/{eventId}/members`) once per selected user. Added users are always `MEMBER`; `409` "Already a member", `404 MEMBER_NOT_FOUND`, `403` for non-owner actors and closed accounts are reported per user. Each POST is independent: **no bulk atomicity, no idempotent Event creation** — clients create the Event first, then add members and report partial success; refetch target members before retrying unresolved users. Roles, expenses, limits, allocations and debts of source groups are never copied and later membership changes never synchronize.

### Nullable Event ID / canonical group ID check

`DebtBalance` (`/debts/mine`, `/group-budgets/{id}/debts`): `groupBudgetId` always present, `eventId` nullable (null for standalone). Offset proposals: same. Group DTO: `eventId` null + `kind=STANDALONE`. Receipts (`/wallet-transfers/*`) carry `debtId` but no group/Event id; resolve the group through the debt. `TransactionDto` exposes `groupBudgetId` with `tripId` as the Event mirror (null for standalone).

### User-facing system text (Vietnamese)

Payment, debt-offset and group-archive notifications are created in Vietnamese (`PAYMENT_SENT` "Đã chuyển tiền", `PAYMENT_RECEIVED` "Đã nhận tiền", `OFFSET_*` titled "Bù trừ công nợ"). `notification_type`, target ids (`payment_id`, `offset_proposal_id`), dedupe `financial_event_key` and amounts are unchanged; notifications created earlier stay as stored (English history is not rewritten). Alert titles/messages were already Vietnamese. System category names corrupted by migration V8 are repaired by migration **V19** (IDs preserved; user-created categories untouched).

### Release configuration checklist (no deployment performed)

Effective Spring profiles `postgres,release`; Hibernate DDL none and Flyway on (V1..V19); H2 console, Swagger/OpenAPI off; Secure/HttpOnly/SameSite=Lax cookies; explicit HTTPS-only `BUDGETBUDDY_ALLOWED_ORIGINS` (no wildcard/loopback); real TLS/proxy termination with forwarded headers; non-demo database credentials and backups; declared `budgetbuddy.ai.mode` and push mode (`transport-mode=real` fails closed without FCM credentials); `.env` never committed; standalone finance flag set deliberately. TLS, provider and deployment verification are **not performed** until an environment is assigned.

## MVP-PRODUCT-HARDENING addendum (2026-12-02) — current-user avatar

Supersedes any earlier statement that `avatarUrl` can be set through `PUT /api/auth/me`. Schema: Flyway **V20** `user_avatar_asset` adds `users.avatar_public_id` (so the migration set is V1..V20; this overrides "V1..V19" in the release checklist above).

| Endpoint | Behaviour |
|---|---|
| `POST /api/auth/me/avatar` | `multipart/form-data`, one part `file` (JPEG, PNG or WebP). Authenticated (Bearer, or session cookie + `X-XSRF-TOKEN`). The user id comes from the authenticated principal, never from the request. Returns **200** with the same user object as `GET /api/auth/me`; `avatarUrl` is a Cloudinary **HTTPS** delivery URL (256x256 face-aware derivative, versioned: it changes on every replacement). The Cloudinary public id is never returned |
| `DELETE /api/auth/me/avatar` | **200** + user with `avatarUrl: null`. Idempotent; works even when Cloudinary is not configured |
| `PUT /api/auth/me`, `PUT /api/auth/users/{id}` | `avatarUrl` in the body is **ignored** (arbitrary URL text is never an avatar source); other fields behave as before |

Validation (real bytes, never extension or client MIME): magic bytes must be JPEG/PNG/WebP; a declared `Content-Type` may only be absent, `application/octet-stream` or the matching image type; bytes <= 5 MiB; decoded width and height <= 4096 px (dimensions read from the header before any decode); JPEG/PNG are decoded (subsampled) so truncated/malformed data is rejected; WebP is validated structurally (animated WebP rejected). A remote URL is not an accepted input.

Errors (`{timestamp,status,code,error,message}`): `400 INVALID_IMAGE`, `413 IMAGE_TOO_LARGE`, `401` (missing/invalid credentials; an invalid Bearer never falls back to a cookie identity), `403` (session cookie without valid CSRF token), `502 AVATAR_UPLOAD_FAILED` (Cloudinary rejected/failed; avatar unchanged), `503 AVATAR_STORAGE_NOT_CONFIGURED` (any `CLOUDINARY_*` variable blank/invalid; the rest of the API is unaffected), `500 AVATAR_PERSISTENCE_FAILED` (database write failed after the remote upload; the new asset is deleted best-effort and the avatar is unchanged).

Replacement order: validate -> upload new asset -> short DB transaction (user row locked) -> after commit delete the old asset, only if its stored public id is in the caller's own namespace `budgetbuddy/avatars/user-<id>-`. A failed upload or failed persistence never replaces the current avatar; a failed delete of the old asset leaves an orphan (logged, not an error). Account closure best-effort deletes the user's asset. Server configuration: `CLOUDINARY_CLOUD_NAME`, `CLOUDINARY_API_KEY`, `CLOUDINARY_API_SECRET` (secrets, server only), multipart limit 5 MB file / 6 MB request.


## MVP-PRODUCT-HARDENING addendum (2026-12-02) — security configuration, error statuses, OpenAPI, notifications

### Authentication, CSRF and session behaviour (verified live; evidence `docs/evidence/MVP-HARDENING/bea_security_checks.py`)

- `GET /api/auth/csrf` (public) → `{token, headerName:"X-XSRF-TOKEN"}`, bound to the `SESSION` cookie (`HttpOnly; SameSite=Lax; Path=/`, plus `Secure` under `release`).
- Every non-safe request authenticated by **cookie** needs `X-XSRF-TOKEN`, including `login`, `register`, `logout` and multipart uploads; missing/wrong → **403**, no effect. A valid **Bearer** is exempt. An invalid/empty/expired/revoked Bearer (or a non-Bearer `Authorization` scheme) → **401**, never a fallback to the cookie session; when both valid credentials are sent the Bearer identity wins.
- Login/register rotate the session id (the CSRF token value stays stable inside the session; refetch it after login/register/logout). Logout invalidates the session and revokes the Bearer issued with it. Session idle timeout 15 min (→ 401, re-login recovers); Bearer lifetime 12 h.
- Preserved: payment idempotency keys, unknown-write handling, no automatic replay of uncertain financial writes by the client.

| Environment | Profile / settings |
|---|---|
| Development | `postgres`; plain HTTP; CORS patterns `http://localhost:*`, `http://127.0.0.1:*` with credentials; Swagger/OpenAPI public |
| Isolated integration (`scripts/compose-smoke/runtime.sh`) | as development, simulated AI/push, loopback-only port; `BBIT_ALLOWED_ORIGINS` only applies under `release` |
| Production | `postgres,release`; HTTPS; `BUDGETBUDDY_ALLOWED_ORIGINS` = explicit https origins (no wildcard/localhost/path); Secure cookies; Swagger/OpenAPI disabled; `ddl-auto=none` + Flyway. `ReleaseConfigurationGuard` refuses startup otherwise |

**Preferred deployment is same-origin** (one https origin serving the Flutter Web build at `/` and the API at `/api`): cookies are first-party and CORS is effectively unused. Cross-origin web works only with the explicit https origin; mobile uses Bearer. Never disable CSRF globally or open CORS wider to make a client work. Documentation used: Spring Security 6.3 / Spring Boot 3.3.5 (`HttpSessionCsrfTokenRepository`, `CsrfTokenRequestAttributeHandler`, `CorsConfigurationSource`).

### Error status mapping

Framework-detected client errors now keep their status instead of the former opaque 500: unsupported media type **415**, wrong method **405**, missing/ill-typed parameter **400**, unknown route **404**, oversized multipart upload **413** (the 415/405/400/404 cases were verified live; the 413 mapping is in code and, on the only multipart route, in `AvatarExceptionAdvice`). Body shape unchanged: `{timestamp,status,error,message,code?}`. Unexpected exceptions remain an opaque 500 (and are logged server-side). Avatar-route multipart errors keep `INVALID_IMAGE` / `IMAGE_TOO_LARGE` (see the avatar addendum).

### OpenAPI / Swagger

Generated from the running application (springdoc 2.6, OpenAPI 3.0.1): `GET /v3/api-docs`, `GET /v3/api-docs.yaml`, `GET /swagger-ui.html` in development/test; disabled under `release`. Documents Bearer, cookie and CSRF schemes, whole-VND integer fields, status codes, idempotency, the Event/GroupBudget distinction and the multipart avatar upload. Checked-in export: `docs/api/openapi.json|yaml`; procedure and CI check in `docs/HARDENING_SHARED_INTERFACE.md` section 3.

### Notifications

Inbox rows (`/api/notifications`) are persisted by alert/payment/offset flows independently of device delivery; `status` is the push-delivery state, `readAt`/`isRead` the inbox state. Targets: `budgetId`/`groupBudgetId`/`categoryId`/`paymentId`/`offsetProposalId`; the FCM data payload now also carries `paymentId` and `offsetProposalId`. A closed/archived group target answers `404 GROUP_NOT_FOUND` on `GET /group-budgets/{id}` (clients show it as closed). Push error semantics are unchanged (UNREGISTERED prunes; INVALID_ARGUMENT / SENDER_ID_MISMATCH / THIRD_PARTY_AUTH_ERROR fail without pruning; UNAVAILABLE / INTERNAL / QUOTA_EXCEEDED retry with bounded backoff and keep the subscription).

**Real push setup (configuration only — real delivery is NOT verified; it needs credentials and a device):** set `BUDGETBUDDY_PUSH_TRANSPORT_MODE=real`, supply a Firebase service account via `BUDGETBUDDY_PUSH_FCM_CREDENTIALS_PATH` (file outside the repository) or `BUDGETBUDDY_PUSH_FCM_CREDENTIALS_JSON` (JSON/Base64) or `GOOGLE_APPLICATION_CREDENTIALS`, optionally `BUDGETBUDDY_PUSH_FCM_PROJECT_ID`, keep `BUDGETBUDDY_PUSH_WORKER_ENABLED=true`; the clients need their Firebase `--dart-define`s (`FIREBASE_API_KEY`, `FIREBASE_PROJECT_ID`, `FIREBASE_MESSAGING_SENDER_ID`, `FIREBASE_APP_ID`). In `real` mode missing/invalid credentials make startup fail with `IllegalStateException` (no silent simulation); `simulated` needs no credentials or network. Never log or commit credentials or device tokens.

## PRODUCT-FINAL-CLOSURE addendum (2026-12-02) — native authentication storage and mobile API configuration

- **Native Bearer token storage.** The Bearer token returned by `POST /api/auth/login|register` is persisted on Android/iOS only in platform secure storage (`flutter_secure_storage`: Android Keystore / iOS Keychain). The wire contract is unchanged (still `Authorization: Bearer`, CSRF-exempt; no refresh token, no backend change). Flutter Web never persists a token: it relies on the HttpOnly `SESSION` cookie plus `X-XSRF-TOKEN`. A previously stored plaintext token is deleted, never migrated (one re-login). A storage failure never falls back to plaintext. Details: `docs/HARDENING_SHARED_INTERFACE.md` section 7.1.
- **Mobile API configuration.** The API origin is a build-time define (`--dart-define=API_BASE_URL=...`). A distributable (release-mode) native build must define an `https://` URL; otherwise the app refuses to run (no request is made). Debug/profile builds may use `http://10.0.2.2:<port>/api` (emulator) or `adb reverse` plus `http://127.0.0.1:<port>/api`; cleartext is permitted only in the debug/profile Android configuration for those loopback hosts.
