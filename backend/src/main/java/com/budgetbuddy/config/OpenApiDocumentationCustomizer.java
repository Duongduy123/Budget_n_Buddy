package com.budgetbuddy.config;

import io.swagger.v3.oas.models.Components;
import io.swagger.v3.oas.models.OpenAPI;
import io.swagger.v3.oas.models.Operation;
import io.swagger.v3.oas.models.PathItem;
import io.swagger.v3.oas.models.media.ArraySchema;
import io.swagger.v3.oas.models.media.Content;
import io.swagger.v3.oas.models.media.Encoding;
import io.swagger.v3.oas.models.media.IntegerSchema;
import io.swagger.v3.oas.models.media.MediaType;
import io.swagger.v3.oas.models.media.ObjectSchema;
import io.swagger.v3.oas.models.media.Schema;
import io.swagger.v3.oas.models.media.StringSchema;
import io.swagger.v3.oas.models.parameters.RequestBody;
import io.swagger.v3.oas.models.responses.ApiResponse;
import io.swagger.v3.oas.models.responses.ApiResponses;
import io.swagger.v3.oas.models.tags.Tag;
import org.springdoc.core.customizers.OpenApiCustomizer;
import org.springframework.stereotype.Component;

import java.math.BigDecimal;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;

/**
 * Adds what controller annotations do not carry, keyed by "METHOD /path" so the table cannot describe an endpoint that
 * does not exist (unknown keys are simply never applied): summaries for operations without one, request/response schemas
 * for the dense JsonNode-based group controllers, tag grouping, public-endpoint security overrides and the standard
 * 401/403 responses. The generated document therefore stays driven by the real controllers; a missing summary in
 * {@code docs/api/openapi.json} is the drift signal.
 */
@Component
public class OpenApiDocumentationCustomizer implements OpenApiCustomizer {

    private record Doc(String summary, String description) {}

    private static final Map<String, Doc> DOCS = new LinkedHashMap<>();
    private static final Set<String> PUBLIC = Set.of("POST /api/auth/login", "POST /api/auth/register", "GET /api/auth/csrf", "GET /api/health");
    private static final String TAG_GROUPS = "13. Group Budgets (Nhóm chi tiêu)";
    private static final String TAG_DEBTS = "14. Debts, Payments & Offsets";
    private static final String TAG_STATS = "15. Personal Finance Statistics";
    private static final String TAG_BUDGETS = "3. Budgets";

    private static void d(String key, String summary, String description) {
        DOCS.put(key, new Doc(summary, description));
    }

