# Hợp đồng tích hợp frontend: hành động tài chính

Tài liệu cho frontend mới, cập nhật 2026-11-29. URL bên dưới tính từ `/api`.
Phân biệt chức năng backend đã có với yêu cầu giao diện cần xây dựng.

Đọc trước [contract chung frontend–backend](FRONTEND-BACKEND-CONTRACT.md) cho
session/CSRF, lỗi HTTP, ngân sách, category/template, AI, notification và cache.
[Review source ngày 2026-11-28](FRONTEND-BACKEND-CONTRACT-REVIEW.md) ghi các giới hạn
còn lại; yêu cầu frontend bên dưới không có nghĩa UI hiện tại đã thực hiện đầy đủ.

## Nguyên tắc chung

- Actor lấy từ bearer/session đã xác thực. Không dùng userId trong form để cấp quyền.
- Dùng ID thật từ API. Danh sách có nhiều lựa chọn phải giữ ID, không suy ra từ tên,
  index, tên ví hoặc tên thành viên. Xóa lựa chọn không còn hợp lệ sau khi tải lại.
- Tiền mới dùng VND nguyên dương; không gửi chuỗi tiền đã format hoặc số thập phân.
  Các phần chia có thể bằng 0; tổng phần chia phải đúng bằng tiền giao dịch.
- Backend kiểm tra quyền, trạng thái tài nguyên và số dư. Việc frontend ẩn nút chỉ
  phục vụ trải nghiệm; không thay thế kiểm tra backend.
- Không thông báo thành công trước khi có kết quả xác định. 400: input sai;
  401: cần xác thực; 403: thiếu quyền/tài khoản không hoạt động; 404: không thấy tài
  nguyên; 409: dữ liệu/phiên bản/quy tắc xung đột, cần tải lại và cho người dùng xem lại.
- Timeout/mất kết nối không chứng minh server chưa commit. Toast phải nói chưa xác
  định kết quả; không tự tạo một hành động mới để thay thế request đó.

## Idempotency: phạm vi hiện có

| Hành động | Cơ chế hiện có | Frontend phải làm |
|---|---|---|
| Chuyển tiền giữa hai người / trả một khoản nợ | JSON `idempotencyKey`, unique theo sender và key, fingerprint payload | Một UUID cho một thao tác; mọi retry giữ nguyên key và toàn bộ payload |
| Tạo đề xuất bù trừ | JSON `idempotencyKey`, đối chiếu event/counterparty/phương án đã lưu | Giữ nguyên expectedPlan và key khi retry |
| Accept/reject/cancel proposal | Proposal ID + action, terminal state được kiểm tra | Retry cùng proposal/action; không tạo proposal thay thế để retry |
| SAVE_PLAN qua AI execute-action | Key theo actor, fingerprint, receipt và version | Đọc [daily plan contract](DAILY-PLAN-FRONTEND-CONTRACT.md); dialog thêm/thay thế, retry giữ nguyên request |
| Chuyển giữa các ví của cùng user | POST `/wallets/transfer`, JSON `idempotencyKey` hiện optional | Frontend bắt buộc gửi key; body có fromWalletId/toWalletId/amount. Response là WalletDto list, không phải member receipt; không dùng lookup của `/wallet-transfers` |
| Tạo/sửa chi tiêu, thêm member, tạo event, cập nhật limits, đóng tài khoản | Chưa có hợp đồng idempotency key chung cho các API này | Không tự retry POST tạo tài nguyên khi response mất; tải lại dữ liệu/hiển thị trạng thái chưa rõ |

UUID giúp xác suất trùng rất thấp; unique constraint ở DB bảo vệ trùng key. Cùng key
với payload khác trả 409. Không sinh key mới mỗi lần bấm retry; không dùng một key
cho mọi giao dịch của user. Sau thành công, biên nhận chỉ đọc; hành động mới có key mới.

