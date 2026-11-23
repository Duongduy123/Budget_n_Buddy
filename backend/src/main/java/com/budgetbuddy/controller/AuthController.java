package com.budgetbuddy.controller;

import com.budgetbuddy.dto.AuthResponse;
import com.budgetbuddy.dto.LoginRequest;
import com.budgetbuddy.dto.RegisterRequest;
import com.budgetbuddy.entity.UserEntity;
import com.budgetbuddy.service.AuthService;
import com.budgetbuddy.service.PushSubscriptionService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.Parameter;
import io.swagger.v3.oas.annotations.responses.ApiResponse;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpSession;
import jakarta.validation.Valid;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.context.SecurityContext;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.web.context.HttpSessionSecurityContextRepository;
import org.springframework.web.bind.annotation.*;

import java.util.Collections;

@RestController
@RequestMapping("/api/auth")
@Tag(name = "1. Authentication", description = "Quản lý đăng ký, đăng nhập, phiên làm việc (Session) & hồ sơ người dùng")
public class AuthController {

    public static final String SESSION_USER_ID_KEY = "USER_ID";
    public static final int SESSION_IDLE_TIMEOUT_SECONDS = 15 * 60; // 15 minutes

    private final AuthService authService;
    private final PushSubscriptionService pushSubscriptionService;

    public AuthController(AuthService authService, PushSubscriptionService pushSubscriptionService) {
        this.authService = authService;
        this.pushSubscriptionService = pushSubscriptionService;
    }

    /**
     * Authenticated logout endpoint.
     * Revokes device-specific push subscription from PostgreSQL if deviceToken is provided,
     * verifying ownership against the authenticated userId to preserve cross-user isolation.
     * Invalidates the active HTTP session from PostgreSQL and clears SecurityContext.
     */
    @PostMapping("/logout")
    @Operation(summary = "Đăng xuất tài khoản", description = "Hủy session trên server, thu hồi auth token và device push subscription nếu được cung cấp.")
    @ApiResponse(responseCode = "204", description = "Đăng xuất thành công")
    public ResponseEntity<Void> logout(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @Parameter(description = "Device token push notification cần thu hồi (tùy chọn)") @RequestParam(value = "deviceToken", required = false) String deviceToken,
            HttpServletRequest httpRequest
    ) {
        Integer authenticatedUserId = null;

        // 1. Check active HTTP session
        if (httpRequest != null) {
            HttpSession session = httpRequest.getSession(false);
            if (session != null) {
                Object uid = session.getAttribute(SESSION_USER_ID_KEY);
                if (uid instanceof Integer) {
                    authenticatedUserId = (Integer) uid;
                }
                session.invalidate();
            }
            SecurityContextHolder.clearContext();
        }

        // 2. Check Bearer token if session did not provide user
        if (authHeader != null && !authHeader.isBlank()) {
            String token = authHeader.startsWith("Bearer ") ? authHeader.substring(7).trim() : authHeader.trim();
            Integer tokenUserId = authService.getUserIdByToken(token);
            if (authenticatedUserId == null) {
                authenticatedUserId = tokenUserId;
            }
            authService.revokeToken(token);
        }

        // 3. Revoke push subscription if deviceToken was supplied
        if (authenticatedUserId != null && deviceToken != null && !deviceToken.isBlank()) {
            pushSubscriptionService.revokeSubscriptionByToken(authenticatedUserId, deviceToken);
        }

        return ResponseEntity.noContent().build();
    }

    @PostMapping("/login")
    @Operation(summary = "Đăng nhập", description = "Xác thực email và mật khẩu, trả về thông tin người dùng kèm Bearer JWT token.")
    @ApiResponse(responseCode = "200", description = "Đăng nhập thành công")
    @ApiResponse(responseCode = "401", description = "Sai email hoặc mật khẩu")
    public ResponseEntity<AuthResponse> login(
            @Valid @RequestBody LoginRequest request,
            HttpServletRequest httpRequest
    ) {
        AuthResponse response = authService.login(request);
        bindHttpSession(httpRequest, response.getUser());
        return ResponseEntity.ok(response);
    }

    @PostMapping("/register")
    @Operation(summary = "Đăng ký tài khoản mới", description = "Tạo tài khoản mới với email, mật khẩu và tên người dùng.")
    @ApiResponse(responseCode = "200", description = "Đăng ký thành công")
    @ApiResponse(responseCode = "400", description = "Dữ liệu đăng ký không hợp lệ hoặc email đã tồn tại")
    public ResponseEntity<AuthResponse> register(
            @Valid @RequestBody RegisterRequest request,
            HttpServletRequest httpRequest
    ) {
        AuthResponse response = authService.register(request);
        bindHttpSession(httpRequest, response.getUser());
        return ResponseEntity.ok(response);
    }

