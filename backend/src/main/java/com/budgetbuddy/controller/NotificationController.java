package com.budgetbuddy.controller;

import com.budgetbuddy.dto.NotificationDto;
import com.budgetbuddy.dto.UnreadCountDto;
import com.budgetbuddy.service.AuthService;
import com.budgetbuddy.service.NotificationService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.Parameter;
import io.swagger.v3.oas.annotations.responses.ApiResponse;
import io.swagger.v3.oas.annotations.tags.Tag;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api/notifications")
@Tag(name = "7. Notifications & Alerts", description = "Quản lý thông báo trong ứng dụng (in-app alerts, vượt ngưỡng ngân sách)")
public class NotificationController {

    private final NotificationService notificationService;
    private final AuthService authService;

    public NotificationController(NotificationService notificationService, AuthService authService) {
        this.notificationService = notificationService;
        this.authService = authService;
    }

    /**
     * Lists all notifications for the authenticated user in deterministic descending order.
     */
    @GetMapping
    @Operation(summary = "Lấy danh sách tất cả thông báo của người dùng")
    @ApiResponse(responseCode = "200", description = "Danh sách thông báo")
    public ResponseEntity<List<NotificationDto>> listNotifications(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader
    ) {
        Integer currentUserId = resolveAuthenticatedUserId(authHeader);
        List<NotificationDto> notifications = notificationService.listNotificationsForUser(currentUserId);
        return ResponseEntity.ok(notifications);
    }

    /**
     * Returns the count of unread notifications for the authenticated user.
     */
    @GetMapping("/unread-count")
    @Operation(summary = "Đếm số lượng thông báo chưa đọc")
    @ApiResponse(responseCode = "200", description = "Số lượng thông báo chưa đọc")
    public ResponseEntity<UnreadCountDto> getUnreadCount(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader
    ) {
        Integer currentUserId = resolveAuthenticatedUserId(authHeader);
        long count = notificationService.getUnreadCount(currentUserId);
        return ResponseEntity.ok(new UnreadCountDto(count));
    }

    /**
     * Retrieves an individual notification by ID, validating ownership.
     */
    @GetMapping("/{id}")
    @Operation(summary = "Lấy chi tiết một thông báo theo ID")
    @ApiResponse(responseCode = "200", description = "Chi tiết thông báo")
    public ResponseEntity<NotificationDto> getNotificationById(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @Parameter(description = "ID thông báo") @PathVariable Integer id
    ) {
        Integer currentUserId = resolveAuthenticatedUserId(authHeader);
        NotificationDto notification = notificationService.getNotificationById(id, currentUserId);
        return ResponseEntity.ok(notification);
    }

    /**
     * Marks an individual notification as read.
     * Accessible via both PATCH and PUT for HTTP client flexibility.
     */
    @RequestMapping(value = "/{id}/read", method = {RequestMethod.PATCH, RequestMethod.PUT})
    @Operation(summary = "Đánh dấu một thông báo là đã đọc")
    public ResponseEntity<NotificationDto> markAsRead(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @Parameter(description = "ID thông báo") @PathVariable Integer id
    ) {
        Integer currentUserId = resolveAuthenticatedUserId(authHeader);
        NotificationDto updated = notificationService.markAsRead(id, currentUserId);
        return ResponseEntity.ok(updated);
    }

    /**
     * Marks all unread notifications as read for the authenticated user.
     */
    @RequestMapping(value = "/read-all", method = {RequestMethod.PATCH, RequestMethod.PUT})
    @Operation(summary = "Đánh dấu tất cả thông báo là đã đọc")
    public ResponseEntity<Map<String, Object>> markAllAsRead(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader
    ) {
        Integer currentUserId = resolveAuthenticatedUserId(authHeader);
        int updated = notificationService.markAllAsRead(currentUserId);
        return ResponseEntity.ok(Map.of("updatedCount", updated));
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

