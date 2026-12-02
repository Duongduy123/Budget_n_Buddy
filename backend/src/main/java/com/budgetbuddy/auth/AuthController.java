package com.budgetbuddy.auth;

import com.budgetbuddy.auth.dto.AuthResponse;
import com.budgetbuddy.auth.dto.ChangePasswordRequest;
import com.budgetbuddy.auth.dto.LoginRequest;
import com.budgetbuddy.auth.dto.RegisterRequest;
import com.budgetbuddy.auth.dto.UpdateUserRequest;
import com.budgetbuddy.common.security.AuthenticatedUserResolver;
import com.budgetbuddy.push.PushSubscriptionService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.Parameter;
import io.swagger.v3.oas.annotations.responses.ApiResponse;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpSession;
import jakarta.validation.Valid;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.context.SecurityContext;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.web.context.HttpSessionSecurityContextRepository;
import org.springframework.web.bind.annotation.*;

import java.util.Collections;
import java.util.Map;

@RestController
@RequestMapping("/api/auth")
@Tag(name = "1. Authentication & Profile", description = "Quản lý đăng ký, đăng nhập, phiên làm việc (Session) & hồ sơ người dùng (CRUD)")
public class AuthController {

    public static final String SESSION_USER_ID_KEY = "USER_ID";
    private static final String SESSION_BEARER_HASH_KEY = "ISSUED_BEARER_HASH";
    public static final int SESSION_IDLE_TIMEOUT_SECONDS = 15 * 60; // 15 minutes

    private final AuthService authService;
    private final PushSubscriptionService pushSubscriptionService;
    private final AuthenticatedUserResolver userResolver;
    private com.budgetbuddy.auth.avatar.AvatarService avatarService;

    /** Optional collaborator (setter-injected so the test-only constructors keep working). */
    @Autowired(required = false)
    public void setAvatarService(com.budgetbuddy.auth.avatar.AvatarService avatarService) {
        this.avatarService = avatarService;
    }

    public AuthController(AuthService authService, PushSubscriptionService pushSubscriptionService) {
        this(authService, pushSubscriptionService, new AuthenticatedUserResolver(authService));
    }

    @Autowired
    public AuthController(AuthService authService,
                          PushSubscriptionService pushSubscriptionService,
                          AuthenticatedUserResolver userResolver) {
        this.authService = authService;
        this.pushSubscriptionService = pushSubscriptionService;
        this.userResolver = userResolver;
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
        Integer authenticatedUserId = userResolver.requireUserId(authHeader);
        if (httpRequest != null) {
            HttpSession session = httpRequest.getSession(false);
            if (session != null) {
                if (authenticatedUserId.equals(session.getAttribute(SESSION_USER_ID_KEY))
                        && session.getAttribute(SESSION_BEARER_HASH_KEY) instanceof String hash) {
                    authService.revokeTokenHash(hash);
                }
                session.invalidate();
            }
        }
        if (authHeader != null) authService.revokeToken(userResolver.extractBearerToken(authHeader));
        SecurityContextHolder.clearContext();

        // 3. Revoke push subscription if deviceToken was supplied
        if (authenticatedUserId != null && deviceToken != null && !deviceToken.isBlank()) {
            pushSubscriptionService.revokeSubscriptionByToken(authenticatedUserId, deviceToken);
        }

        return ResponseEntity.noContent().build();
    }

    @GetMapping("/csrf")
    public Map<String, String> csrf(org.springframework.security.web.csrf.CsrfToken token) {
        return Map.of("token", token.getToken(), "headerName", token.getHeaderName());
    }

    @PostMapping("/login")
    @Operation(summary = "Đăng nhập", description = "Xác thực email và mật khẩu, trả về thông tin người dùng kèm Bearer token.")
    @ApiResponse(responseCode = "200", description = "Đăng nhập thành công")
    @ApiResponse(responseCode = "401", description = "Sai email hoặc mật khẩu")
    public ResponseEntity<AuthResponse> login(
            @Valid @RequestBody LoginRequest request,
            HttpServletRequest httpRequest
    ) {
        AuthResponse response;
        try {
            response = authService.login(request);
        } catch (IllegalArgumentException ex) {
            throw new org.springframework.web.server.ResponseStatusException(HttpStatus.UNAUTHORIZED, "Invalid email or password");
        }
        bindHttpSession(httpRequest, response.getUser(), response.getToken());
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
        bindHttpSession(httpRequest, response.getUser(), response.getToken());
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
        Integer userId = userResolver.requireUserId(authHeader);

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
        requireOwnProfile(id);
        return authService.getUserById(id)
                .map(user -> ResponseEntity.ok(authService.toUserDto(user)))
                .orElse(ResponseEntity.notFound().build());
    }