    static {
        // ---- Group budgets (standalone groups; Event-linked groups appear with kind=EVENT_LINKED) ----
        d("GET /api/group-budgets", "Danh sách nhóm chi tiêu của tôi",
                "Query `kind` = `STANDALONE` (mặc định) | `EVENT_LINKED` | `ALL`. Chỉ các nhóm mà người gọi là thành viên đang hoạt động; nhóm đã lưu trữ bị ẩn. Dùng `ALL` để chọn nguồn thành viên khi nhập vào Event.");
        d("POST /api/group-budgets", "Tạo nhóm chi tiêu độc lập",
                "Body `{name, tag, totalLimit?}`. `tag` ∈ FAMILY, FRIENDS, WORK, TRAVEL, CELEBRATION, OTHER. `totalLimit`: bỏ trống/`null` = chỉ theo dõi (không phải 0), số nguyên dương = hạn mức trọn đời. Trường lạ → 400. Người tạo là OWNER. Không tạo Event/Trip (`eventId = null`). 201 + `Location`.");
        d("GET /api/group-budgets/{id}", "Chi tiết nhóm", "404 `GROUP_NOT_FOUND` khi không tồn tại, đã lưu trữ hoặc người gọi không phải thành viên.");
        d("PATCH /api/group-budgets/{id}", "Đổi tên/tag nhóm (OWNER)", "Body `{name?, tag?}`. Tên nhóm độc lập với tên Event.");
        d("DELETE /api/group-budgets/{id}", "Lưu trữ nhóm (OWNER)",
                "204. 409 `GROUP_HAS_OUTSTANDING_DEBT` khi còn nghĩa vụ chưa thanh toán (kể cả khi tổng bù trừ bằng 0). Nhóm gắn Event được lưu trữ cùng Event. Lịch sử tài chính được giữ; sau khi lưu trữ không ghi thêm được (409 `GROUP_ARCHIVED`).");
        d("PUT /api/group-budgets/{id}/budget", "Đặt hạn mức trọn đời của nhóm (OWNER)", "Body `{totalLimit: null | số nguyên dương}`. `null` = chỉ theo dõi. Không có reset theo tháng.");
        d("GET /api/group-budgets/{id}/budget/categories", "Hạn mức theo danh mục của nhóm", null);
        d("PUT /api/group-budgets/{id}/budget/categories/{cid}", "Đặt hạn mức danh mục (OWNER)", "Body `{limit}` là số nguyên dương (0/âm → 400).");
        d("DELETE /api/group-budgets/{id}/budget/categories/{cid}", "Xóa hạn mức danh mục (OWNER)", null);
        d("GET /api/group-budgets/{id}/members", "Danh sách thành viên nhóm", "Dùng cho chọn thành viên khi nhập vào Event (chỉ thành viên đang hoạt động nên được import).");
        d("POST /api/group-budgets/{id}/members", "Thêm thành viên (OWNER)",
                "Body `{userId}` hoặc `{email}`. Thành viên mới luôn là `MEMBER` (không bao giờ OWNER); trùng → 409; không có người dùng → 404 `MEMBER_NOT_FOUND`. Không sao chép vai trò/tài chính, không đồng bộ giữa các nhóm. 201.");
        d("DELETE /api/group-budgets/{id}/members/{uid}", "Xóa thành viên (OWNER)", null);
        d("POST /api/group-budgets/{id}/leave", "Rời nhóm", "204. Thành viên cũ vẫn truy cập được nợ/biên lai của chính mình.");
        d("POST /api/group-budgets/{id}/transfer-ownership", "Chuyển quyền OWNER", "Body `{userId}` của thành viên đang hoạt động.");
        d("GET /api/group-budgets/{id}/transactions", "Sổ chi tiêu của nhóm", "Các giao dịch có `groupBudgetId` = nhóm. Nhóm độc lập có `tripId = null`.");
        d("POST /api/group-budgets/{id}/transactions/{tid}", "Gắn một giao dịch vào nhóm", "Gắn/gỡ **giao dịch** (không phải gắn/tách nhóm với Event — việc đó không được hỗ trợ).");
        d("DELETE /api/group-budgets/{id}/transactions/{tid}", "Gỡ một giao dịch khỏi nhóm", null);
        d("GET /api/group-budgets/{group}/summary", "Tóm tắt tài chính nhóm",
                "`totalSpent`, `remainingBudget` (null khi chỉ theo dõi), `totalOutstandingDebt` (tổng nợ chưa thanh toán thực tế, không phải paid-minus-share), `unallocatedAmount`.");
        d("GET /api/group-budgets/{group}/members/summary", "Tóm tắt theo thành viên", "Cần là thành viên nhóm.");
        d("GET /api/group-budgets/{group}/debts", "Nghĩa vụ nợ của nhóm", "Người gọi thấy các nghĩa vụ liên quan đến mình (và thành viên cũ vẫn thấy nợ của chính mình). `eventId` có thể `null`.");
        d("GET /api/group-budgets/{group}/transactions/{id}/splits", "Phân bổ của một chi tiêu nhóm", null);
        d("GET /api/group-budgets/{group}/debt-offset-proposals", "Đề xuất bù trừ nợ của nhóm", null);
        d("GET /api/group-budgets/{group}/debt-offset-proposals/preview", "Xem trước bù trừ nợ", "Query `counterpartyUserId`.");
        d("POST /api/group-budgets/{group}/debt-offset-proposals", "Tạo đề xuất bù trừ nợ", "Bù trừ không phải dòng tiền và không đổi tổng chi tiêu.");
        // ---- Events (typed controllers: only gaps) ----
        d("POST /api/events/{id}/transfer-ownership", "Chuyển quyền OWNER của Event", null);
        d("POST /api/trips/{id}/transfer-ownership", "Chuyển quyền OWNER của Event (alias /trips)", null);
        d("GET /api/events/{id}/transactions/{txId}/splits", "Phân bổ của chi tiêu Event", null);
        d("GET /api/trips/{id}/transactions/{txId}/splits", "Phân bổ của chi tiêu Event (alias /trips)", null);
        d("GET /api/events/{eventId}/debts", "Nghĩa vụ nợ của Event", "Event có đúng một GroupBudget; nợ được đọc theo `groupBudgetId` của Event đó.");
        d("GET /api/trips/{eventId}/debts", "Nghĩa vụ nợ của Event (alias /trips)", null);
        d("GET /api/events/{eventId}/debt-offset-proposals", "Đề xuất bù trừ nợ của Event", null);
        d("POST /api/events/{eventId}/debt-offset-proposals", "Tạo đề xuất bù trừ nợ của Event", null);
        d("GET /api/events/{eventId}/debt-offset-proposals/preview", "Xem trước bù trừ nợ của Event", null);
        d("POST /api/debt-offset-proposals/{id}/{action}", "Chấp nhận/từ chối/hủy đề xuất bù trừ", "`action` ∈ accept | reject | cancel.");
        // ---- Debts, payments ----
        d("GET /api/debts/mine", "Nợ của tôi (khoản phải trả và phải thu)", "Tất cả nghĩa vụ mà người gọi là con nợ hoặc chủ nợ, mọi nhóm/Event. Nghĩa vụ đã thanh toán hết có `remainingAmount = 0` và vẫn nằm trong lịch sử.");
        d("GET /api/debts/{id}/receiving-wallet", "Ví nhận tiền của khoản nợ", "Trả `walletId`, `routingVersion` dùng khi thanh toán (đổi ví nhận → thanh toán cũ bị 409).");
        d("PUT /api/debts/{id}/receiving-wallet", "Chủ nợ đặt ví nhận", "Chỉ chủ nợ; kiểm tra `expectedVersion`; 409 nếu nợ đã đổi/đã tất toán.");
        d("POST /api/debts/{id}/payments", "Thanh toán một khoản nợ (idempotent)",
                "Chỉ con nợ. Body `{recipientUserId?, fromWalletId, toWalletId, amount, idempotencyKey, expectedDebtVersion, expectedRoutingVersion}`; `amount` là số nguyên VND dương ≤ còn nợ. "
                        + "Tối đa 3 lần; lần thứ 3 phải tất toán. Cùng `idempotencyKey` + cùng nội dung → trả lại cùng biên lai (một lần ghi sổ, một lần đổi số dư); khác nội dung → 409. "
                        + "409 khi nợ/ví nhận đã đổi, vượt số còn nợ hoặc số dư không đủ. Khi không rõ kết quả: tra `GET /api/wallet-transfers/by-request-key/{key}`, không tự gửi lại bằng khóa mới. Trả biên lai (`Receipt`).");
        d("GET /api/debts/{id}/payments", "Lịch sử biên lai của khoản nợ", "Chỉ hai bên của khoản nợ (người khác 403).");
        d("GET /api/wallet-transfers", "Biên lai chuyển tiền gần đây của tôi", "Tối đa 100 biên lai gần nhất (không phải báo cáo đầy đủ).");
        d("GET /api/wallet-transfers/recipient", "Tìm người nhận chuyển khoản theo email", "Query `email`.");
        d("POST /api/wallet-transfers", "Chuyển tiền trực tiếp giữa thành viên (idempotent)",
                "Chuyển tiền trực tiếp (`DIRECT_TRANSFER`), **không** thay đổi nợ. Cần `idempotencyKey` (≤100 ký tự) như thanh toán nợ.");
        d("GET /api/wallet-transfers/by-request-key/{key}", "Tra biên lai theo khóa idempotency", "Dùng để khôi phục khi mất phản hồi của lần thanh toán/chuyển tiền.");
        d("GET /api/wallet-transfers/{id}", "Chi tiết biên lai", "Chỉ người gửi hoặc người nhận.");
        // ---- Statistics ----
        d("GET /api/finance/statistics", "Thống kê tài chính cá nhân theo tháng",
                "Query `year`,`month` (cùng có hoặc cùng bỏ; mặc định tháng hiện tại, múi giờ Asia/Ho_Chi_Minh; khác → 400). Chỉ người gọi. "
                        + "`recordedExpenses.gross` = tổng chi tiêu đã ghi (cơ sở ngân sách, D1-A, **không** phải dòng tiền ví); `outstanding.*` = số dư nợ hiện tại (snapshot, không bù trừ); "
                        + "`debtRepayments.*` = tiền trả nợ đã xác nhận trong tháng (không phải thu nhập/chi tiêu). Không có số liệu dòng tiền ví lịch sử.");
        // ---- Budgets ----
        d("GET /api/budgets", "Danh sách ngân sách tháng của tôi", "Query `userId` bị bỏ qua: luôn là người gọi.");
        d("POST /api/budgets", "Tạo ngân sách tháng", "Body `{year, month, totalLimit, categoryLimits[{categoryId, limitAmount}]}`; số tiền là số nguyên VND. Ngân sách cá nhân dùng chi tiêu ghi nhận gộp (D1-A).");
        d("PUT /api/budgets/{id}", "Cập nhật ngân sách tháng", null);
        d("DELETE /api/budgets/{id}", "Xóa ngân sách tháng", null);
        d("GET /api/budgets/month", "Ngân sách của một tháng", "Query `year`, `month`. **204** khi tháng đó chưa có ngân sách (không phải lỗi).");
        // ---- Auth / AI ----
        d("GET /api/auth/csrf", "Lấy CSRF token", "Công khai. Trả `{token, headerName}` gắn với cookie `SESSION` (tạo mới nếu chưa có). Lấy lại sau login/register/logout.");
        d("GET /api/auth/users/{id}/closure-eligibility", "Kiểm tra có thể đóng tài khoản", "Chỉ chính chủ (403 nếu id khác). Cho biết còn nợ/nhóm chưa thể đóng.");
        d("GET /api/ai/buddy/plans/day", "Kế hoạch ngày của Buddy", null);
        d("GET /api/ai/buddy/plans/by-request-key/{key}", "Tra kế hoạch theo khóa idempotency", null);
    }

