# Daily plan contract — 2026-11-29

URL tính từ `/api`. Mỗi actor/ngày tối đa một plan chứa nhiều hoạt động. Plan là dự
tính, không tạo expense hay trừ ví. Ngày user chọn gửi ISO date, không đổi qua UTC.

## Đọc và đồng thuận

- GET `/ai/buddy/plans`: metadata có version; không cần userId query.
- GET `/ai/buddy/plans/day?date=2026-11-29`: `{plan, items}` trong cùng snapshot;
  chưa có trả 404. Actor từ credential, không chọn account khác qua userId.
- Đã có plan: dialog hiện hoạt động cũ/mới, ngân sách cuối và ba lựa chọn **Thêm hoạt
  động**, **Thay thế**, **Hủy**. Toast không thay thế đồng thuận. Chưa có: xác nhận CREATE.
- AI không được tự chọn mode/key/version để bỏ qua dialog. CREATE gặp 409
  PLAN_ALREADY_EXISTS phải tải lại rồi hỏi, không tự chuyển thành APPEND/REPLACE.

## POST `/ai/buddy/execute-action`

```json
{
  "actionType": "SAVE_PLAN",
  "payload": {
    "mode": "APPEND",
    "planDate": "2026-11-29",
    "expectedVersion": 3,
    "idempotencyKey": "uuid-cua-thao-tac-da-xac-nhan",
    "title": "Kế hoạch ngày",
    "totalBudget": 500000,
    "items": [
      {"activityTitle":"Board game","timeSlot":"15:00","categoryId":12,"estimatedAmount":150000}
    ]
  }
}
```

Category ID chỉ minh họa: dùng ID thật, active, của actor hoặc hệ thống. Title và
activityTitle không rỗng, tối đa 255 ký tự. timeSlot là nhãn không rỗng tối đa 32 ký
tự, không phải kiểm tra đặt lịch/trùng giờ. venueName/venueAddress tùy chọn tối đa
255; googleMapsUri tùy chọn. Items không rỗng; tiền JSON integer không âm.

| Mode | Điều kiện | Kết quả |
|---|---|---|
| CREATE | Chưa có plan, không expectedVersion | Tạo version 0 |
| APPEND | Có plan, version đúng | Giữ title/items cũ, thêm items; version +1 |
| REPLACE | Có plan, version đúng; items cũ chưa completed/linked expense | Thay title/items; version +1 |

`totalBudget` bắt buộc, là **ngân sách cuối user đã xác nhận**. APPEND giữ budget cũ
bằng cách copy từ snapshot; chỉ tăng nếu user chủ động xác nhận tăng, không tự nâng
để vừa activities. Backend tính tổng cuối từ items (APPEND cộng cả items cũ), phải
≤ totalBudget. Field legacy `allocatedAmount` optional; nếu gửi phải bằng tổng các
items **trong request**, chưa cộng items cũ. Backend không tin field này để tính
tổng plan. Cùng tên hoạt động có thể hợp lệ; không deduplicate theo tên.

Response `{success:true,planId,version,mode}` là biên nhận thao tác bất biến, không
phải snapshot mới nhất. Thành công rồi refresh lỗi: giữ receipt/thành công, chỉ GET
lại dữ liệu, không gửi POST mới để chữa GET lỗi.

## Conflict và recovery

409 trả `{status,code,message}`:

- PLAN_ALREADY_EXISTS: CREATE đã có plan; hỏi thêm/thay thế.
- PLAN_NOT_FOUND: APPEND/REPLACE chưa có plan, tải lại; không tự đổi mode.
- PLAN_STALE: xem lại danh sách và budget trước đồng ý mới.
- PLAN_BUDGET_EXCEEDED: sửa activities hoặc xác nhận tăng budget.
- PLAN_HAS_HISTORY: không REPLACE items completed hoặc có transactionId; có thể APPEND.
- IDEMPOTENCY_CONFLICT: key thuộc payload khác; không tự sinh key mới rồi gửi lại.

Một UUID cho một thao tác. Journal theo actor+key trước POST; retry giữ mode, ngày,
version, budget, items. Replay cùng key trả receipt cũ **trước** stale check, kể cả
plan đã đổi sau thành công. Failure rollback không giữ receipt/key. Lookup GET
`/ai/buddy/plans/by-request-key/{key}` chỉ trả actor's receipt; 404 chưa chứng minh
request cũ không còn chạy. Không dùng lookup receipt của payment cho plan.

Flutter có dialog và journal `pending-plan-{actor}-{key}`, retry từ action giữ
payload. Chỉ coi key là pending đã xác nhận khi local journal khớp; key từ AI không
phải đồng thuận. Frontend mới cần màn liệt kê pending độc lập chat cache. Phục hồi
sau mất chat cache và browser multi-tab thật chưa được manual nghiệm thu.

## Database và acceptance

V15 thêm unique(user_id,plan_date), version và bảng receipt, bỏ index thường trùng
cột. Khóa user trước tìm plan và giữ đến commit; không gọi AI trong khóa. Migration
dừng nếu plan cũ trùng, không tự chọn/xóa. Preflight chỉ đọc:

```sql
SELECT user_id, plan_date, count(*), array_agg(id ORDER BY id)
FROM daily_plans GROUP BY user_id, plan_date HAVING count(*) > 1;
```

Test: concurrent CREATE/REPLACE, khóa qua commit, duplicate APPEND, key khác payload,
budget/history guard, rollback sau xóa items rồi retry cùng key, HTTP detail/receipt
privacy, dialog và key AI không đáng tin. Bằng chứng tại CHECKPOINT-PLAN-AI-SIMULATION.md.


## Recovery revision 2026-11-29

Plan journal records now contain `{state, payload, receipt?}` under the existing
actor/request key. `PENDING` must be persisted successfully before POST. On success,
write `SUCCEEDED` with the immutable receipt before updating the chat cache. Keep
successful records so a stale chat action cannot generate another operation key.
Reopening an action with a matching SUCCEEDED record marks it completed without
POST; pending retries preserve the original payload/key. Legacy payload-only
journals are accepted as pending. Receipt persistence failure leaves the old pending
record available for idempotent retry. No automatic cleanup/TTL is implemented.

The current UI reconciles same-day restored chat actions against successful
journals. Listing journals independently of chat history and recovery after cache
loss/day rollover remain frontend handoff requirements. Browser storage is best
effort; this does not claim crash durability against storage eviction or device loss.

SAVE_PLAN title must be a JSON string, nonblank and at most 255 characters, including
APPEND. Null, numeric/object values and missing title return 400 before mutation.
