package com.budgetbuddy.category;

import com.budgetbuddy.auth.AuthService;
import com.budgetbuddy.category.dto.CategoryDto;
import com.budgetbuddy.common.security.AuthenticatedUserResolver;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.Parameter;
import io.swagger.v3.oas.annotations.responses.ApiResponse;
import io.swagger.v3.oas.annotations.tags.Tag;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

import java.util.List;

@RestController
@RequestMapping("/api/categories")
@Tag(name = "5. Categories", description = "Quản lý danh mục thu chi (mặc định hệ thống và danh mục tùy chỉnh của người dùng)")
public class CategoryController {

    private final CategoryService categoryService;
    private final AuthenticatedUserResolver userResolver;

    public CategoryController(CategoryService categoryService, AuthService authService) {
        this(categoryService, new AuthenticatedUserResolver(authService));
    }

    @Autowired
    public CategoryController(CategoryService categoryService, AuthenticatedUserResolver userResolver) {
        this.categoryService = categoryService;
        this.userResolver = userResolver;
    }

    @GetMapping
    @Operation(summary = "Lấy danh sách danh mục thu/chi hiển thị cho người dùng", description = "Bao gồm các danh mục mặc định của hệ thống và danh mục cá nhân của người dùng.")
    @ApiResponse(responseCode = "200", description = "Danh sách danh mục")
    @ApiResponse(responseCode = "401", description = "Chưa xác thực người dùng")
    public ResponseEntity<List<CategoryDto>> getCategories(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @Parameter(description = "ID người dùng (nếu không truyền token)") @RequestParam(value = "userId", required = false) Integer userIdParam
    ) {
        Integer userId;
        try {
            userId = userResolver.resolveUserIdOrFallback(authHeader, userIdParam);
        } catch (ResponseStatusException ex) {
            return ResponseEntity.status(HttpStatus.UNAUTHORIZED).build();
        }
        return ResponseEntity.ok(categoryService.getVisibleCategories(userId));
    }

    @PostMapping
    @Operation(summary = "Tạo danh mục tùy chỉnh mới cho người dùng")
    @ApiResponse(responseCode = "201", description = "Tạo danh mục thành công")
    public ResponseEntity<CategoryDto> createCategory(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @RequestBody CategoryDto request
    ) {
        Integer userId = userResolver.requireUserId(authHeader);
        return ResponseEntity.status(HttpStatus.CREATED).body(categoryService.createCategory(userId, request));
    }

    @PutMapping("/{id}")
    @Operation(summary = "Cập nhật danh mục tùy chỉnh của người dùng")
    @ApiResponse(responseCode = "200", description = "Cập nhật thành công")
    public ResponseEntity<CategoryDto> updateCategory(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer id,
            @RequestBody CategoryDto request
    ) {
        Integer userId = userResolver.requireUserId(authHeader);
        return ResponseEntity.ok(categoryService.updateCategory(userId, id, request));
    }

    @DeleteMapping("/{id}")
    @Operation(summary = "Xóa danh mục tùy chỉnh của người dùng")
    @ApiResponse(responseCode = "204", description = "Xóa thành công")
    public ResponseEntity<Void> deleteCategory(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer id
    ) {
        Integer userId = userResolver.requireUserId(authHeader);
        categoryService.deleteCategory(userId, id);
        return ResponseEntity.noContent().build();
    }
}