    @Override
    public void customise(OpenAPI api) {
        Components components = api.getComponents() == null ? new Components() : api.getComponents();
        api.setComponents(components);
        registerSchemas(components);
        if (api.getPaths() == null) return;
        api.getPaths().forEach((path, item) -> item.readOperationsMap().forEach((method, operation) -> {
            String key = method.name() + " " + path;
            Doc doc = DOCS.get(key);
            if (doc != null) {
                if (blank(operation.getSummary())) operation.setSummary(doc.summary());
                if (blank(operation.getDescription()) && doc.description() != null) operation.setDescription(doc.description());
            }
            retag(path, operation);
            if (PUBLIC.contains(key)) {
                operation.setSecurity(new ArrayList<>());
            } else {
                addError(operation, "401", "Chưa xác thực / phiên hết hạn / Bearer không hợp lệ");
                if (method != PathItem.HttpMethod.GET && method != PathItem.HttpMethod.HEAD) {
                    addError(operation, "403", "Thiếu/sai CSRF token (xác thực cookie) hoặc không đủ quyền với tài nguyên");
                }
            }
            describeBodies(key, operation);
            describeResponses(key, operation);
        }));
        ensureTags(api);
    }

    // ---------------------------------------------------------------- schemas

    private static void registerSchemas(Components c) {
        c.addSchemas("ApiError", new ObjectSchema().description("Thân lỗi chuẩn")
                .addProperty("timestamp", new StringSchema().description("local date-time"))
                .addProperty("status", new IntegerSchema().format("int32"))
                .addProperty("code", new StringSchema().nullable(true).description("Mã ổn định, ví dụ GROUP_ARCHIVED, GROUP_HAS_OUTSTANDING_DEBT, GROUP_FINANCE_NOT_ENABLED, INVALID_IMAGE"))
                .addProperty("error", new StringSchema())
                .addProperty("message", new StringSchema()));
        c.addSchemas("GroupBudget", new ObjectSchema().description("Nhóm chi tiêu (độc lập hoặc gắn Event)")
                .addProperty("id", id())
                .addProperty("name", new StringSchema())
                .addProperty("tag", new StringSchema()._enum(List.of("FAMILY", "FRIENDS", "WORK", "TRAVEL", "CELEBRATION", "OTHER")))
                .addProperty("ownerId", id())
                .addProperty("totalLimit", money("Hạn mức trọn đời; null = chỉ theo dõi").nullable(true))
                .addProperty("eventId", id().nullable(true).description("null với nhóm độc lập"))
                .addProperty("kind", new StringSchema()._enum(List.of("STANDALONE", "EVENT_LINKED")))
                .addProperty("actorRole", new StringSchema()._enum(List.of("OWNER", "MEMBER")))
                .addProperty("createdAt", new StringSchema().nullable(true)));
        c.addSchemas("GroupBudgetSummary", new ObjectSchema()
                .addProperty("groupBudgetId", id())
                .addProperty("totalLimit", money("Hạn mức").nullable(true))
                .addProperty("totalSpent", money("Tổng chi tiêu đã ghi của nhóm"))
                .addProperty("remainingBudget", money("Còn lại; null khi chỉ theo dõi").nullable(true))
                .addProperty("activeMemberCount", new IntegerSchema().format("int32"))
                .addProperty("totalOutstandingDebt", money("Tổng nợ chưa thanh toán"))
                .addProperty("unallocatedAmount", money("Phần chi tiêu chưa phân bổ")));
        c.addSchemas("GroupBudgetMember", new ObjectSchema()
                .addProperty("userId", id())
                .addProperty("name", new StringSchema())
                .addProperty("email", new StringSchema())
                .addProperty("role", new StringSchema()._enum(List.of("OWNER", "MEMBER")))
                .addProperty("isOwner", new io.swagger.v3.oas.models.media.BooleanSchema())
                .addProperty("joinedAt", new StringSchema().nullable(true)));
        c.addSchemas("Debt", new ObjectSchema().description("Nghĩa vụ nợ (nguồn sự thật: view group_debt_balances)")
                .addProperty("id", id())
                .addProperty("transactionId", id())
                .addProperty("eventId", id().nullable(true).description("null với nhóm độc lập"))
                .addProperty("groupBudgetId", id())
                .addProperty("debtorUserId", id())
                .addProperty("creditorUserId", id())
                .addProperty("originalAmount", money("Ban đầu"))
                .addProperty("paidAmount", money("Đã trả"))
                .addProperty("offsetAmount", money("Đã bù trừ (không phải tiền)"))
                .addProperty("legacySettledAmount", money("Đã tất toán kiểu cũ"))
                .addProperty("remainingAmount", money("Còn nợ; 0 = đã tất toán"))
                .addProperty("paymentCount", new IntegerSchema().format("int32"))
                .addProperty("receivingWalletId", id().nullable(true))
                .addProperty("version", new IntegerSchema().format("int64").description("Gửi lại làm expectedDebtVersion khi thanh toán"))
                .addProperty("status", new StringSchema()));
    }

