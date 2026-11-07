package com.budgetbuddy.config;

import com.budgetbuddy.entity.BudgetEntity;
import com.budgetbuddy.entity.CategoryLimitEntity;
import com.budgetbuddy.entity.TransactionEntity;
import com.budgetbuddy.entity.UserEntity;
import com.budgetbuddy.repository.BudgetRepository;
import com.budgetbuddy.repository.TransactionRepository;
import com.budgetbuddy.repository.UserRepository;
import org.springframework.boot.CommandLineRunner;
import org.springframework.core.annotation.Order;
import org.springframework.stereotype.Component;

import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;

@Component
@Order(1)
public class DataInitializer implements CommandLineRunner {

    private final UserRepository userRepository;
    private final TransactionRepository transactionRepository;
    private final BudgetRepository budgetRepository;

    public DataInitializer(UserRepository userRepository,
                           TransactionRepository transactionRepository,
                           BudgetRepository budgetRepository) {
        this.userRepository = userRepository;
        this.transactionRepository = transactionRepository;
        this.budgetRepository = budgetRepository;
    }

    @Override
    public void run(String... args) {
        if (userRepository.count() == 0) {
            seedUsers();
        }
        if (transactionRepository.count() == 0) {
            seedTransactions();
        }
        if (budgetRepository.count() == 0) {
            seedBudgets();
        }
    }

    private void seedUsers() {
        UserEntity demoUser = new UserEntity(
                "demo_user_001",
                "Nguyễn Văn A",
                "demo@budgetbuddy.vn",
                "demo123",
                "VND",
                true,
                true,
                LocalDateTime.of(2024, 1, 15, 0, 0)
        );

        UserEntity testUser = new UserEntity(
                "test_user_002",
                "Trần Thị B",
                "test@budgetbuddy.vn",
                "test123",
                "VND",
                false,
                true,
                LocalDateTime.of(2024, 3, 1, 0, 0)
        );

        userRepository.saveAll(List.of(demoUser, testUser));
    }

    private void seedTransactions() {
        LocalDateTime now = LocalDateTime.now();
        String userId = "demo_user_001";

        List<TransactionEntity> list = List.of(
                new TransactionEntity("seed_tx_001", userId, "cat_food", 45000, now.minusDays(1), "Grab", null, "Ví MoMo", now.minusDays(1), null),
                new TransactionEntity("seed_tx_002", userId, "cat_food", 60000, now.minusDays(1), "Ăn trưa văn phòng", null, "Tiền mặt", now.minusDays(1), null),
                new TransactionEntity("seed_tx_003", userId, "cat_food", 30000, now.minusDays(1), "Cà phê", null, "Tiền mặt", now.minusDays(1), null),
                new TransactionEntity("seed_tx_004", userId, "cat_transport", 85000, now.minusDays(2), "Xăng xe", null, "Chuyển khoản", now.minusDays(2), null),
                new TransactionEntity("seed_tx_005", userId, "cat_food", 120000, now.minusDays(2), "Ăn tối gia đình", "Nhà hàng Phở Hà Nội", "Thẻ tín dụng", now.minusDays(2), null),
                new TransactionEntity("seed_tx_006", userId, "cat_shopping", 350000, now.minusDays(3), "Mua quần áo", "Uniqlo", "Thẻ tín dụng", now.minusDays(3), null),
                new TransactionEntity("seed_tx_007", userId, "cat_groceries", 280000, now.minusDays(4), "Siêu thị VinMart", null, "Ví MoMo", now.minusDays(4), null),
                new TransactionEntity("seed_tx_008", userId, "cat_entertainment", 150000, now.minusDays(5), "Xem phim", "CGV", "Ví MoMo", now.minusDays(5), null),
                new TransactionEntity("seed_tx_009", userId, "cat_utilities", 320000, now.minusDays(6), "Hóa đơn điện", null, "Chuyển khoản", now.minusDays(6), null)
        );

        transactionRepository.saveAll(list);
    }

    private void seedBudgets() {
        LocalDateTime now = LocalDateTime.now();
        String userId = "demo_user_001";

        List<CategoryLimitEntity> limits = new ArrayList<>(List.of(
                new CategoryLimitEntity("cat_food", 3000000),
                new CategoryLimitEntity("cat_transport", 1000000),
                new CategoryLimitEntity("cat_shopping", 1500000),
                new CategoryLimitEntity("cat_utilities", 1000000),
                new CategoryLimitEntity("cat_groceries", 2000000)
        ));

        BudgetEntity currentMonthBudget = new BudgetEntity(
                "seed_budget_current",
                userId,
                now.getYear(),
                now.getMonthValue(),
                10000000, // 10,000,000 VND
                limits,
                now,
                null
        );

        budgetRepository.save(currentMonthBudget);
    }
}
