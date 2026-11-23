package com.budgetbuddy.controller;

import com.budgetbuddy.dto.CategoryDto;
import com.budgetbuddy.service.AuthService;
import com.budgetbuddy.service.CategoryService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.Parameter;
import io.swagger.v3.oas.annotations.responses.ApiResponse;
import io.swagger.v3.oas.annotations.tags.Tag;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;

@RestController
@RequestMapping("/api/categories")
@Tag(name = "5. Categories", description = "Quản lý danh mục thu chi (mặc định hệ thống và danh mục tùy chỉnh của người dùng)")
public class CategoryController {

    private final CategoryService categoryService;
    private final AuthService authService;

    public CategoryController(CategoryService categoryService, AuthService authService) {
        this.categoryService = categoryService;
        this.authService = authService;
    }

    @GetMapping
    @Operation(summary = "Lấy danh sách danh mục thu/chi hiển thị cho người dùng", description = "Bao gồm các danh mục mặc định của hệ thống và danh mục cá nhân của người dùng.")
    @ApiResponse(responseCode = "200", description = "Danh sách danh mục")
    @ApiResponse(responseCode = "401", description = "Chưa xác thực người dùng")
    public ResponseEntity<List<CategoryDto>> getCategories(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @Parameter(description = "ID người dùng (nếu không truyền token)") @RequestParam(value = "userId", required = false) Integer userIdParam
    ) {
        Integer userId = null;
        // 1. Check active HTTP session (PostgreSQL-persisted session for browser/Flutter Web)
        org.springframework.web.context.request.RequestAttributes attrs =
                org.springframework.web.context.request.RequestContextHolder.getRequestAttributes();
        if (attrs instanceof org.springframework.web.context.request.ServletRequestAttributes servletAttrs) {
            jakarta.servlet.http.HttpSession session = servletAttrs.getRequest().getSession(false);
            if (session != null && session.getAttribute(AuthController.SESSION_USER_ID_KEY) instanceof Integer uid) {
                userId = uid;
            }
        }

        if (userId == null && authHeader != null && !authHeader.isBlank()) {
            String token = authHeader.startsWith("Bearer ") ? authHeader.substring(7).trim() : authHeader.trim();
            userId = authService.getUserIdByToken(token);
            if (userId == null) {
                return ResponseEntity.status(HttpStatus.UNAUTHORIZED).build();
            }
        } else if (userId == null && userIdParam != null) {
            userId = userIdParam;
        } else if (userId == null) {
            return ResponseEntity.status(HttpStatus.UNAUTHORIZED).build();
        }

        List<CategoryDto> categories = categoryService.getVisibleCategories(userId);
        return ResponseEntity.ok(categories);
    }
}

