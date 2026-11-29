package com.budgetbuddy.transaction;

import com.budgetbuddy.transaction.dto.FinancialAnalyticsDto;
import com.budgetbuddy.transaction.dto.SpendingSummaryDto;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.Parameter;
import io.swagger.v3.oas.annotations.responses.ApiResponse;
import io.swagger.v3.oas.annotations.tags.Tag;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.time.LocalDateTime;
import java.util.List;

@RestController
@RequestMapping("/api/transactions")
@Tag(name = "2. Transactions", description = "Quản lý giao dịch thu / chi, tra cứu theo khoảng thời gian và thống kê chi tiêu")
public class TransactionController {

    private final TransactionService transactionService;

    public TransactionController(TransactionService transactionService) {
        this.transactionService = transactionService;
    }

    @GetMapping
    @Operation(summary = "Lấy danh sách giao dịch", description = "Lọc giao dịch theo userId, năm/tháng hoặc khoảng thời gian bắt đầu - kết thúc.")
    @ApiResponse(responseCode = "200", description = "Danh sách giao dịch")
    public ResponseEntity<List<TransactionEntity>> getTransactions(
            @Parameter(description = "ID người dùng", required = true) @RequestParam Integer userId,
            @Parameter(description = "Năm cần lọc (ví dụ: 2026)") @RequestParam(required = false) Integer year,
            @Parameter(description = "Tháng cần lọc (1-12)") @RequestParam(required = false) Integer month,
            @Parameter(description = "Thời điểm bắt đầu (ISO DATE_TIME)") @RequestParam(required = false) @org.springframework.format.annotation.DateTimeFormat(iso = org.springframework.format.annotation.DateTimeFormat.ISO.DATE_TIME) LocalDateTime startDate,
            @Parameter(description = "Thời điểm kết thúc (ISO DATE_TIME)") @RequestParam(required = false) @org.springframework.format.annotation.DateTimeFormat(iso = org.springframework.format.annotation.DateTimeFormat.ISO.DATE_TIME) LocalDateTime endDate
    ) {
        userId = com.budgetbuddy.common.security.AuthenticatedUserResolver.currentUserId();
        if (startDate != null && endDate != null) {
            return ResponseEntity.ok(transactionService.getTransactionsByDateRange(userId, startDate, endDate));
        }
        List<TransactionEntity> list = transactionService.getTransactions(userId, year, month);
        return ResponseEntity.ok(list);
    }

    @GetMapping("/{id}")
    @Operation(summary = "Lấy chi tiết giao dịch theo ID")
    @ApiResponse(responseCode = "200", description = "Tìm thấy giao dịch")
    @ApiResponse(responseCode = "404", description = "Không tìm thấy giao dịch")
    public ResponseEntity<?> getTransactionById(@Parameter(description = "ID giao dịch") @PathVariable Integer id) {
        requireOwnedTransaction(id);
        return transactionService.getTransactionById(id)
                .map(ResponseEntity::ok)
                .orElse(ResponseEntity.notFound().build());
    }

    @PostMapping
    @Operation(summary = "Tạo giao dịch mới", description = "Thêm mới một khoản thu hoặc chi, tự động kích hoạt tính toán ngân sách và cảnh báo.")
    @ApiResponse(responseCode = "201", description = "Tạo giao dịch thành công")
    public ResponseEntity<TransactionEntity> createTransaction(@RequestBody TransactionEntity transaction) {
        transaction.setUserId(com.budgetbuddy.common.security.AuthenticatedUserResolver.currentUserId());
        transaction.setId(null);
        TransactionEntity created = transactionService.createTransaction(transaction);
        return ResponseEntity.status(HttpStatus.CREATED).body(created);
    }

    @PutMapping("/{id}")
    @Operation(summary = "Cập nhật giao dịch theo ID")
    @ApiResponse(responseCode = "200", description = "Cập nhật giao dịch thành công")
    public ResponseEntity<TransactionEntity> updateTransaction(
            @Parameter(description = "ID giao dịch") @PathVariable Integer id,
            @RequestBody TransactionEntity transaction
    ) {
        requireOwnedTransaction(id);
        transaction.setUserId(com.budgetbuddy.common.security.AuthenticatedUserResolver.currentUserId());
        TransactionEntity updated = transactionService.updateTransaction(id, transaction, com.budgetbuddy.common.security.AuthenticatedUserResolver.currentUserId());
        return ResponseEntity.ok(updated);
    }

    @DeleteMapping("/{id}")
    @Operation(summary = "Xóa giao dịch theo ID")
    @ApiResponse(responseCode = "204", description = "Xóa thành công")
    public ResponseEntity<Void> deleteTransaction(@Parameter(description = "ID giao dịch") @PathVariable Integer id) {
        transactionService.deleteTransaction(id, com.budgetbuddy.common.security.AuthenticatedUserResolver.currentUserId());
        return ResponseEntity.noContent().build();
    }

    @GetMapping("/summary")
    @Operation(summary = "Thống kê tổng quan chi tiêu theo tháng", description = "Trả về tổng thu, tổng chi, số dư và chi tiết theo từng danh mục trong tháng.")
    @ApiResponse(responseCode = "200", description = "Dữ liệu thống kê chi tiêu")
    public ResponseEntity<SpendingSummaryDto> getSpendingSummary(
            @Parameter(description = "ID người dùng", required = true) @RequestParam Integer userId,
            @Parameter(description = "Năm (ví dụ: 2026)", required = true) @RequestParam int year,
            @Parameter(description = "Tháng (1-12)", required = true) @RequestParam int month
    ) {
        userId = com.budgetbuddy.common.security.AuthenticatedUserResolver.currentUserId();
        SpendingSummaryDto summary = transactionService.getSpendingSummary(userId, year, month);
        return ResponseEntity.ok(summary);
    }

    @GetMapping("/analytics")
    @Operation(summary = "Phân tích và tổng hợp biểu đồ tài chính", description = "Trả về chuỗi chi tiêu/ngân sách theo nhiều tháng, phân bổ danh mục, chi tiêu theo ngày và số dư ví.")
    @ApiResponse(responseCode = "200", description = "Dữ liệu vẽ biểu đồ tài chính")
    public ResponseEntity<FinancialAnalyticsDto> getFinancialAnalytics(
            @Parameter(description = "ID người dùng", required = true) @RequestParam Integer userId,
            @Parameter(description = "Số tháng thống kê gần nhất (mặc định 6)") @RequestParam(defaultValue = "6") int months
    ) {
        return ResponseEntity.ok(transactionService.getFinancialAnalytics(com.budgetbuddy.common.security.AuthenticatedUserResolver.currentUserId(), months));
    }
    private void requireOwnedTransaction(Integer id) {
        TransactionEntity transaction = transactionService.getTransactionById(id)
                .orElseThrow(() -> new org.springframework.web.server.ResponseStatusException(HttpStatus.NOT_FOUND));
        if (!com.budgetbuddy.common.security.AuthenticatedUserResolver.currentUserId().equals(transaction.getUserId())) {
            throw new org.springframework.web.server.ResponseStatusException(HttpStatus.FORBIDDEN, "Private transaction");
        }
    }
}