    private static Schema<?> id() {
        return new IntegerSchema().format("int32");
    }

    private static Schema<?> money(String description) {
        return new IntegerSchema().format("int64").maximum(BigDecimal.valueOf(9007199254740991L)).description(description + " (VND, số nguyên)");
    }

    private static Schema<?> ref(String name) {
        return new Schema<>().$ref("#/components/schemas/" + name);
    }

    // ---------------------------------------------------------------- bodies / responses

    private static void describeBodies(String key, Operation op) {
        switch (key) {
            case "POST /api/group-budgets" -> body(op, new ObjectSchema().additionalProperties(false)
                    .addProperty("name", new StringSchema())
                    .addProperty("tag", new StringSchema()._enum(List.of("FAMILY", "FRIENDS", "WORK", "TRAVEL", "CELEBRATION", "OTHER")))
                    .addProperty("totalLimit", money("Hạn mức trọn đời, dương; bỏ trống/null = chỉ theo dõi").nullable(true))
                    .required(List.of("name", "tag")));
            case "PATCH /api/group-budgets/{id}" -> body(op, new ObjectSchema()
                    .addProperty("name", new StringSchema())
                    .addProperty("tag", new StringSchema()._enum(List.of("FAMILY", "FRIENDS", "WORK", "TRAVEL", "CELEBRATION", "OTHER"))));
            case "PUT /api/group-budgets/{id}/budget" -> body(op, new ObjectSchema()
                    .addProperty("totalLimit", money("Số nguyên dương, hoặc null = chỉ theo dõi").nullable(true))
                    .required(List.of("totalLimit")));
            case "PUT /api/group-budgets/{id}/budget/categories/{cid}" -> body(op, new ObjectSchema()
                    .addProperty("limit", money("Số nguyên dương").minimum(BigDecimal.ONE))
                    .required(List.of("limit")));
            case "POST /api/group-budgets/{id}/members" -> body(op, new ObjectSchema()
                    .description("Cung cấp userId hoặc email")
                    .addProperty("userId", id())
                    .addProperty("email", new StringSchema()));
            case "POST /api/group-budgets/{id}/transfer-ownership" -> body(op, new ObjectSchema()
                    .addProperty("userId", id()).required(List.of("userId")));
            case "POST /api/auth/me/avatar" -> {
                MediaType multipart = new MediaType().schema(new ObjectSchema()
                        .addProperty("file", new StringSchema().format("binary").description("JPEG, PNG hoặc WebP; ≤ 5 MiB; ≤ 4096×4096 px"))
                        .required(List.of("file")));
                multipart.addEncoding("file", new Encoding().contentType("image/jpeg, image/png, image/webp"));
                op.setRequestBody(new RequestBody().required(true)
                        .content(new Content().addMediaType("multipart/form-data", multipart)));
            }
            default -> { }
        }
    }

