package com.budgetbuddy;

import com.budgetbuddy.auth.*;
import com.budgetbuddy.budget.*;
import com.budgetbuddy.category.*;
import com.budgetbuddy.transaction.*;
import com.budgetbuddy.wallet.*;
import com.budgetbuddy.wallet.dto.*;
import org.junit.jupiter.api.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.transaction.PlatformTransactionManager;
import java.time.*;
import java.util.*;
import java.util.concurrent.*;
import static org.junit.jupiter.api.Assertions.*;

@SpringBootTest(properties = {
    "spring.datasource.url=${BB_TEST_DB_URL:jdbc:postgresql://localhost:55432/bb_test}",
    "spring.datasource.username=${BB_TEST_DB_USER:bb_test}",
    "spring.datasource.password=${BB_TEST_DB_PASSWORD:bb_local_acceptance}",
    "budgetbuddy.alert-worker.enabled=false", "budgetbuddy.alert-worker.scheduler-enabled=false",
    "budgetbuddy.push.enabled=false", "budgetbuddy.push.worker-enabled=false", "budgetbuddy.ai.mode=simulated"
})
@ActiveProfiles("postgres")
class FinancialConsistencyPostgresTest {
    @Autowired UserRepository users;
    @Autowired CategoryRepository categories;
    @Autowired WalletService wallets;
    @Autowired WalletRepository walletRepository;
    @Autowired TransactionService expenses;
    @Autowired TransactionRepository expenseRepository;
    @Autowired BudgetService budgets;
    @Autowired BudgetRepository budgetRepository;
    @Autowired PlatformTransactionManager transactionManager;
    @Autowired org.springframework.jdbc.core.JdbcTemplate jdbc;
    Integer userId;
    Integer categoryId;

    @BeforeEach void createRealAccount() {
        userId = users.saveAndFlush(new UserEntity("Acceptance", UUID.randomUUID() + "@test.invalid", "test-hash")).getId();
        categoryId = categories.saveAndFlush(new CategoryEntity(userId, "Food", true)).getId();
    }

    private Integer wallet(long balance) {
        CreateWalletRequest request = new CreateWalletRequest();
        request.setName("Cash"); request.setBalance(balance); request.setCurrency("VND");
        return wallets.createWallet(userId, request).getId();
    }

    @Test void expenseEditIsAtomicAndPreservesIdentity() {
        Integer walletId = wallet(100000);
        TransactionEntity expense = new TransactionEntity(userId, categoryId, 45000L, LocalDateTime.of(2026, 11, 30, 23, 59));
        expense.setWalletId(walletId);
        Integer id = expenses.createTransaction(expense).getId();
        TransactionEntity update = new TransactionEntity(); update.setAmount(55000L);
        assertEquals(id, expenses.updateTransaction(id, update).getId());
        assertEquals(45000L, wallets.getWallet(userId, walletId).getBalance());
        assertEquals(55000L, expenses.getSpendingSummary(userId, 2026, 11).getTotalSpending());
        assertEquals(0L, expenses.getSpendingSummary(userId, 2026, 12).getTotalSpending());
        expenses.deleteTransaction(id);
        assertEquals(100000L, wallets.getWallet(userId, walletId).getBalance());
        assertThrows(NoSuchElementException.class, () -> expenses.deleteTransaction(id));
        assertEquals(100000L, wallets.getWallet(userId, walletId).getBalance());
    }

    @Test void budgetUpdatePreservesMissingAndClearsEmptyLimitsWithoutPartialMutation() {
        BudgetEntity original = new BudgetEntity(userId, LocalDate.of(2026,11,1), 1000000L,
                new ArrayList<>(List.of(new BudgetCategoryLimitEntity(categoryId, 500000L))));
        Integer id = budgets.saveBudget(original).getId();
        BudgetEntity omitted = new BudgetDto(null, null, null, null, 1100000L, null).toEntity(userId, false);
        budgets.updateBudget(id, omitted);
        new TransactionTemplate(transactionManager).execute(status -> {
            BudgetEntity reloaded = budgetRepository.findById(id).orElseThrow();
            assertEquals(LocalDate.of(2026,11,1), reloaded.getMonth());
            assertEquals(1, reloaded.getCategoryLimits().size());
            return null;
        });
        budgets.updateBudget(id, new BudgetDto(null,null,null,null,null,
                List.of(new BudgetCategoryLimitEntity(categoryId, 600000L))).toEntity(userId,false));
        new TransactionTemplate(transactionManager).execute(status -> {
            assertEquals(600000L, budgetRepository.findById(id).orElseThrow().getCategoryLimits().get(0).getLimit()); return null;
        });
        Integer other = users.saveAndFlush(new UserEntity("Other", UUID.randomUUID()+"@test.invalid", "hash")).getId();
        Integer foreignCategory = categories.saveAndFlush(new CategoryEntity(other, "Private", true)).getId();
        BudgetEntity invalid = new BudgetDto(null, null, null, null, 1200000L,
                List.of(new BudgetCategoryLimitEntity(foreignCategory, 100L))).toEntity(userId, false);
        assertThrows(SecurityException.class, () -> budgets.updateBudget(id, invalid));
        assertEquals(1100000L, budgetRepository.findById(id).orElseThrow().getTotalLimit());
        budgets.updateBudget(id, new BudgetDto(null,null,null,null,null,List.of()).toEntity(userId,false));
        new TransactionTemplate(transactionManager).execute(status -> {
            assertTrue(budgetRepository.findById(id).orElseThrow().getCategoryLimits().isEmpty()); return null;
        });
    }

