package com.budgetbuddy.wallet;

import com.budgetbuddy.wallet.dto.CreateWalletRequest;
import com.budgetbuddy.wallet.dto.UpdateWalletRequest;
import com.budgetbuddy.wallet.dto.WalletDto;
import com.budgetbuddy.wallet.dto.WalletTransferRequest;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.mockito.Mockito;

import java.util.List;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

class WalletServiceTest {

    private WalletRepository walletRepository;
    private WalletService walletService;

    @BeforeEach
    void setUp() {
        walletRepository = Mockito.mock(WalletRepository.class);
        walletService = new WalletService(walletRepository);
    }

    @Test
    @DisplayName("createWallet masks account number and sets first wallet as default")
    void testCreateWalletMasksAccountAndSetsDefault() {
        when(walletRepository.countByUserId(1)).thenReturn(0L);
        when(walletRepository.findByUserIdOrderByIsDefaultDescIdAsc(1)).thenReturn(List.of());
        when(walletRepository.save(any(WalletEntity.class))).thenAnswer(inv -> {
            WalletEntity e = inv.getArgument(0);
            e.setId(10);
            return e;
        });

        CreateWalletRequest req = new CreateWalletRequest();
        req.setName("Ví MoMo");
        req.setWalletType("E_WALLET");
        req.setProvider("momo");
        req.setBalance(500000L);
        req.setLinked(false);
        req.setMaskedAccount("0901238842");

        WalletDto dto = walletService.createWallet(1, req);
        assertEquals(10, dto.getId());
        assertEquals("MOMO", dto.getProvider());
        assertEquals("**** 8842", dto.getMaskedAccount());
        assertTrue(dto.isDefaultWallet());
        assertFalse(dto.isLinked());
        assertNull(dto.getLastSyncedAt());
    }

    @Test
    @DisplayName("transfer moves balance atomically between two user wallets")
    void testTransferBetweenWallets() {
        WalletEntity cash = new WalletEntity(1, "Tiền mặt", "CASH", "MANUAL", 1000000L, "VND", false, null, true);
        cash.setId(1);
        WalletEntity momo = new WalletEntity(1, "MoMo", "E_WALLET", "MOMO", 200000L, "VND", true, "**** 8842", false);
        momo.setId(2);

        when(walletRepository.findLockedByIdAndUserId(1, 1)).thenReturn(Optional.of(cash));
        when(walletRepository.findLockedByIdAndUserId(2, 1)).thenReturn(Optional.of(momo));
        when(walletRepository.save(any(WalletEntity.class))).thenAnswer(inv -> inv.getArgument(0));

        WalletTransferRequest req = new WalletTransferRequest();
        req.setFromWalletId(1);
        req.setToWalletId(2);
        req.setAmount(300000L);

        List<WalletDto> result = walletService.transfer(1, req);
        assertEquals(700000L, result.get(0).getBalance());
        assertEquals(500000L, result.get(1).getBalance());
        verify(walletRepository, times(2)).save(any(WalletEntity.class));
    }

    @Test
    @DisplayName("updateWallet rejects invalid wallet type")
    void testInvalidWalletTypeRejected() {
        WalletEntity cash = new WalletEntity(1, "Tiền mặt", "CASH", "MANUAL", 100000L, "VND", false, null, true);
        cash.setId(1);
        when(walletRepository.findLockedByIdAndUserId(1, 1)).thenReturn(Optional.of(cash));

        UpdateWalletRequest req = new UpdateWalletRequest();
        req.setWalletType("CRYPTO_INVALID");

        assertThrows(IllegalArgumentException.class, () -> walletService.updateWallet(1, 1, req));
    }
}

