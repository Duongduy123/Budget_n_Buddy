package com.budgetbuddy.controller;

import com.budgetbuddy.entity.BudgetEntity;
import com.budgetbuddy.service.BudgetService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.Parameter;
import io.swagger.v3.oas.annotations.responses.ApiResponse;
import io.swagger.v3.oas.annotations.tags.Tag;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;

@RestController
@RequestMapping("/api/budgets")
@Tag(name = "3. Budgets", description = "Quản lý thiết lập và theo dõi ngân sách chi tiêu theo tháng và danh mục")
public class BudgetController {

    private final BudgetService budgetService;

    public BudgetController(BudgetService budgetService) {
        this.budgetService = budgetService;
    }

    @GetMapping
    @Operation(summary = "Lấy tất cả ngân sách của người dùng")
    @ApiResponse(responseCode = "200", description = "Danh sách ngân sách")
    public ResponseEntity<List<BudgetEntity>> getBudgets(
            @Parameter(description = "ID người dùng", required = true) @RequestParam Integer userId
    ) {
        return ResponseEntity.ok(budgetService.getBudgetsByUser(userId));
    }

    @GetMapping("/month")
    @Operation(summary = "Lấy ngân sách theo tháng cụ thể")
    @ApiResponse(responseCode = "200", description = "Tìm thấy ngân sách của tháng")
    @ApiResponse(responseCode = "204", description = "Chưa thiết lập ngân sách cho tháng này")
    public ResponseEntity<?> getBudgetForMonth(
            @Parameter(description = "ID người dùng", required = true) @RequestParam Integer userId,
            @Parameter(description = "Năm", required = true) @RequestParam int year,
            @Parameter(description = "Tháng (1-12)", required = true) @RequestParam int month
    ) {
        return budgetService.getBudgetForMonth(userId, year, month)
                .map(ResponseEntity::ok)
                .orElse(ResponseEntity.noContent().build());
    }

    @PostMapping
    @Operation(summary = "Tạo mới hoặc lưu ngân sách")
    @ApiResponse(responseCode = "201", description = "Lưu ngân sách thành công")
    public ResponseEntity<BudgetEntity> createOrUpdateBudget(@RequestBody BudgetEntity budget) {
        BudgetEntity saved = budgetService.saveBudget(budget);
        return ResponseEntity.status(HttpStatus.CREATED).body(saved);
    }

    @PutMapping("/{id}")
    @Operation(summary = "Cập nhật ngân sách theo ID")
    @ApiResponse(responseCode = "200", description = "Cập nhật thành công")
    public ResponseEntity<BudgetEntity> updateBudget(
            @Parameter(description = "ID ngân sách") @PathVariable Integer id,
            @RequestBody BudgetEntity budget
    ) {
        BudgetEntity updated = budgetService.updateBudget(id, budget);
        return ResponseEntity.ok(updated);
    }

    @DeleteMapping("/{id}")
    @Operation(summary = "Xóa ngân sách theo ID")
    @ApiResponse(responseCode = "204", description = "Xóa thành công")
    public ResponseEntity<Void> deleteBudget(@Parameter(description = "ID ngân sách") @PathVariable Integer id) {
        budgetService.deleteBudget(id);
        return ResponseEntity.noContent().build();
    }
}
