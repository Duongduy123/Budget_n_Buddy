package com.budgetbuddy.config;

import io.swagger.v3.oas.models.Components;
import io.swagger.v3.oas.models.OpenAPI;
import io.swagger.v3.oas.models.info.Contact;
import io.swagger.v3.oas.models.info.Info;
import io.swagger.v3.oas.models.info.License;
import io.swagger.v3.oas.models.security.SecurityRequirement;
import io.swagger.v3.oas.models.security.SecurityScheme;
import io.swagger.v3.oas.models.servers.Server;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

import java.util.List;

/**
 * OpenAPI 3 document shell (springdoc-openapi 2.6 / Spring Boot 3.3). Operations and DTO schemas are generated from the
 * controllers; {@link OpenApiDocumentationCustomizer} adds the descriptions that annotations do not carry.
 * The document is served only in development/test profiles (the release profile disables springdoc).
 */
@Configuration
public class OpenApiConfig {
    public static final String BEARER = "bearerAuth";
    public static final String SESSION_COOKIE = "sessionCookie";
    public static final String CSRF_HEADER = "csrfToken";

    @Bean
    public OpenAPI customOpenAPI() {
        return new OpenAPI()
                .info(new Info()
                        .title("Budget&Buddy REST API")
                        .version("1.0.0")
                        .description("### Budget&Buddy REST API (OpenAPI 3, generated from the running application)\n\n"
                                + "Nhóm API: Authentication & Profile (gồm avatar), Transactions, Budgets, Categories, Event Budgets, Group Budgets "
                                + "(nhóm chi tiêu độc lập), Debts/Payments/Offsets, Personal Finance Statistics, Wallets, Notifications, Push Subscriptions, "
                                + "Activity Templates, AI Buddy, Expense Parser.\n\n"
                                + "**Authentication** (hai cơ chế, chọn một):\n"
                                + "1. **Bearer (khuyến nghị cho Swagger UI, CLI, mobile)** — `POST /api/auth/login` hoặc `/register` trả `token`; bấm **Authorize** → `bearerAuth`. "
                                + "Bearer hợp lệ được miễn CSRF. Bearer sai/hết hạn/thu hồi luôn trả **401** và **không bao giờ** rơi về phiên cookie.\n"
                                + "2. **Session cookie + CSRF (trình duyệt, Flutter Web)** — cookie `SESSION` (HttpOnly, SameSite=Lax, Secure ở release). "
                                + "Gọi `GET /api/auth/csrf` (cùng cookie) để lấy `{token, headerName: \"X-XSRF-TOKEN\"}`; mọi yêu cầu ghi (POST/PUT/PATCH/DELETE, gồm login/register/logout "
                                + "và multipart) phải gửi header `X-XSRF-TOKEN`; thiếu/sai → **403**. Sau login/register/logout hãy lấy lại token. "
                                + "Phiên không hoạt động quá 15 phút hết hạn → 401. Swagger UI không tự gửi cookie chéo origin; dùng Bearer để Try-it-out "
                                + "(CSRF không bị tắt).\n\n"
                                + "**Tiền (VND)**: mọi số tiền là **số nguyên VND** (JSON integer, int64, không thập phân/mũ, tối đa 9007199254740991). "
                                + "Giá trị phân số/lossy bị từ chối (400). Hạn mức: `null` = chỉ theo dõi (không phải 0), số dương = hạn mức.\n\n"
                                + "**Event ≠ GroupBudget**: mỗi Event (`/api/trips`, `/api/events` — cùng controller) tự tạo đúng một GroupBudget độc lập; "
                                + "nhóm độc lập (`/api/group-budgets`) không có Event/Trip (`eventId = null`). `groupBudgetId` là phạm vi tài chính chuẩn; `tripId` chỉ là bản sao tương thích cho Event. "
                                + "Không gắn/tách nhóm với Event.\n\n"
                                + "**Idempotency**: thanh toán nợ/chuyển khoản (`POST /api/debts/{id}/payments`, `POST /api/wallet-transfers`) bắt buộc `idempotencyKey` (≤100 ký tự); "
                                + "gửi lại cùng khóa trả cùng biên lai, khác nội dung → 409; tra cứu `GET /api/wallet-transfers/by-request-key/{key}`. Client không tự gửi lại khi không rõ kết quả.\n\n"
                                + "**Lỗi**: thân lỗi `{timestamp, status, error, message, code?}`. 400 dữ liệu sai, 401 chưa xác thực, 403 CSRF/không đủ quyền, 404 không có/không thấy, "
                                + "409 xung đột trạng thái/phiên bản/khóa, 413 payload quá lớn, 415 sai media type, 5xx lỗi máy chủ.\n\n"
                                + "**Thời gian**: ngày giao dịch là local date-time không offset; mốc kiểm toán lưu UTC không offset; `finance/statistics.asOf` có offset (+07:00).")
                        .contact(new Contact()
                                .name("Budget&Buddy Dev Team")
                                .email("support@budgetbuddy.vn"))
                        .license(new License().name("Apache 2.0").url("https://springdoc.org")))
                // Relative server: Swagger UI "Try it out" always targets the origin that served the document.
                .servers(List.of(new Server().url("/").description("Origin hiện tại (current origin)")))
                .addSecurityItem(new SecurityRequirement().addList(BEARER))
                .addSecurityItem(new SecurityRequirement().addList(SESSION_COOKIE).addList(CSRF_HEADER))
                .components(new Components()
                        .addSecuritySchemes(BEARER,
                                new SecurityScheme()
                                        .type(SecurityScheme.Type.HTTP)
                                        .scheme("bearer")
                                        .bearerFormat("Opaque")
                                        .description("Token từ `POST /api/auth/login|register` (hiệu lực 12 giờ, bị thu hồi khi logout). Miễn CSRF."))
                        .addSecuritySchemes(SESSION_COOKIE,
                                new SecurityScheme()
                                        .type(SecurityScheme.Type.APIKEY)
                                        .in(SecurityScheme.In.COOKIE)
                                        .name("SESSION")
                                        .description("Cookie phiên HttpOnly do server cấp khi login/register (trình duyệt tự gửi; không nhập tay). Phải đi kèm `X-XSRF-TOKEN` cho yêu cầu ghi."))
                        .addSecuritySchemes(CSRF_HEADER,
                                new SecurityScheme()
                                        .type(SecurityScheme.Type.APIKEY)
                                        .in(SecurityScheme.In.HEADER)
                                        .name("X-XSRF-TOKEN")
                                        .description("Giá trị `token` của `GET /api/auth/csrf` (cùng cookie `SESSION`). Bắt buộc cho POST/PUT/PATCH/DELETE khi xác thực bằng cookie.")));
    }
}