    @Test void concurrentTransfersCannotSpendSameBalanceTwiceAndRetryIsIdempotent() throws Exception {
        Integer from = wallet(100000); Integer to = wallet(0);
        CountDownLatch start = new CountDownLatch(1);
        ExecutorService executor = Executors.newFixedThreadPool(2);
        try {
            List<Future<Boolean>> requests = new ArrayList<>();
            for (int index = 0; index < 2; index++) {
                final String key = "transfer-" + index;
                requests.add(executor.submit(() -> {
                    start.await();
                    WalletTransferRequest request = transfer(from, to, 70000, key);
                    try { wallets.transfer(userId, request); return true; }
                    catch (IllegalArgumentException ex) { return false; }
                }));
            }
            start.countDown();
            int successes = 0;
            for (Future<Boolean> result : requests) if (result.get(15, TimeUnit.SECONDS)) successes++;
            assertEquals(1, successes);
            assertEquals(30000L, wallets.getWallet(userId, from).getBalance());
            assertEquals(70000L, wallets.getWallet(userId, to).getBalance());
            assertEquals(0L, expenses.getSpendingSummary(userId, 2026, 11).getTotalSpending());
        } finally { executor.shutdownNow(); }
        Integer next = wallet(0);
        WalletTransferRequest retry = transfer(to, next, 10000, "retry");
        wallets.transfer(userId, retry); wallets.transfer(userId, retry);
        assertEquals(60000L, wallets.getWallet(userId, to).getBalance());
        assertEquals(10000L, wallets.getWallet(userId, next).getBalance());
    }

    @Test void unsupportedCurrencyCannotBeCreatedOrDebitedAsVnd() {
        CreateWalletRequest request = new CreateWalletRequest();
        request.setName("USD"); request.setCurrency("USD"); request.setBalance(100L);
        assertThrows(IllegalArgumentException.class, () -> wallets.createWallet(userId, request));
        // Historical foreign-currency wallets are preserved, but cannot fund a VND expense.
        Integer legacyId = walletRepository.saveAndFlush(new WalletEntity(userId,"Legacy USD","BANK","MANUAL",100L,"USD",false,null,false)).getId();
        TransactionEntity expense = new TransactionEntity(userId, categoryId, 10L, LocalDateTime.of(2026,11,1,12,0));
        expense.setWalletId(legacyId);
        assertThrows(IllegalArgumentException.class, () -> expenses.createTransaction(expense));
        assertEquals(100L, wallets.getWallet(userId, legacyId).getBalance());
        assertEquals(0L, wallets.getTotalBalance(userId));
    }

    private WalletTransferRequest transfer(Integer from, Integer to, long amount, String key) {
        WalletTransferRequest request = new WalletTransferRequest();
        request.setFromWalletId(from); request.setToWalletId(to); request.setAmount(amount); request.setIdempotencyKey(key);
        return request;
    }

    @Test void uncertainHistoricalBudgetIsFlaggedWithoutRewritingItsMonth() {
        Integer id = budgetRepository.saveAndFlush(new BudgetEntity(userId, LocalDate.of(1970, 1, 1), 1000000L)).getId();
        assertEquals(1, jdbc.queryForObject(
                "SELECT count(*) FROM financial_data_review WHERE issue = 'BUDGET_MONTH' AND resource_id = ? AND user_id = ?",
                Integer.class, id, userId));
        assertEquals(LocalDate.of(1970, 1, 1), budgetRepository.findById(id).orElseThrow().getMonth());
    }
}
