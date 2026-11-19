package com.budgetbuddy.controller;

import com.budgetbuddy.dto.PushSubscriptionDto;
import com.budgetbuddy.dto.RegisterPushSubscriptionRequest;
import com.budgetbuddy.service.AuthService;
import com.budgetbuddy.service.PushSubscriptionService;
import jakarta.validation.Valid;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

import java.util.List;

@RestController
@RequestMapping("/api/push-subscriptions")
public class PushSubscriptionController {

    private final PushSubscriptionService pushSubscriptionService;
    private final AuthService authService;

    public PushSubscriptionController(PushSubscriptionService pushSubscriptionService, AuthService authService) {
        this.pushSubscriptionService = pushSubscriptionService;
        this.authService = authService;
    }

    @PostMapping
    public ResponseEntity<PushSubscriptionDto> registerSubscription(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @Valid @RequestBody RegisterPushSubscriptionRequest request
    ) {
        Integer currentUserId = resolveAuthenticatedUserId(authHeader);
        PushSubscriptionDto dto = pushSubscriptionService.registerSubscription(currentUserId, request);
        return ResponseEntity.status(HttpStatus.CREATED).body(dto);
    }

    @GetMapping
    public ResponseEntity<List<PushSubscriptionDto>> listSubscriptions(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader
    ) {
        Integer currentUserId = resolveAuthenticatedUserId(authHeader);
        List<PushSubscriptionDto> list = pushSubscriptionService.listSubscriptionsForUser(currentUserId);
        return ResponseEntity.ok(list);
    }

    @DeleteMapping
    public ResponseEntity<Void> deleteSubscription(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @RequestParam(value = "token", required = false) String token,
            @RequestParam(value = "endpoint", required = false) String endpoint
    ) {
        Integer currentUserId = resolveAuthenticatedUserId(authHeader);
        String targetToken = (token != null && !token.isBlank()) ? token.trim() : (endpoint != null ? endpoint.trim() : null);
        if (targetToken == null) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Either 'token' or 'endpoint' query parameter is required");
        }
        pushSubscriptionService.deleteSubscriptionByToken(currentUserId, targetToken);
        return ResponseEntity.noContent().build();
    }

    @DeleteMapping("/{id}")
    public ResponseEntity<Void> deleteSubscriptionById(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable("id") Integer id
    ) {
        Integer currentUserId = resolveAuthenticatedUserId(authHeader);
        pushSubscriptionService.deleteSubscriptionById(currentUserId, id);
        return ResponseEntity.noContent().build();
    }

    // ── Security Authentication Resolver ──────────────────────────────────────

    private Integer resolveAuthenticatedUserId(String authHeader) {
        // 1. Check active HTTP session (PostgreSQL-persisted session for browser/Flutter Web)
        org.springframework.web.context.request.RequestAttributes attrs =
                org.springframework.web.context.request.RequestContextHolder.getRequestAttributes();
        if (attrs instanceof org.springframework.web.context.request.ServletRequestAttributes servletAttrs) {
            jakarta.servlet.http.HttpSession session = servletAttrs.getRequest().getSession(false);
            if (session != null && session.getAttribute(AuthController.SESSION_USER_ID_KEY) instanceof Integer uid) {
                return uid;
            }
        }

        // 2. Fall back to Bearer token (mobile apps & automated test suites)
        if (authHeader == null || authHeader.isBlank()) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Missing or empty Authorization header");
        }
        String token = authHeader.startsWith("Bearer ") ? authHeader.substring(7).trim() : authHeader.trim();
        Integer userId = authService.getUserIdByToken(token);
        if (userId == null) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Invalid or revoked bearer token");
        }
        return userId;
    }
}