    private static void describeResponses(String key, Operation op) {
        switch (key) {
            case "GET /api/group-budgets" -> json(op, "200", "Danh sách nhóm", new ArraySchema().items(ref("GroupBudget")));
            case "POST /api/group-budgets" -> json(op, "201", "Nhóm đã tạo", ref("GroupBudget"));
            case "GET /api/group-budgets/{id}", "PATCH /api/group-budgets/{id}", "PUT /api/group-budgets/{id}/budget" ->
                    json(op, "200", "Nhóm", ref("GroupBudget"));
            case "GET /api/group-budgets/{group}/summary" -> json(op, "200", "Tóm tắt nhóm", ref("GroupBudgetSummary"));
            case "GET /api/group-budgets/{id}/members" -> json(op, "200", "Thành viên", new ArraySchema().items(ref("GroupBudgetMember")));
            case "GET /api/group-budgets/{group}/debts", "GET /api/debts/mine", "GET /api/events/{eventId}/debts", "GET /api/trips/{eventId}/debts" ->
                    json(op, "200", "Nghĩa vụ nợ", new ArraySchema().items(ref("Debt")));
            default -> { }
        }
        if (key.equals("POST /api/auth/me/avatar")) {
            forceError(op, "400", "INVALID_IMAGE: không phải JPEG/PNG/WebP giải mã được, sai phần `file`, hoặc quá 4096×4096 px");
            forceError(op, "413", "IMAGE_TOO_LARGE: quá 5 MiB");
            forceError(op, "502", "AVATAR_UPLOAD_FAILED: kho ảnh từ chối/lỗi; ảnh đại diện hiện tại giữ nguyên");
            forceError(op, "503", "AVATAR_STORAGE_NOT_CONFIGURED: chưa cấu hình Cloudinary (ứng dụng vẫn dùng được)");
        }
        if (key.startsWith("DELETE /api/group-budgets/{id}") && key.length() == "DELETE /api/group-budgets/{id}".length()) {
            addError(op, "409", "GROUP_HAS_OUTSTANDING_DEBT: còn nghĩa vụ chưa thanh toán");
        }
        if (key.equals("POST /api/debts/{id}/payments") || key.equals("POST /api/wallet-transfers")) {
            addError(op, "409", "Khóa idempotency dùng với nội dung khác, phiên bản nợ/ví nhận đã đổi, vượt số còn nợ hoặc số dư không đủ");
            addError(op, "400", "Số tiền không phải số nguyên VND dương hoặc thiếu idempotencyKey");
        }
        if (key.startsWith("POST /api/group-budgets") || key.startsWith("PUT /api/group-budgets")) {
            addError(op, "400", "Dữ liệu không hợp lệ (số tiền không nguyên/không dương, trường lạ, tag sai)");
        }
    }

