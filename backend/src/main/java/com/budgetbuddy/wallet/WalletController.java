package com.budgetbuddy.wallet;

import com.budgetbuddy.common.security.AuthenticatedUserResolver;
import com.budgetbuddy.wallet.dto.CreateWalletRequest;
import com.budgetbuddy.wallet.dto.UpdateWalletRequest;
import com.budgetbuddy.wallet.dto.WalletDto;
import com.budgetbuddy.wallet.dto.WalletTransferRequest;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.Parameter;
import io.swagger.v3.oas.annotations.responses.ApiResponse;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api/wallets")
@Tag(name = "12. Wallets & Integrations", description = "Quản lý ví tiền mặt, tài khoản ngân hàng và liên kết ví điện tử (CRUD & chuyển tiền)")
public class WalletController {

    private final WalletService walletService;
    private final AuthenticatedUserResolver userResolver;

    public WalletController(WalletService walletService, AuthenticatedUserResolver userResolver) {
        this.walletService = walletService;
        this.userResolver = userResolver;
    }

    @GetMapping
    @Operation(summary = "Lấy danh sách ví của người dùng")
    @ApiResponse(responseCode = "200", description = "Danh sách ví")
    public ResponseEntity<List<WalletDto>> listWallets(
            @Parameter(description = "Bearer Token xác thực") @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @RequestParam(value = "userId", required = false) Integer userIdParam
    ) {
        Integer userId = userResolver.resolveUserIdOrFallback(authHeader, userIdParam);
        return ResponseEntity.ok(walletService.listWallets(userId));
    }

    @GetMapping("/summary")
    @Operation(summary = "Tổng số dư tất cả các ví của người dùng")
    public ResponseEntity<Map<String, Object>> getWalletSummary(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @RequestParam(value = "userId", required = false) Integer userIdParam
    ) {
        Integer userId = userResolver.resolveUserIdOrFallback(authHeader, userIdParam);
        List<WalletDto> wallets = walletService.listWallets(userId);
        long total = walletService.getTotalBalance(userId);
        return ResponseEntity.ok(Map.of(
                "totalBalance", total,
                "walletCount", wallets.size(),
                "wallets", wallets
        ));
    }

    @GetMapping("/{id}")
    @Operation(summary = "Lấy chi tiết một ví theo ID")
    public ResponseEntity<WalletDto> getWallet(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer id,
            @RequestParam(value = "userId", required = false) Integer userIdParam
    ) {
        Integer userId = userResolver.resolveUserIdOrFallback(authHeader, userIdParam);
        return ResponseEntity.ok(walletService.getWallet(userId, id));
    }

    @PostMapping
    @Operation(summary = "Tạo ví mới hoặc tích hợp liên kết ví điện tử / ngân hàng")
    @ApiResponse(responseCode = "201", description = "Tạo ví thành công")
    public ResponseEntity<WalletDto> createWallet(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @RequestParam(value = "userId", required = false) Integer userIdParam,
            @Valid @RequestBody CreateWalletRequest request
    ) {
        Integer userId = userResolver.resolveUserIdOrFallback(authHeader, userIdParam);
        return ResponseEntity.status(HttpStatus.CREATED).body(walletService.createWallet(userId, request));
    }

    @PutMapping("/{id}")
    @Operation(summary = "Cập nhật thông tin hoặc số dư ví")
    public ResponseEntity<WalletDto> updateWallet(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer id,
            @RequestParam(value = "userId", required = false) Integer userIdParam,
            @RequestBody UpdateWalletRequest request
    ) {
        Integer userId = userResolver.resolveUserIdOrFallback(authHeader, userIdParam);
        return ResponseEntity.ok(walletService.updateWallet(userId, id, request));
    }

    @PostMapping("/{id}/sync")
    @Operation(summary = "Đồng bộ ví liên kết ngoài")
    public ResponseEntity<WalletDto> syncWallet(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer id,
            @RequestParam(value = "userId", required = false) Integer userIdParam
    ) {
        Integer userId = userResolver.resolveUserIdOrFallback(authHeader, userIdParam);
        return ResponseEntity.ok(walletService.syncLinkedWallet(userId, id));
    }

    @DeleteMapping("/{id}")
    @Operation(summary = "Xóa / hủy liên kết ví")
    @ApiResponse(responseCode = "204", description = "Xóa ví thành công")
    public ResponseEntity<Void> deleteWallet(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @PathVariable Integer id,
            @RequestParam(value = "userId", required = false) Integer userIdParam
    ) {
        Integer userId = userResolver.resolveUserIdOrFallback(authHeader, userIdParam);
        walletService.deleteWallet(userId, id);
        return ResponseEntity.noContent().build();
    }

    @PostMapping("/transfer")
    @Operation(summary = "Chuyển tiền nội bộ giữa 2 ví")
    public ResponseEntity<List<WalletDto>> transfer(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authHeader,
            @RequestParam(value = "userId", required = false) Integer userIdParam,
            @Valid @RequestBody WalletTransferRequest request
    ) {
        Integer userId = userResolver.resolveUserIdOrFallback(authHeader, userIdParam);
        return ResponseEntity.ok(walletService.transfer(userId, request));
    }
}

