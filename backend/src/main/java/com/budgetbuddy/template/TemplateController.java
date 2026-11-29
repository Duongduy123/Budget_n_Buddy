package com.budgetbuddy.template;

import com.budgetbuddy.auth.AuthService;
import com.budgetbuddy.common.security.AuthenticatedUserResolver;
import com.budgetbuddy.template.dto.TemplateDto;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.Parameter;
import io.swagger.v3.oas.annotations.responses.ApiResponse;
import io.swagger.v3.oas.annotations.tags.Tag;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;

@RestController
@RequestMapping("/api/templates")
@Tag(name = "11. Activity Templates", description = "Quản lý mẫu chi tiêu nhanh (Expense Templates: mẫu mặc định hệ thống và mẫu cá nhân)")
public class TemplateController {

    private final TemplateService templateService;
    private final AuthenticatedUserResolver userResolver;

    public TemplateController(TemplateService templateService, AuthService authService) {
        this(templateService, new AuthenticatedUserResolver(authService));
    }

    @Autowired
    public TemplateController(TemplateService templateService, AuthenticatedUserResolver userResolver) {
        this.templateService = templateService;
        this.userResolver = userResolver;
    }

    @GetMapping
    @Operation(summary = "Lấy danh sách mẫu chi tiêu hiển thị cho người dùng")
    @ApiResponse(responseCode = "200", description = "Danh sách mẫu chi tiêu")
    public ResponseEntity<List<TemplateDto>> getTemplates(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @Parameter(description = "User ID (tùy chọn)") @RequestParam(value = "userId", required = false) Integer userIdParam
    ) {
        Integer userId = userResolver.resolveOptionalUserId(authHeader, userIdParam);
        return ResponseEntity.ok(templateService.getVisibleTemplates(userId));
    }

    @PostMapping
    @Operation(summary = "Tạo mẫu chi tiêu cá nhân mới")
    @ApiResponse(responseCode = "201", description = "Tạo mẫu thành công")
    public ResponseEntity<TemplateDto> createTemplate(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @RequestBody TemplateDto request
    ) {
        Integer currentUserId = userResolver.requireUserId(authHeader);
        return ResponseEntity.status(HttpStatus.CREATED).body(templateService.createTemplate(currentUserId, request));
    }

    @PutMapping("/{id}")
    @Operation(summary = "Cập nhật mẫu chi tiêu cá nhân theo ID")
    @ApiResponse(responseCode = "200", description = "Cập nhật thành công")
    public ResponseEntity<TemplateDto> updateTemplate(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @Parameter(description = "ID mẫu chi tiêu") @PathVariable Integer id,
            @RequestBody TemplateDto request
    ) {
        Integer currentUserId = userResolver.requireUserId(authHeader);
        return ResponseEntity.ok(templateService.updateTemplate(currentUserId, id, request));
    }

    @DeleteMapping("/{id}")
    @Operation(summary = "Xóa mẫu chi tiêu cá nhân theo ID")
    @ApiResponse(responseCode = "204", description = "Xóa thành công")
    public ResponseEntity<Void> deleteTemplate(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @Parameter(description = "ID mẫu chi tiêu") @PathVariable Integer id
    ) {
        Integer currentUserId = userResolver.requireUserId(authHeader);
        templateService.deleteTemplate(currentUserId, id);
        return ResponseEntity.noContent().build();
    }
}
