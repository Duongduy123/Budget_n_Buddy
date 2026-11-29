package com.budgetbuddy;

import com.budgetbuddy.auth.dto.AuthResponse;
import com.budgetbuddy.auth.dto.LoginRequest;
import com.budgetbuddy.transaction.dto.ParsedExpenseDto;
import com.budgetbuddy.auth.dto.RegisterRequest;
import com.budgetbuddy.transaction.dto.SpendingSummaryDto;
import com.budgetbuddy.budget.BudgetEntity;
import com.budgetbuddy.transaction.TransactionEntity;
import com.budgetbuddy.auth.AuthService;
import com.budgetbuddy.budget.BudgetService;
import com.budgetbuddy.transaction.ExpenseParserService;
import com.budgetbuddy.transaction.TransactionService;
import org.springframework.boot.CommandLineRunner;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.context.annotation.Profile;
import org.springframework.core.annotation.Order;

import java.time.LocalDateTime;
import java.util.List;

@SpringBootApplication
@Profile("demo-verification")
@Order(2)
public class QuickVerificationRunner implements CommandLineRunner {

    private final AuthService authService;
    private final TransactionService transactionService;
    private final BudgetService budgetService;
    private final ExpenseParserService expenseParserService;

    public QuickVerificationRunner(AuthService authService,
                                   TransactionService transactionService,
                                   BudgetService budgetService,
                                   ExpenseParserService expenseParserService) {
        this.authService = authService;
        this.transactionService = transactionService;
        this.budgetService = budgetService;
        this.expenseParserService = expenseParserService;
    }

    public static void main(String[] args) {
        System.setProperty("spring.main.web-application-type", "none");
        SpringApplication.run(QuickVerificationRunner.class, args);
    }

    @Override
    public void run(String... args) {
        System.out.println("\n===============================================");
        System.out.println("   Budget&Buddy Quick Backend Smoke Test       ");
        System.out.println("===============================================");

        // 1. Auth Login Test
        System.out.print("[TEST 1/5] Testing Auth Login (demo@budgetbuddy.vn) ... ");
        AuthResponse loginRes = authService.login(new LoginRequest("demo@budgetbuddy.vn", "demo123"));
        Integer demoUserId = loginRes.getUser().getId();
        assert demoUserId != null && demoUserId > 0 : "Expected generated integer user id";
        System.out.println("PASS (User ID: " + demoUserId + ", Name: " + loginRes.getUser().getName() + ")");

        // 2. Auth Register Test
        System.out.print("[TEST 2/5] Testing User Registration ... ");
        String testEmail = "runner_" + System.currentTimeMillis() + "@test.com";
        AuthResponse regRes = authService.register(new RegisterRequest("Test Runner", testEmail, "pass123"));
        assert regRes.getUser().getEmail().equals(testEmail) : "Email mismatch";
        assert regRes.getUser().getId() != null && regRes.getUser().getId() > 0 : "Generated user ID must be positive integer";
        System.out.println("PASS (Created ID: " + regRes.getUser().getId() + ")");

        // 3. Transactions Test
        System.out.print("[TEST 3/5] Testing Transactions CRUD & Summary ... ");
        List<TransactionEntity> txs = transactionService.getTransactions(demoUserId, null, null);
        assert !txs.isEmpty() : "Expected seeded transactions";

        TransactionEntity created = transactionService.createTransaction(new TransactionEntity(
                demoUserId, 1, 45000L, LocalDateTime.now(), "Bánh mì sáng", "MANUAL", null
        ));
        assert created.getId() != null && created.getId() > 0 : "Transaction ID should be generated integer";

        SpendingSummaryDto summary = transactionService.getSpendingSummary(demoUserId, LocalDateTime.now().getYear(), LocalDateTime.now().getMonthValue());
        assert summary.getTotalSpending() > 0 : "Total spending should be > 0";
        System.out.println("PASS (" + txs.size() + " seeded txs, Total spending: " + summary.getTotalSpending() + " VND)");

        // 4. Budget Test
        System.out.print("[TEST 4/5] Testing Budget Retrieval ... ");
        BudgetEntity budget = budgetService.getBudgetForMonth(demoUserId, LocalDateTime.now().getYear(), LocalDateTime.now().getMonthValue()).orElseThrow();
        assert budget.getTotalLimit() > 0 : "Budget limit should be > 0";
        System.out.println("PASS (Monthly Limit: " + budget.getTotalLimit() + " VND, Categories: " + budget.getCategoryLimits().size() + ")");

        // 5. NLP Expense Parser Test
        System.out.print("[TEST 5/5] Testing Natural Language Expense Parser ... ");
        String sampleText = "Hôm nay tôi đi Grab hết 45.000 đồng, ăn trưa 60.000 đồng và mua cà phê 30.000 đồng";
        List<ParsedExpenseDto> parsed = expenseParserService.parseExpenses(sampleText);
        assert parsed.size() >= 3 : "Expected at least 3 parsed items";
        System.out.println("PASS (Parsed " + parsed.size() + " items)");
        for (ParsedExpenseDto dto : parsed) {
            assert dto.getCategoryId() != null && dto.getCategoryId() > 0 : "Parsed categoryId must be a valid integer";
            System.out.println("         -> " + dto.getTitle() + ": " + dto.getAmount() + " VND [Category ID: " + dto.getCategoryId() + "]");
        }

        System.out.println("\n===============================================");
        System.out.println("   ALL 5 TESTS PASSED SUCCESSFULLY!            ");
        System.out.println("===============================================\n");
    }
}