    /**
     * Session validation and current user endpoint.
     * Used by Flutter Web and devices upon page reload / app return to restore session
     * without requiring re-login if the session is still active (< 15 mins idle).
     */
    @GetMapping("/me")
    @Operation(summary = "Lấy thông tin người dùng hiện tại", description = "Kiểm tra phiên đăng nhập từ HTTP Session hoặc Bearer Token, khôi phục trạng thái đăng nhập khi F5 trình duyệt.")
    @ApiResponse(responseCode = "200", description = "Session hợp lệ, trả về User DTO")
    @ApiResponse(responseCode = "401", description = "Chưa đăng nhập hoặc session đã hết hạn")
    public ResponseEntity<AuthResponse.UserDto> getCurrentUser(
            HttpServletRequest httpRequest,
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader
    ) {
        Integer userId = null;

        if (httpRequest != null) {
            HttpSession session = httpRequest.getSession(false);
            if (session != null && session.getAttribute(SESSION_USER_ID_KEY) instanceof Integer) {
                userId = (Integer) session.getAttribute(SESSION_USER_ID_KEY);
            }
        }

        if (userId == null && authHeader != null && !authHeader.isBlank()) {
            String token = authHeader.startsWith("Bearer ") ? authHeader.substring(7).trim() : authHeader.trim();
            userId = authService.getUserIdByToken(token);
        }

        if (userId == null) {
            return ResponseEntity.status(HttpStatus.UNAUTHORIZED).build();
        }

        return authService.getUserById(userId)
                .map(user -> ResponseEntity.ok(new AuthResponse.UserDto(
                        user.getId(),
                        user.getName(),
                        user.getEmail(),
                        user.getAvatarUrl(),
                        user.getCurrency(),
                        user.isNotificationsEnabled(),
                        user.isBudgetAlertsEnabled()
                )))
                .orElse(ResponseEntity.status(HttpStatus.UNAUTHORIZED).build());
    }

    @GetMapping("/users/{id}")
    @Operation(summary = "Lấy thông tin người dùng theo ID")
    @ApiResponse(responseCode = "200", description = "Tìm thấy người dùng")
    @ApiResponse(responseCode = "404", description = "Không tìm thấy người dùng")
    public ResponseEntity<?> getUser(@Parameter(description = "User ID") @PathVariable Integer id) {
        return authService.getUserById(id)
                .map(user -> ResponseEntity.ok(new AuthResponse.UserDto(
                        user.getId(),
                        user.getName(),
                        user.getEmail(),
                        user.getAvatarUrl(),
                        user.getCurrency(),
                        user.isNotificationsEnabled(),
                        user.isBudgetAlertsEnabled()
                )))
                .orElse(ResponseEntity.notFound().build());
    }

    @PutMapping("/users/{id}")
    @Operation(summary = "Cập nhật thông tin người dùng theo ID")
    @ApiResponse(responseCode = "200", description = "Cập nhật thành công")
    public ResponseEntity<AuthResponse.UserDto> updateUser(
            @Parameter(description = "User ID") @PathVariable Integer id,
            @RequestBody com.budgetbuddy.dto.UpdateUserRequest request
    ) {
        UserEntity updated = authService.updateUser(id, request);
        return ResponseEntity.ok(new AuthResponse.UserDto(
                updated.getId(),
                updated.getName(),
                updated.getEmail(),
                updated.getAvatarUrl(),
                updated.getCurrency(),
                updated.isNotificationsEnabled(),
                updated.isBudgetAlertsEnabled()
        ));
    }

    private void bindHttpSession(HttpServletRequest httpRequest, AuthResponse.UserDto user) {
        if (httpRequest == null || user == null) {
            return;
        }
        HttpSession session = httpRequest.getSession(true);
        session.setMaxInactiveInterval(SESSION_IDLE_TIMEOUT_SECONDS);
        session.setAttribute(SESSION_USER_ID_KEY, user.getId());

        UsernamePasswordAuthenticationToken authentication =
                new UsernamePasswordAuthenticationToken(user.getEmail(), null, Collections.emptyList());
        SecurityContext context = SecurityContextHolder.createEmptyContext();
        context.setAuthentication(authentication);
        SecurityContextHolder.setContext(context);
        session.setAttribute(HttpSessionSecurityContextRepository.SPRING_SECURITY_CONTEXT_KEY, context);
    }
}
