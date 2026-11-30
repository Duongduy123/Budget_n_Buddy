package com.budgetbuddy.transaction;

import com.budgetbuddy.alert.AlertEvaluationJobEnqueueService;
import com.budgetbuddy.budget.BudgetEntity;
import com.budgetbuddy.budget.BudgetRepository;
import com.budgetbuddy.category.CategoryEntity;
import com.budgetbuddy.category.CategoryRepository;
import com.budgetbuddy.transaction.dto.FinancialAnalyticsDto;
import com.budgetbuddy.wallet.WalletEntity;
import com.budgetbuddy.wallet.WalletRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.mockito.Mockito;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyInt;
import static org.mockito.Mockito.*;

class TransactionWalletAnalyticsTest {

    private TransactionRepository txRepo;
    private CategoryRepository catRepo;
    private AlertEvaluationJobEnqueueService jobEnqueueService;
    private WalletRepository walletRepo;
    private BudgetRepository budgetRepo;
    private TransactionService txService;

    @BeforeEach
    void setUp() {
        txRepo = Mockito.mock(TransactionRepository.class);
        catRepo = Mockito.mock(CategoryRepository.class);
        jobEnqueueService = Mockito.mock(AlertEvaluationJobEnqueueService.class);
        walletRepo = Mockito.mock(WalletRepository.class);
        budgetRepo = Mockito.mock(BudgetRepository.class);

        txService = new TransactionService(
                txRepo, catRepo, null, null, jobEnqueueService, null, walletRepo, budgetRepo
        );
    }

    @Test
    @DisplayName("createTransaction deducts wallet balance and deleteTransaction restores it")
    void testWalletBalanceSyncOnTransactionLifecycle() {
        WalletEntity wallet = new WalletEntity(1, "MoMo", "E_WALLET", "MOMO", 500000L, "VND", true, "**** 8842", true);
        wallet.setId(9);

        when(catRepo.findById(1)).thenReturn(Optional.of(new CategoryEntity(1, null, "Ăn uống", null, null, true)));
        when(walletRepo.findByIdAndUserId(9, 1)).thenReturn(Optional.of(wallet));
        when(walletRepo.findLockedByIdAndUserId(9, 1)).thenReturn(Optional.of(wallet));
        when(txRepo.save(any(TransactionEntity.class))).thenAnswer(inv -> {
            TransactionEntity e = inv.getArgument(0);
            e.setId(100);
            return e;
        });

        TransactionEntity tx = new TransactionEntity(1, 1, 75000L, LocalDateTime.now(), "Phở", "MANUAL", null);
        tx.setWalletId(9);
        TransactionEntity saved = txService.createTransaction(tx);

        assertEquals(425000L, wallet.getBalance());

        when(txRepo.findById(100)).thenReturn(Optional.of(saved));
        when(txRepo.findLockedById(100)).thenReturn(Optional.of(saved));
        txService.deleteTransaction(100);
        assertEquals(500000L, wallet.getBalance());
    }

    @Test
    @DisplayName("getFinancialAnalytics aggregates monthly trends, category percentages, and wallet totals")
    void testFinancialAnalytics() {
        when(txRepo.sumAmountByUserIdAndDateRange(anyInt(), any(), any())).thenReturn(600000L);
        when(budgetRepo.findByUserIdAndMonth(anyInt(), any())).thenReturn(Optional.of(new BudgetEntity(1, LocalDate.now().withDayOfMonth(1), 2000000L, List.of())));
        when(catRepo.findAll()).thenReturn(List.of(new CategoryEntity(1, null, "Ăn uống", null, null, true)));
        when(txRepo.sumAmountByCategoryAndDateRange(anyInt(), any(), any())).thenReturn(List.<Object[]>of(new Object[]{1, 600000L}));
        when(txRepo.findByUserIdAndDateRange(anyInt(), any(), any())).thenReturn(List.of(
                new TransactionEntity(1, 1, 600000L, LocalDateTime.now(), "Ăn tối", "MANUAL", null)
        ));
        when(walletRepo.findByUserIdOrderByIsDefaultDescIdAsc(1)).thenReturn(List.of(
                new WalletEntity(1, "Cash", "CASH", "MANUAL", 1200000L, "VND", false, null, true)
        ));

        FinancialAnalyticsDto analytics = txService.getFinancialAnalytics(1, 3);
        assertEquals(600000L, analytics.getTotalSpendingCurrentMonth());
        assertEquals(2000000L, analytics.getTotalBudgetCurrentMonth());
        assertEquals(1200000L, analytics.getTotalWalletBalance());
        assertEquals(3, analytics.getMonthlyTrend().size());
        assertEquals(1, analytics.getCategoryBreakdown().size());
        assertEquals(100.0, analytics.getCategoryBreakdown().get(0).getPercentage());
    }
}

