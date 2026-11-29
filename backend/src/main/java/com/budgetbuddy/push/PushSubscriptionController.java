package com.budgetbuddy.push;

import com.budgetbuddy.auth.AuthService;
import com.budgetbuddy.common.security.AuthenticatedUserResolver;
import com.budgetbuddy.push.dto.PushSubscriptionDto;
import com.budgetbuddy.push.dto.RegisterPushSubscriptionRequest;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.Parameter;
import io.swagger.v3.oas.annotations.responses.ApiResponse;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

import java.util.List;

@RestController
@RequestMapping("/api/push-subscriptions")
@Tag(name = "8. Push Subscriptions", description = "Quản lý đăng ký nhận thông báo đẩy qua Web Push (VAPID) và Mobile (FCM)")
public class PushSubscriptionController {

    private final PushSubscriptionService pushSubscriptionService;
    private final AuthenticatedUserResolver userResolver;

    public PushSubscriptionController(PushSubscriptionService pushSubscriptionService, AuthService authService) {
        this(pushSubscriptionService, new AuthenticatedUserResolver(authService));
    }

    @Autowired
    public PushSubscriptionController(PushSubscriptionService pushSubscriptionService, AuthenticatedUserResolver userResolver) {
        this.pushSubscriptionService = pushSubscriptionService;
        this.userResolver = userResolver;
    }

    @PostMapping
    @Operation(summary = "Đăng ký thiết bị nhận push notification", description = "Hỗ trợ Web Push VAPID keys hoặc FCM token.")
    @ApiResponse(responseCode = "201", description = "Đăng ký thành công")
    public ResponseEntity<PushSubscriptionDto> registerSubscription(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @Valid @RequestBody RegisterPushSubscriptionRequest request
    ) {
        Integer currentUserId = userResolver.requireUserId(authHeader);
        PushSubscriptionDto dto = pushSubscriptionService.registerSubscription(currentUserId, request);
        return ResponseEntity.status(HttpStatus.CREATED).body(dto);
    }

    @GetMapping
    @Operation(summary = "Lấy danh sách các subscription thiết bị của người dùng")
    @ApiResponse(responseCode = "200", description = "Danh sách push subscriptions")
    public ResponseEntity<List<PushSubscriptionDto>> listSubscriptions(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader
    ) {
        Integer currentUserId = userResolver.requireUserId(authHeader);
        return ResponseEntity.ok(pushSubscriptionService.listSubscriptionsForUser(currentUserId));
    }

    @DeleteMapping
    @Operation(summary = "Hủy đăng ký nhận push notification theo token hoặc endpoint")
    @ApiResponse(responseCode = "204", description = "Hủy đăng ký thành công")
    public ResponseEntity<Void> deleteSubscription(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @Parameter(description = "FCM token cần hủy") @RequestParam(value = "token", required = false) String token,
            @Parameter(description = "Web Push endpoint URL cần hủy") @RequestParam(value = "endpoint", required = false) String endpoint
    ) {
        Integer currentUserId = userResolver.requireUserId(authHeader);
        String targetToken = (token != null && !token.isBlank()) ? token.trim() : (endpoint != null ? endpoint.trim() : null);
        if (targetToken == null) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Either 'token' or 'endpoint' query parameter is required");
        }
        pushSubscriptionService.deleteSubscriptionByToken(currentUserId, targetToken);
        return ResponseEntity.noContent().build();
    }

    @DeleteMapping("/{id}")
    @Operation(summary = "Hủy đăng ký push notification theo ID subscription")
    @ApiResponse(responseCode = "204", description = "Hủy đăng ký thành công")
    public ResponseEntity<Void> deleteSubscriptionById(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @Parameter(description = "ID của push subscription") @PathVariable("id") Integer id
    ) {
        Integer currentUserId = userResolver.requireUserId(authHeader);
        pushSubscriptionService.deleteSubscriptionById(currentUserId, id);
        return ResponseEntity.noContent().build();
    }
}