Journal cần lưu trước khi gửi, mỗi bản ghi theo `actorId + idempotencyKey`, có loại
thao tác, URL, payload, nhãn nguồn/đích và thời điểm. Có thể thêm eventId để tổ chức,
nhưng không dùng một ô chung cho tất cả request trong event. Chỉ xóa đúng bản ghi
đã xác định kết quả; không xóa journal của tab khác. Frontend mới nên liệt kê các
yêu cầu chưa rõ kết quả; không dựa vào khóa nút trong một tab để ngăn mọi cạnh tranh.

## Công nợ cá nhân, kể cả đã rời nhóm

- `GET /debts/mine`: các nghĩa vụ actor là debtor hoặc creditor trên mọi event,
  gồm khoản đã tất toán; response dùng DebtBalance, có `id`, `eventId`, `transactionId`,
  `debtorUserId`, `creditorUserId`, `remainingAmount`, `paymentCount`, `version`...
- Không phụ thuộc danh sách event đang tham gia. Cần một đường “Công nợ của tôi”
  trong frontend mới; có thể lọc còn nợ/đã tất toán phía hiển thị.
- `GET /events/{eventId}/debts`: active member xem toàn event; former member chỉ
  thấy nghĩa vụ của mình. Không dùng summary nhóm để lấy nghĩa vụ của former member.
- `GET /wallet-transfers`: tối đa 100 biên nhận gần nhất của actor.
- `GET /debts/{id}/payments`: lịch sử trả nợ của hai bên giao dịch.
- Không dùng chuyển tự do để thay cho trả nợ: nó không giảm nghĩa vụ.

## Chuyển cho người khác và trả nợ

1. Tải các ví thật của actor, chọn một ví nguồn VND đang hoạt động. Không gửi số dư.
2. Chuyển tự do: tra email chính xác bằng
   `GET /wallet-transfers/recipient?email=...` (URL-encode email).
   Trả nợ: `GET /debts/{debtId}/receiving-wallet`.
3. Destination trả `userId`, `name`, `walletId`, `walletName`, `routingVersion`.
   Không tự chọn ví riêng của người nhận qua dữ liệu client.
4. Xác nhận số tiền, ví nguồn, người nhận và ví đích từ payload sẽ gửi.
5. POST `/wallet-transfers` hoặc `/debts/{id}/payments` với body:

```json
{
  "recipientUserId": 42,
  "fromWalletId": 7,
  "toWalletId": 19,
  "amount": 60000,
  "idempotencyKey": "uuid-for-this-operation",
  "expectedRoutingVersion": "copy-from-destination-response",
  "expectedDebtVersion": 3
}
```

ID/số phiên bản trong ví dụ chỉ minh họa, phải thay bằng dữ liệu API. Chuyển tự do
không cần expectedDebtVersion. Trả nợ lấy nó từ DebtBalance.version; creditor do
backend xác định. Mỗi khoản nợ tối đa 3 lần trả thành công; lần thứ ba phải trả hết
remainingAmount. Lỗi/retry không được tính thành lượt mới.

- Chưa gửi: đổi bất kỳ đầu vào nào thì hủy preview; xác nhận tiếp theo lấy dữ liệu mới.
- Đang gửi/chưa rõ kết quả: giữ nguyên payload và key; khóa chỉnh request này.
- Thành công: hiện receipt và tải lại số dư/dư nợ/lượt trả; không sửa receipt.
- UI hiện tại đã tự refresh dữ liệu màn thanh toán sau submit, resolve proposal,
  đổi receiving wallet và hủy expense. Nếu write thành công nhưng GET refresh lỗi,
  giữ thành công/receipt và chỉ cho tải lại dữ liệu; không POST lại để chữa GET lỗi.
  Số dư user nhận chỉ tải nếu actor có quyền; không yêu cầu API đọc mọi ví người khác.