    private static void body(Operation op, Schema<?> schema) {
        op.setRequestBody(new RequestBody().required(true)
                .content(new Content().addMediaType("application/json", new MediaType().schema(schema))));
    }

    private static void json(Operation op, String code, String description, Schema<?> schema) {
        ApiResponses responses = op.getResponses() == null ? new ApiResponses() : op.getResponses();
        op.setResponses(responses);
        ApiResponse response = responses.get(code);
        if (response == null) {
            response = new ApiResponse().description(description);
            responses.addApiResponse(code, response);
        }
        response.setContent(new Content().addMediaType("application/json", new MediaType().schema(schema)));
    }

    private static void addError(Operation op, String code, String description) {
        ApiResponses responses = op.getResponses() == null ? new ApiResponses() : op.getResponses();
        op.setResponses(responses);
        if (responses.get(code) != null) return;
        responses.addApiResponse(code, new ApiResponse().description(description)
                .content(new Content().addMediaType("application/json", new MediaType().schema(ref("ApiError")))));
    }

    /** Replaces a response body with the standard error schema (controller annotations without content default to the success type). */
    private static void forceError(Operation op, String code, String description) {
        ApiResponses responses = op.getResponses() == null ? new ApiResponses() : op.getResponses();
        op.setResponses(responses);
        ApiResponse response = responses.get(code);
        if (response == null) {
            response = new ApiResponse();
            responses.addApiResponse(code, response);
        }
        response.setDescription(description);
        response.setContent(new Content().addMediaType("application/json", new MediaType().schema(ref("ApiError"))));
    }

