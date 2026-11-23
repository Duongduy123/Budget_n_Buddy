package com.budgetbuddy.controller;

import com.budgetbuddy.dto.AmountRequest;
import com.budgetbuddy.dto.SavingsGoalDto;
import com.budgetbuddy.dto.SavingsGoalRequest;
import com.budgetbuddy.service.CurrentUserResolver;
import com.budgetbuddy.service.SavingsGoalService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.Parameter;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;

@RestController
@RequestMapping("/api/savings-goals")
@Tag(name = "8. Savings Goals", description = "Hũ tiết kiệm cá nhân: tạo mục tiêu, nạp/rút tiền, theo dõi tiến độ")
public class SavingsGoalController {

    private final SavingsGoalService savingsGoalService;
    private final CurrentUserResolver currentUserResolver;

    public SavingsGoalController(SavingsGoalService savingsGoalService, CurrentUserResolver currentUserResolver) {
        this.savingsGoalService = savingsGoalService;
        this.currentUserResolver = currentUserResolver;
    }

    @GetMapping
    @Operation(summary = "Danh sách hũ tiết kiệm của người dùng hiện tại")
    public ResponseEntity<List<SavingsGoalDto>> list(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader) {
        Integer uid = currentUserResolver.resolve(authHeader);
        return ResponseEntity.ok(savingsGoalService.list(uid).stream().map(SavingsGoalDto::fromEntity).toList());
    }

    @GetMapping("/{id}")
    @Operation(summary = "Chi tiết một hũ tiết kiệm")
    public ResponseEntity<SavingsGoalDto> get(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer id) {
        Integer uid = currentUserResolver.resolve(authHeader);
        return ResponseEntity.ok(SavingsGoalDto.fromEntity(savingsGoalService.get(id, uid)));
    }

    @PostMapping
    @Operation(summary = "Tạo hũ tiết kiệm mới")
    public ResponseEntity<SavingsGoalDto> create(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @Valid @RequestBody SavingsGoalRequest request) {
        Integer uid = currentUserResolver.resolve(authHeader);
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(SavingsGoalDto.fromEntity(savingsGoalService.create(uid, request)));
    }

    @PutMapping("/{id}")
    @Operation(summary = "Cập nhật hũ tiết kiệm")
    public ResponseEntity<SavingsGoalDto> update(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer id,
            @Valid @RequestBody SavingsGoalRequest request) {
        Integer uid = currentUserResolver.resolve(authHeader);
        return ResponseEntity.ok(SavingsGoalDto.fromEntity(savingsGoalService.update(id, uid, request)));
    }

    @PostMapping("/{id}/deposit")
    @Operation(summary = "Nạp tiền vào hũ")
    public ResponseEntity<SavingsGoalDto> deposit(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer id,
            @Valid @RequestBody AmountRequest request) {
        Integer uid = currentUserResolver.resolve(authHeader);
        return ResponseEntity.ok(SavingsGoalDto.fromEntity(savingsGoalService.deposit(id, uid, request.getAmount())));
    }

    @PostMapping("/{id}/withdraw")
    @Operation(summary = "Rút tiền khỏi hũ (không được rút quá số dư)")
    public ResponseEntity<SavingsGoalDto> withdraw(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer id,
            @Valid @RequestBody AmountRequest request) {
        Integer uid = currentUserResolver.resolve(authHeader);
        return ResponseEntity.ok(SavingsGoalDto.fromEntity(savingsGoalService.withdraw(id, uid, request.getAmount())));
    }

    @DeleteMapping("/{id}")
    @Operation(summary = "Xóa hũ tiết kiệm")
    public ResponseEntity<Void> delete(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer id) {
        Integer uid = currentUserResolver.resolve(authHeader);
        savingsGoalService.delete(id, uid);
        return ResponseEntity.noContent().build();
    }
}
