package com.budgetbuddy.config;

import com.budgetbuddy.entity.*;
import com.budgetbuddy.repository.*;
import org.springframework.boot.CommandLineRunner;
import org.springframework.core.annotation.Order;
import org.springframework.stereotype.Component;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;

@Component
@Order(1)
public class DataInitializer implements CommandLineRunner {

    private final UserRepository userRepository;
    private final TransactionRepository transactionRepository;
    private final BudgetRepository budgetRepository;
    private final TripRepository tripRepository;
    private final TripExpenseRepository tripExpenseRepository;
    private final SavingsGoalRepository savingsGoalRepository;

    public DataInitializer(UserRepository userRepository,
                           TransactionRepository transactionRepository,
                           BudgetRepository budgetRepository,
                           TripRepository tripRepository,
                           TripExpenseRepository tripExpenseRepository,
                           SavingsGoalRepository savingsGoalRepository) {
        this.userRepository = userRepository;
        this.transactionRepository = transactionRepository;
        this.budgetRepository = budgetRepository;
        this.tripRepository = tripRepository;
        this.tripExpenseRepository = tripExpenseRepository;
        this.savingsGoalRepository = savingsGoalRepository;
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
        seedTripsAndSplitwise();
        seedSavingsGoals();
    }

    private void seedTripsAndSplitwise() {
        if (tripRepository.count() > 0) return;

        TripEntity trip = new TripEntity(
                "trip-dalat-2026",
                "Chuyến đi Đà Lạt 4N3Đ",
                "demo_user_001",
                LocalDate.now().minusDays(5),
                LocalDate.now().minusDays(1),
                12000000L,
                "Chuyến du lịch khám phá Đà Lạt cùng nhóm bạn thân",
                LocalDateTime.now().minusDays(10)
        );

        TripMemberEntity m1 = new TripMemberEntity(trip, "demo_user_001", "Demo User", "demo@budgetbuddy.vn", true);
        TripMemberEntity m2 = new TripMemberEntity(trip, "test_user_002", "Nguyễn Văn An", "an@budgetbuddy.vn", false);
        TripMemberEntity m3 = new TripMemberEntity(trip, "user_003", "Trần Thị Bình", "binh@gmail.com", false);
        TripMemberEntity m4 = new TripMemberEntity(trip, "user_004", "Lê Hoàng Long", "long@gmail.com", false);
        trip.setMembers(List.of(m1, m2, m3, m4));

        TripEntity savedTrip = tripRepository.save(trip);

        TripExpenseEntity e1 = new TripExpenseEntity(
                "te-001",
                savedTrip,
                "Homestay Đà Lạt Villa (3 đêm)",
                3600000L,
                "hotel",
                "demo_user_001",
                "Demo User",
                "[\"demo_user_001\",\"test_user_002\",\"user_003\",\"user_004\"]",
                null,
                LocalDateTime.now().minusDays(4)
        );

        TripExpenseEntity e2 = new TripExpenseEntity(
                "te-002",
                savedTrip,
                "Lẩu gà lá é Tao Ngộ",
                800000L,
                "dining",
                "test_user_002",
                "Nguyễn Văn An",
                "[\"demo_user_001\",\"test_user_002\",\"user_003\",\"user_004\"]",
                null,
                LocalDateTime.now().minusDays(3)
        );

        TripExpenseEntity e3 = new TripExpenseEntity(
                "te-003",
                savedTrip,
                "Thuê xe máy 4 chiếc (3 ngày)",
                1800000L,
                "transport",
                "user_003",
                "Trần Thị Bình",
                "[\"demo_user_001\",\"test_user_002\",\"user_003\",\"user_004\"]",
                null,
                LocalDateTime.now().minusDays(3)
        );

        tripExpenseRepository.saveAll(List.of(e1, e2, e3));
    }

    private void seedSavingsGoals() {
        if (savingsGoalRepository.count() > 0) return;

        SavingsGoalEntity g1 = new SavingsGoalEntity(
                "goal-001",
                "demo_user_001",
                "Quỹ khẩn cấp (3 tháng)",
                30000000L,
                18500000L,
                LocalDate.now().plusMonths(6),
                "Khẩn cấp",
                "shield",
                "#10B981",
                LocalDateTime.now().minusMonths(2)
        );

        SavingsGoalEntity g2 = new SavingsGoalEntity(
                "goal-002",
                "demo_user_001",
                "Mua Laptop Mới",
                25000000L,
                15000000L,
                LocalDate.now().plusMonths(3),
                "Thiết bị",
                "laptop",
                "#4F46E5",
                LocalDateTime.now().minusMonths(1)
        );

        SavingsGoalEntity g3 = new SavingsGoalEntity(
                "goal-003",
                "demo_user_001",
                "Du lịch Nhật Bản",
                45000000L,
                8200000L,
                LocalDate.now().plusMonths(10),
                "Du lịch",
                "flight",
                "#F59E0B",
                LocalDateTime.now().minusWeeks(2)
        );

        savingsGoalRepository.saveAll(List.of(g1, g2, g3));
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
