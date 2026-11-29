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

@Configuration
public class OpenApiConfig {

    @Bean
    public OpenAPI customOpenAPI() {
        final String securitySchemeName = "bearerAuth";
        return new OpenAPI()
                .info(new Info()
                        .title("Budget&Buddy REST API Explorer")
                        .version("1.0.0")
                        .description("### Tài liệu API tự động & Giao diện thử nghiệm tương tác (Interactive API Documentation)\n\n"
                                + "Hệ thống hỗ trợ kiểm thử trực tiếp các API của Budget&Buddy (Authentication & Profile, Wallets, Transactions & Analytics, Budgets, AI Mascot Buddy RAG, Categories, Event Budgets, Notifications, WebPush/FCM).\n\n"
                                + "**Hướng dẫn xác thực (Authorization):**\n"
                                + "1. Gọi API `POST /api/auth/login` hoặc `POST /api/auth/register` để lấy access token.\n"
                                + "2. Bấm nút **Authorize** (ổ khóa màu xanh phía trên bên phải).\n"
                                + "3. Nhập token vào ô value và bấm **Authorize**.\n"
                                + "4. Các endpoint yêu cầu đăng nhập sẽ tự động gắn Bearer Token vào header.")
                        .contact(new Contact()
                                .name("Budget&Buddy Dev Team")
                                .email("support@budgetbuddy.vn"))
                        .license(new License().name("Apache 2.0").url("https://springdoc.org")))
                .servers(List.of(
                        new Server().url("http://localhost:8081").description("Local Development Server")
                ))
                .addSecurityItem(new SecurityRequirement().addList(securitySchemeName))
                .components(new Components()
                        .addSecuritySchemes(securitySchemeName,
                                new SecurityScheme()
                                        .name(securitySchemeName)
                                        .type(SecurityScheme.Type.HTTP)
                                        .scheme("bearer")
                                        .bearerFormat("Opaque")
                                        .description("Nhập Bearer Token được trả về từ API Login/Register. Token có thời hạn và có thể bị thu hồi.")));
    }
}