- Thất bại xác định: toast nguyên nhân, cho sửa và xác nhận hành động mới.
- Mất response: có thể retry cùng key/payload. Có thể tra trước bằng
  `GET /wallet-transfers/by-request-key/{key}`. 404 chưa đủ kết luận request đầu
  không còn xử lý; không đổi key chỉ vì chưa tìm thấy receipt.
- Phục hồi journal: hiện rõ thông tin đã lưu; không gán ví mặc định hiện tại vào
  request cũ. Số dư hiện tại không phải số dư tại thời điểm gửi cũ.
- Nội dung xác nhận phải tách khỏi thông báo trạng thái. Xem lịch sử, tải lại hoặc
  đổi ví nhận không được thay thẻ xác nhận bằng một thông báo khác trong khi nút gửi
  vẫn dùng payload cũ. UI hiện tại giữ nhãn xác nhận riêng và báo lỗi bằng SnackBar.

## Chọn ví nhận cho khoản nợ

`PUT /debts/{id}/receiving-wallet` body `{walletId, expectedVersion}`. Chỉ creditor
được chọn ví thuộc mình; expectedVersion là phiên bản nghĩa vụ. `walletId: null`
là dùng default hiện tại. Lựa chọn này tăng phiên bản routing, không đổi phiên bản
nghĩa vụ. Sau thay đổi, người trả phải lấy Destination mới; kể cả X → Y → X.
Đổi ví nhận không làm proposal bù trừ STALE.

## Bù trừ và đồng thuận nhiều khoản nợ

1. Dùng eventId thực của khoản nợ; chọn counterparty là phía còn lại, không phải actor.
2. GET `/events/{eventId}/debt-offset-proposals/preview?counterpartyUserId=...`.
3. Hiển thị amount mỗi chiều và toàn bộ allocations: debtId, amount; giữ nguyên
   expectedVersion trong payload, không làm tròn, tự phân bổ lại hoặc đổi thứ tự.
4. POST `/events/{eventId}/debt-offset-proposals`:
   `{counterpartyUserId, idempotencyKey, expectedPlan: <nguyên response preview>}`.
5. Backend đối chiếu dưới khóa. 409 yêu cầu preview mới và đồng ý lại; không được
   âm thầm thay expectedPlan rồi gửi như thể user đã đồng ý.
6. GET `/events/{eventId}/debt-offset-proposals` lấy các proposal actor là một bên.
   Counterparty POST `/debt-offset-proposals/{id}/accept` hoặc `/reject`;
   proposer POST cùng đường dẫn `/cancel`. Không có owner override.

Phương án phân bổ bất biến sau tạo. Nghĩa vụ thay đổi có thể làm accept trả STALE.
Bù trừ không chuyển số dư ví, không tiêu thụ lượt trả tiền. Sau giải quyết phải tải
lại proposal và công nợ. Cần đường tiếp cận proposal cho former member trong frontend mới.

## Chi tiêu: lựa chọn nhiều thành viên và hủy

- Lấy categories, ví, event, thành viên từ API; category phải khả dụng cho actor,
  ví thuộc actor, event/participants hợp lệ theo quyền hiện tại.
- `participantUserIds` không rỗng, không null, không trùng; đều là active members.
- `splitMode: EQUAL`: không gửi manual amounts; backend chia dư VND xác định.
- `splitMode: MANUAL`: mỗi participant đúng một amount, không âm, tổng đúng amount
  giao dịch. Không để lựa chọn bị ẩn vẫn tồn tại trong map sau khi bỏ chọn member.
- Submit một giao dịch chứa cả phân bổ; không tạo các khoản nợ bằng nhiều request
  độc lập. Backend transaction bảo đảm việc tạo/cập nhật này là một đơn vị.
- DELETE `/transactions/{id}`: private owner hoặc active group OWNER theo scope.
  Xóa mềm, hoàn khoản đã trừ ví đúng một lần. Không được hủy sau payment/offset/legacy
  settlement. DELETE lặp có thể trả 404, không có nghĩa được hoàn thêm.
