package com.budgetbuddy.controller;

import com.budgetbuddy.dto.SplitSummaryDto;
import com.budgetbuddy.dto.TripExpenseDto;
import com.budgetbuddy.dto.TripExpenseRequest;
import com.budgetbuddy.service.CurrentUserResolver;
import com.budgetbuddy.service.TripExpenseService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;

@RestController
@RequestMapping("/api/trips/{tripId}")
@Tag(name = "7. Trip Expenses & Split Bill", description = "Khoản chi của chuyến đi, chia tiền theo thành viên, ảnh hóa đơn và đề xuất thanh toán")
public class TripExpenseController {

    private final TripExpenseService tripExpenseService;
    private final CurrentUserResolver currentUserResolver;

    public TripExpenseController(TripExpenseService tripExpenseService, CurrentUserResolver currentUserResolver) {
        this.tripExpenseService = tripExpenseService;
        this.currentUserResolver = currentUserResolver;
    }

    @GetMapping("/expenses")
    @Operation(summary = "Danh sách khoản chi của chuyến đi")
    public ResponseEntity<List<TripExpenseDto>> list(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer tripId) {
        Integer uid = currentUserResolver.resolve(authHeader);
        return ResponseEntity.ok(tripExpenseService.list(tripId, uid));
    }

    @PostMapping("/expenses")
    @Operation(summary = "Thêm khoản chi (có thể kèm ảnh hóa đơn base64)")
    public ResponseEntity<TripExpenseDto> create(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer tripId,
            @Valid @RequestBody TripExpenseRequest request) {
        Integer uid = currentUserResolver.resolve(authHeader);
        return ResponseEntity.status(HttpStatus.CREATED).body(tripExpenseService.create(tripId, uid, request));
    }

    @PutMapping("/expenses/{expenseId}")
    @Operation(summary = "Sửa khoản chi (người tạo hoặc chủ chuyến đi)")
    public ResponseEntity<TripExpenseDto> update(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer tripId,
            @PathVariable Integer expenseId,
            @Valid @RequestBody TripExpenseRequest request) {
        Integer uid = currentUserResolver.resolve(authHeader);
        return ResponseEntity.ok(tripExpenseService.update(tripId, expenseId, uid, request));
    }

    @DeleteMapping("/expenses/{expenseId}")
    @Operation(summary = "Xóa khoản chi (người tạo hoặc chủ chuyến đi)")
    public ResponseEntity<Void> delete(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer tripId,
            @PathVariable Integer expenseId) {
        Integer uid = currentUserResolver.resolve(authHeader);
        tripExpenseService.delete(tripId, expenseId, uid);
        return ResponseEntity.noContent().build();
    }

    @GetMapping("/split-summary")
    @Operation(summary = "Tổng kết chia tiền: ai đã trả, phần phải chịu, số dư và các khoản cần thanh toán")
    public ResponseEntity<SplitSummaryDto> splitSummary(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer tripId) {
        Integer uid = currentUserResolver.resolve(authHeader);
        return ResponseEntity.ok(tripExpenseService.splitSummary(tripId, uid));
    }
}
