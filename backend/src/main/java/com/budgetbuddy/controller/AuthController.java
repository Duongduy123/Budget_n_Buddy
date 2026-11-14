package com.budgetbuddy.controller;

import com.budgetbuddy.dto.AuthResponse;
import com.budgetbuddy.dto.LoginRequest;
import com.budgetbuddy.dto.RegisterRequest;
import com.budgetbuddy.entity.UserEntity;
import com.budgetbuddy.service.AuthService;
import com.budgetbuddy.service.PushSubscriptionService;
import jakarta.validation.Valid;
import org.springframework.http.HttpHeaders;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.Map;

@RestController
@RequestMapping("/api/auth")
public class AuthController {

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
     * Note: Subscription revocation is transactional in PostgreSQL, while session state is
     * maintained in AuthService's ConcurrentHashMap (no multi-resource 2PC transaction claimed).
     * If database operations fail, an exception is thrown and success is not reported.
     */
    @PostMapping("/logout")
    public ResponseEntity<Void> logout(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @RequestParam(value = "deviceToken", required = false) String deviceToken
    ) {
        if (authHeader != null && !authHeader.isBlank()) {
            String token = authHeader.startsWith("Bearer ") ? authHeader.substring(7).trim() : authHeader.trim();
            Integer userId = authService.getUserIdByToken(token);
            if (userId != null) {
                if (deviceToken != null && !deviceToken.isBlank()) {
                    pushSubscriptionService.revokeSubscriptionByToken(userId, deviceToken);
                }
                authService.revokeToken(token);
            }
        }
        return ResponseEntity.noContent().build();
    }

    @PostMapping("/login")
    public ResponseEntity<AuthResponse> login(@Valid @RequestBody LoginRequest request) {
        AuthResponse response = authService.login(request);
        return ResponseEntity.ok(response);
    }

    @PostMapping("/register")
    public ResponseEntity<AuthResponse> register(@Valid @RequestBody RegisterRequest request) {
        AuthResponse response = authService.register(request);
        return ResponseEntity.ok(response);
    }

    @GetMapping("/users/{id}")
    public ResponseEntity<?> getUser(@PathVariable Integer id) {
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
    public ResponseEntity<AuthResponse.UserDto> updateUser(
            @PathVariable Integer id,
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
}
