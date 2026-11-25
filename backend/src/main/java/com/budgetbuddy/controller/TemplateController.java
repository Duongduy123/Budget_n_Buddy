package com.budgetbuddy.controller;

import com.budgetbuddy.dto.TemplateDto;
import com.budgetbuddy.service.AuthService;
import com.budgetbuddy.service.TemplateService;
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

@RestController
@RequestMapping("/api/templates")
@Tag(name = "11. Activity Templates", description = "Quản lý mẫu chi tiêu nhanh (Expense Templates: mẫu mặc định hệ thống và mẫu cá nhân)")
public class TemplateController {

    private final TemplateService templateService;
    private final AuthService authService;

    public TemplateController(TemplateService templateService, AuthService authService) {
        this.templateService = templateService;
        this.authService = authService;
    }

    @GetMapping
    @Operation(summary = "Lấy danh sách mẫu chi tiêu hiển thị cho người dùng")
    @ApiResponse(responseCode = "200", description = "Danh sách mẫu chi tiêu")
    public ResponseEntity<List<TemplateDto>> getTemplates(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @Parameter(description = "User ID (tùy chọn)") @RequestParam(value = "userId", required = false) Integer userIdParam
    ) {
        Integer userId = resolveNullableUserId(authHeader, userIdParam);
        List<TemplateDto> list = templateService.getVisibleTemplates(userId);
        return ResponseEntity.ok(list);
    }

    @PostMapping
    @Operation(summary = "Tạo mẫu chi tiêu cá nhân mới")
    @ApiResponse(responseCode = "201", description = "Tạo mẫu thành công")
    public ResponseEntity<TemplateDto> createTemplate(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @RequestBody TemplateDto request
    ) {
        Integer currentUserId = resolveAuthenticatedUserId(authHeader);
        TemplateDto created = templateService.createTemplate(currentUserId, request);
        return ResponseEntity.status(HttpStatus.CREATED).body(created);
    }

    @PutMapping("/{id}")
    @Operation(summary = "Cập nhật mẫu chi tiêu cá nhân theo ID")
    @ApiResponse(responseCode = "200", description = "Cập nhật thành công")
    public ResponseEntity<TemplateDto> updateTemplate(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @Parameter(description = "ID mẫu chi tiêu") @PathVariable Integer id,
            @RequestBody TemplateDto request
    ) {
        Integer currentUserId = resolveAuthenticatedUserId(authHeader);
        TemplateDto updated = templateService.updateTemplate(currentUserId, id, request);
        return ResponseEntity.ok(updated);
    }

    @DeleteMapping("/{id}")
    @Operation(summary = "Xóa mẫu chi tiêu cá nhân theo ID")
    @ApiResponse(responseCode = "204", description = "Xóa thành công")
    public ResponseEntity<Void> deleteTemplate(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @Parameter(description = "ID mẫu chi tiêu") @PathVariable Integer id
    ) {
        Integer currentUserId = resolveAuthenticatedUserId(authHeader);
        templateService.deleteTemplate(currentUserId, id);
        return ResponseEntity.noContent().build();
    }

    // ── Security Authentication Resolver ──────────────────────────────────────

    private Integer resolveNullableUserId(String authHeader, Integer userIdParam) {
        try {
            return resolveAuthenticatedUserId(authHeader);
        } catch (Exception e) {
            return userIdParam;
        }
    }

    private Integer resolveAuthenticatedUserId(String authHeader) {
        // 1. Check active HTTP session
        org.springframework.web.context.request.RequestAttributes attrs =
                org.springframework.web.context.request.RequestContextHolder.getRequestAttributes();
        if (attrs instanceof org.springframework.web.context.request.ServletRequestAttributes servletAttrs) {
            jakarta.servlet.http.HttpSession session = servletAttrs.getRequest().getSession(false);
            if (session != null && session.getAttribute(AuthController.SESSION_USER_ID_KEY) instanceof Integer uid) {
                return uid;
            }
        }

        // 2. Fall back to Bearer token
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