- Sau sửa/attach/detach/hủy: tải lại expense, splits, summary, số dư và dữ liệu biểu đồ.
- Bulk xóa/sửa nhiều giao dịch chưa có hợp đồng all-or-nothing; frontend mới không
  được mô tả nhiều request DELETE riêng như một transaction chung.

## Ngân sách, category limits, thành viên và vòng đời

- Category limits chọn theo categoryId thật, không trùng category, tiền nguyên hợp
  lệ. Phân biệt API thay toàn bộ danh sách với API sửa một category: kiểm tra DTO
  của endpoint đang dùng trước khi coi danh sách rỗng là “xóa hết”. Không giữ limit
  của category đã bỏ chọn. Personal budget hiện không enforce tổng category limits
  ≤ totalLimit; không trình bày điều đó như một bảo đảm backend đã có. Chi tiết
  null/[]/replacement và group update từng category nằm trong contract chung.
- Add member dùng userId/email thật; nếu gửi cả hai phải chỉ cùng một account.
  Không thêm account đã đóng. Chuyển owner chọn active member và xác nhận danh tính.
- Remove/leave không đồng nghĩa xóa lịch sử hoặc miễn nợ. Luôn giữ đường đến “nợ của tôi”.
- `GET /auth/users/{id}/closure-eligibility` chỉ là preflight; DELETE vẫn có thể 409
  do dữ liệu thay đổi. Chặn khi còn payable/receivable hoặc sở hữu nhóm/event active.
  Đóng thành công: logout và xóa cache hiển thị của account; lịch sử/số dư còn trong DB.
- DELETE event là archive, chặn khi còn nghĩa vụ; không xóa lịch sử đã tất toán.
- DELETE wallet là archive: số dư phải 0, không có active expense hoặc receiving route
  đang được dùng cho nợ chưa trả. Cần báo rõ lý do bị chặn.
- PUT thông tin ví không gửi `balance`; backend từ chối trường này. Số dư mở ví mới
  là luồng khác. Không dùng form đổi tên để điều chỉnh số dư tuyệt đối.
- Account đã đóng không được mutation. Các luồng expense sửa/xóa/attach/detach đã
  kiểm tra actor sau khi lấy khóa DB; không suy rộng bằng chứng này cho mọi module.
  Frontend phải xử lý request đã xác thực nhưng sau đó bị từ chối.

## Kiểm thử frontend mới cần giữ

- Đổi ví/email/amount sau preview; payload phải khớp thẻ xác nhận mới.
- Commit rồi mất response; retry cùng key trả cùng receipt, không đổi tiền lần hai.
- Rollback/chưa tới server; retry cùng key có thể thực hiện lần đầu nếu hợp lệ.
- Hai tab có hai request; mỗi journal tồn tại độc lập, xóa A không xóa B.
- Đổi account trong lúc loading/write; không hiện dữ liệu/receipt của account cũ.
- Member rời nhóm vẫn trả nghĩa vụ riêng, không thấy nghĩa vụ mới của người khác.
- Bù trừ tổng không đổi nhưng allocations đổi → 409 trước tạo; sau tạo đổi → STALE.
- Chọn/bỏ chọn nhiều thành viên/category: không gửi ID thừa, trùng hoặc không có DB.

## Bằng chứng chốt plan hiện tại

Các số dưới đây là bằng chứng lần chạy trước, được đọc lại khi review tài liệu;
không phải kết quả chạy lại toàn bộ test ngày cập nhật contract chung.

- Backend: 57 test PostgreSQL/HTTP pass trong `backend/plan-acceptance.log`.
  Có cả mutation trước closure và closure trước mutation; API công nợ riêng được
  kiểm tra bằng HTTP, gồm giả userId, thiếu credential, outsider và trả nợ sau rời nhóm.
- Lỗi notification gây rollback rồi retry cùng key được kiểm tra: chỉ một receipt,
  một lượt trả và đúng hai notification của payment thành công.
