package com.budgetbuddy.controller;

import com.budgetbuddy.dto.AuthResponse;
import com.budgetbuddy.dto.LoginRequest;
import com.budgetbuddy.dto.RegisterRequest;
import com.budgetbuddy.entity.UserEntity;
import com.budgetbuddy.service.AuthService;
import com.budgetbuddy.service.PushSubscriptionService;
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
    public ResponseEntity<Void> logout(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @RequestParam(value = "deviceToken", required = false) String deviceToken,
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
    public ResponseEntity<AuthResponse> login(
            @Valid @RequestBody LoginRequest request,
            HttpServletRequest httpRequest
    ) {
        AuthResponse response = authService.login(request);
        bindHttpSession(httpRequest, response.getUser());
        return ResponseEntity.ok(response);
    }

    @PostMapping("/register")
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
    public ResponseEntity<AuthResponse.UserDto> getCurrentUser(
            HttpServletRequest httpRequest,
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader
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