    // ---------------------------------------------------------------- tags

    private static void retag(String path, Operation op) {
        List<String> tags = op.getTags();
        boolean untagged = tags == null || tags.isEmpty() || tags.stream().noneMatch(t -> !t.isEmpty() && Character.isDigit(t.charAt(0)));
        if (!untagged) return;
        String tag = null;
        if (path.startsWith("/api/group-budgets")) tag = TAG_GROUPS;
        else if (path.startsWith("/api/finance")) tag = TAG_STATS;
        else if (path.startsWith("/api/budgets")) tag = TAG_BUDGETS;
        else if (path.startsWith("/api/debts") || path.startsWith("/api/wallet-transfers") || path.startsWith("/api/debt-offset-proposals")
                || path.matches("/api/(events|trips)/\\{eventId}/(debts|debt-offset-proposals.*)")) tag = TAG_DEBTS;
        if (tag != null) op.setTags(new ArrayList<>(List.of(tag)));
    }

    private static void ensureTags(OpenAPI api) {
        Map<String, String> described = Map.of(
                TAG_GROUPS, "Nhóm chi tiêu độc lập: thành viên, hạn mức trọn đời, hạn mức danh mục, sổ chi tiêu, tóm tắt, lưu trữ. Khác Event.",
                TAG_DEBTS, "Nghĩa vụ nợ, thanh toán (idempotent), biên lai, ví nhận và bù trừ. Thanh toán không phải chi tiêu mới.",
                TAG_STATS, "Chi tiêu ghi nhận, nợ hiện tại và tiền trả nợ đã xác nhận trong tháng.",
                TAG_BUDGETS, "Ngân sách tháng cá nhân (cơ sở: chi tiêu ghi nhận gộp).");
        List<Tag> tags = api.getTags() == null ? new ArrayList<>() : new ArrayList<>(api.getTags());
        described.forEach((name, description) -> {
            if (tags.stream().noneMatch(t -> name.equals(t.getName()))) tags.add(new Tag().name(name).description(description));
        });
        // Deterministic order: Map.of iterates differently per JVM start, which made the exported document
        // differ between runs and broke the CI equality check against the committed docs/api/openapi.json.
        tags.sort(java.util.Comparator.comparing(Tag::getName, java.util.Comparator.nullsLast(java.util.Comparator.naturalOrder())));
        api.setTags(tags);
    }

    private static boolean blank(String s) {
        return s == null || s.isBlank();
    }
}
