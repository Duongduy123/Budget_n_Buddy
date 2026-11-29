package com.budgetbuddy.notification;

import com.budgetbuddy.common.security.AuthenticatedUserResolver;
import com.budgetbuddy.auth.AuthService;
import com.budgetbuddy.notification.dto.NotificationDto;
import com.budgetbuddy.notification.dto.UnreadCountDto;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.Parameter;
import io.swagger.v3.oas.annotations.responses.ApiResponse;
import io.swagger.v3.oas.annotations.tags.Tag;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpHeaders;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api/notifications")
@Tag(name = "7. Notifications & Alerts", description = "Quản lý thông báo trong ứng dụng (in-app alerts, vượt ngưỡng ngân sách)")
public class NotificationController {

    private final NotificationService notificationService;
    private final AuthenticatedUserResolver userResolver;

    public NotificationController(NotificationService notificationService, AuthService authService) {
        this(notificationService, new AuthenticatedUserResolver(authService));
    }

    @Autowired
    public NotificationController(NotificationService notificationService, AuthenticatedUserResolver userResolver) {
        this.notificationService = notificationService;
        this.userResolver = userResolver;
    }

    @GetMapping
    @Operation(summary = "Lấy danh sách tất cả thông báo của người dùng")
    @ApiResponse(responseCode = "200", description = "Danh sách thông báo")
    public ResponseEntity<List<NotificationDto>> listNotifications(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader
    ) {
        Integer currentUserId = userResolver.requireUserId(authHeader);
        return ResponseEntity.ok(notificationService.listNotificationsForUser(currentUserId));
    }

    @GetMapping("/unread-count")
    @Operation(summary = "Đếm số lượng thông báo chưa đọc")
    @ApiResponse(responseCode = "200", description = "Số lượng thông báo chưa đọc")
    public ResponseEntity<UnreadCountDto> getUnreadCount(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader
    ) {
        Integer currentUserId = userResolver.requireUserId(authHeader);
        return ResponseEntity.ok(new UnreadCountDto(notificationService.getUnreadCount(currentUserId)));
    }

    @GetMapping("/{id}")
    @Operation(summary = "Lấy chi tiết một thông báo theo ID")
    @ApiResponse(responseCode = "200", description = "Chi tiết thông báo")
    public ResponseEntity<NotificationDto> getNotificationById(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @Parameter(description = "ID thông báo") @PathVariable Integer id
    ) {
        Integer currentUserId = userResolver.requireUserId(authHeader);
        return ResponseEntity.ok(notificationService.getNotificationById(id, currentUserId));
    }

    @RequestMapping(value = "/{id}/read", method = {RequestMethod.PATCH, RequestMethod.PUT})
    @Operation(summary = "Đánh dấu một thông báo là đã đọc")
    public ResponseEntity<NotificationDto> markAsRead(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @Parameter(description = "ID thông báo") @PathVariable Integer id
    ) {
        Integer currentUserId = userResolver.requireUserId(authHeader);
        return ResponseEntity.ok(notificationService.markAsRead(id, currentUserId));
    }

    @RequestMapping(value = "/read-all", method = {RequestMethod.PATCH, RequestMethod.PUT})
    @Operation(summary = "Đánh dấu tất cả thông báo là đã đọc")
    public ResponseEntity<Map<String, Object>> markAllAsRead(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader
    ) {
        Integer currentUserId = userResolver.requireUserId(authHeader);
        int updated = notificationService.markAllAsRead(currentUserId);
        return ResponseEntity.ok(Map.of("updatedCount", updated));
    }
}