    @PutMapping("/me")
    @Operation(summary = "Cập nhật hồ sơ người dùng hiện tại")
    @ApiResponse(responseCode = "200", description = "Cập nhật thành công")
    public ResponseEntity<AuthResponse.UserDto> updateCurrentUser(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @RequestBody UpdateUserRequest request
    ) {
        Integer userId = userResolver.requireUserId(authHeader);
        UserEntity updated = authService.updateUser(userId, request);
        return ResponseEntity.ok(authService.toUserDto(updated));
    }

    @PutMapping("/users/{id}")
    @Operation(summary = "Cập nhật thông tin người dùng theo ID")
    @ApiResponse(responseCode = "200", description = "Cập nhật thành công")
    public ResponseEntity<AuthResponse.UserDto> updateUser(
            @Parameter(description = "User ID") @PathVariable Integer id,
            @RequestBody UpdateUserRequest request
    ) {
        requireOwnProfile(id);
        UserEntity updated = authService.updateUser(id, request);
        return ResponseEntity.ok(authService.toUserDto(updated));
    }

    @PutMapping("/users/{id}/password")
    @Operation(summary = "Đổi mật khẩu người dùng")
    @ApiResponse(responseCode = "200", description = "Đổi mật khẩu thành công")
    public ResponseEntity<Map<String, String>> changePassword(
            @Parameter(description = "User ID") @PathVariable Integer id,
            @Valid @RequestBody ChangePasswordRequest request
    ) {
        requireOwnProfile(id);
        authService.changePassword(id, request);
        return ResponseEntity.ok(Map.of("message", "Password updated successfully"));
    }

    @GetMapping("/users/{id}/closure-eligibility")
    public Map<String,Object> closureEligibility(@PathVariable Integer id) {
        requireOwnProfile(id);
        return authService.closureEligibility(id);
    }

    @DeleteMapping("/users/{id}")
    @Operation(summary = "Xóa tài khoản người dùng")
    @ApiResponse(responseCode = "204", description = "Xóa thành công")
    public ResponseEntity<Void> deleteUser(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @Parameter(description = "User ID") @PathVariable Integer id
    ) {
        Integer callerId = userResolver.requireUserId(authHeader);
        if (!callerId.equals(id)) {
            return ResponseEntity.status(HttpStatus.FORBIDDEN).build();
        }
        authService.deleteUser(id);
        if (avatarService != null) avatarService.purgeAfterClosure(id); // best effort, never throws
        return ResponseEntity.noContent().build();
    }

    private void requireOwnProfile(Integer id) {
        if (!userResolver.requireUserId(null).equals(id)) {
            throw new org.springframework.web.server.ResponseStatusException(HttpStatus.FORBIDDEN, "Private profile");
        }
    }

    private void bindHttpSession(HttpServletRequest httpRequest, AuthResponse.UserDto user, String bearerToken) {
        if (httpRequest == null || user == null) {
            return;
        }
        HttpSession session = httpRequest.getSession(true);
        httpRequest.changeSessionId();
        session.setMaxInactiveInterval(SESSION_IDLE_TIMEOUT_SECONDS);
        session.setAttribute(SESSION_USER_ID_KEY, user.getId());
        session.setAttribute(SESSION_BEARER_HASH_KEY, AuthService.tokenHash(bearerToken));

        UsernamePasswordAuthenticationToken authentication =
                new UsernamePasswordAuthenticationToken(user.getEmail(), null, Collections.emptyList());
        SecurityContext context = SecurityContextHolder.createEmptyContext();
        context.setAuthentication(authentication);
        SecurityContextHolder.setContext(context);
        session.setAttribute(HttpSessionSecurityContextRepository.SPRING_SECURITY_CONTEXT_KEY, context);
    }
}