- Flutter: 144 test pass trong `frontend/plan-final-flutter.log`. Test hai màn hình
  sống đồng thời dùng chung storage/API chứng minh A/B có key riêng và xóa độc lập.
- Đây là kiểm thử tự động, không thay thế walkthrough nhiều tab trình duyệt hoặc
  thiết bị thật. Frontend mới vẫn cần chạy các tiêu chí trên khi tích hợp lại.


Plan recovery update: SAVE_PLAN retains a SUCCEEDED journal with receipt; do not
apply payment journal deletion rules to plans. See
[plan recovery contract](DAILY-PLAN-FRONTEND-CONTRACT.md#recovery-revision-2026-11-29).


## Transfer capabilities and exact amounts ? 2026-11-29

- Own-wallet transfer: `/wallets/transfer`, both wallets belong to actor. Flutter
  Wallets swap button has separate source/destination dropdowns. Its request key is
  currently retained only in repository memory on uncertain outcomes; it is not the
  durable per-request journal used by member payments.
- Member transfer: Wallets send icon opens PaymentPage. Actor chooses own source
  wallet and recipient email; recipient lookup supplies the receiving default wallet
  and routing token. Sender cannot override it with another recipient-owned wallet.
- Recipient chooses default wallet through their own wallet settings, independently
  of each direct transfer. There is no per-transfer recipient wallet-selection or
  acceptance workflow. Incoming transfer is atomic and requires no receiver confirmation.
- Debt payment additionally allows creditor to select an own receiving wallet per
  debt via PUT /debts/{id}/receiving-wallet. Current PaymentPage shares the own-wallet
  dropdown for source selection and creditor receiving selection; only creditor sees
  the update action. Sender must preview again after routing changes.
- Member payments atomically persist debit/credit, receipt, debt update (when debt
  payment) and notifications for both parties. Direct transfer does not settle a debt.
- All monetary JSON must be integer tokens; no numeric string or fractional VND.
  Frontend plain-digit input and exact monetary response rules follow the main
  FRONTEND-BACKEND-CONTRACT.md exact-VND revision.
- Existing UI/HTTP/PostgreSQL tests are not evidence of manual phone/browser acceptance.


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


## Final MVP delivery addendum (2026-12-02) — statistics and repayment semantics

- **D1-A (approved):** Personal Budget utilization stays on *gross recorded expense*. A pays a 500000 group expense split A 100000 / B 250000 / C 150000: A's recorded expense and budget spending are 500000; A has receivables 400000 (B 250000, C 150000); B and C each have a payable. Group spending is the recorded group expense.
- **Repayments:** a confirmed `DEBT_PAYMENT` reduces only the corresponding outstanding obligation (partial → remainder stays; full → disappears from outstanding lists but stays in receipt/debt history). A repayment received is not income; a repayment sent is not an expense; neither changes gross recorded expense, budget utilization or group spending. Direct transfers (`DIRECT_TRANSFER`) never settle a debt and are excluded from repayment statistics.
- **Statistics source:** `GET /api/finance/statistics` (see FE/BE contract addendum) returns period gross recorded expenses, the current receivable/payable snapshot with per-counterparty rows, and confirmed repayments received/sent for the Asia/Ho_Chi_Minh month, aggregated server-side from all receipts. After a successful payment the client must refetch statistics, `/debts/mine` and wallet data; it must not adjust totals locally. After an unknown write outcome, recover through the existing same-key receipt lookup before refreshing.
- **D2-A (approved):** Wallet Movement History / cash-flow reporting is **Future Development only**. There is no wallet-movement table, recorder, historical balance reconstruction or cash inflow/outflow field. Wallet-less expenses imply no wallet debit; do not label recorded expenses as actual cash flow.
- **Vietnamese notification text:** payment/offset/archive notifications are Vietnamese at creation; type, target id, dedupe key and amounts are stable routing/idempotency identities (do not parse the message).
