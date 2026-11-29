package com.budgetbuddy.config;

import com.budgetbuddy.budget.BudgetCategoryLimitEntity;
import com.budgetbuddy.budget.BudgetEntity;
import com.budgetbuddy.category.CategoryEntity;
import com.budgetbuddy.template.TemplateEntity;
import com.budgetbuddy.transaction.TransactionEntity;
import com.budgetbuddy.auth.UserEntity;
import com.budgetbuddy.budget.BudgetRepository;
import com.budgetbuddy.category.CategoryRepository;
import com.budgetbuddy.transaction.TransactionRepository;
import com.budgetbuddy.auth.UserRepository;
import com.budgetbuddy.template.TemplateRepository;
import com.budgetbuddy.wallet.WalletEntity;
import com.budgetbuddy.wallet.WalletRepository;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.CommandLineRunner;
import org.springframework.context.annotation.Profile;
import org.springframework.core.annotation.Order;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Component;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;

@Component
@Order(1)
@Profile("demo") // Development-only initialization guard
public class DataInitializer implements CommandLineRunner {

    private final UserRepository userRepository;
    private final CategoryRepository categoryRepository;
    private final TransactionRepository transactionRepository;
    private final BudgetRepository budgetRepository;
    private final TemplateRepository templateRepository;
    private final WalletRepository walletRepository;
    private final PasswordEncoder passwordEncoder;

    public DataInitializer(UserRepository userRepository,
                           CategoryRepository categoryRepository,
                           TransactionRepository transactionRepository,
                           BudgetRepository budgetRepository,
                           TemplateRepository templateRepository,
                           PasswordEncoder passwordEncoder) {
        this(userRepository, categoryRepository, transactionRepository, budgetRepository, templateRepository, null, passwordEncoder);
    }

    @Autowired
    public DataInitializer(UserRepository userRepository,
                           CategoryRepository categoryRepository,
                           TransactionRepository transactionRepository,
                           BudgetRepository budgetRepository,
                           TemplateRepository templateRepository,
                           @Autowired(required = false) WalletRepository walletRepository,
                           PasswordEncoder passwordEncoder) {
        this.userRepository = userRepository;
        this.categoryRepository = categoryRepository;
        this.transactionRepository = transactionRepository;
        this.budgetRepository = budgetRepository;
        this.templateRepository = templateRepository;
        this.walletRepository = walletRepository;
        this.passwordEncoder = passwordEncoder;
    }

    @Override
    public void run(String... args) {
        if (categoryRepository.count() == 0) {
            seedCategories();
        }
        if (userRepository.count() == 0) {
            seedUsers();
        }
        if (walletRepository != null && walletRepository.count() == 0) {
            seedWallets();
        }
        if (transactionRepository.count() == 0) {
            seedTransactions();
        }
        if (budgetRepository.count() == 0) {
            seedBudgets();
        }
        if (templateRepository.count() == 0) {
            seedTemplates();
        }
    }

    private void seedWallets() {
        UserEntity demo = userRepository.findByEmail("demo@budgetbuddy.vn").orElse(null);
        if (demo == null) return;
        walletRepository.saveAll(List.of(
                new WalletEntity(demo.getId(), "Ví tiền mặt", "CASH", "MANUAL", 1500000L, "VND", false, null, true),
                new WalletEntity(demo.getId(), "Ví MoMo", "E_WALLET", "MOMO", 2300000L, "VND", true, "0901238842", false),
                new WalletEntity(demo.getId(), "Techcombank", "BANK", "TECHCOMBANK", 8500000L, "VND", true, "190345678912", false)
        ));
    }

    private void seedTemplates() {
        Integer foodCatId = categoryRepository.findByUserIdIsNullAndName("Ăn uống").map(CategoryEntity::getId).orElse(1);
        Integer transportCatId = categoryRepository.findByUserIdIsNullAndName("Di chuyển").map(CategoryEntity::getId).orElse(2);
        Integer shoppingCatId = categoryRepository.findByUserIdIsNullAndName("Mua sắm").map(CategoryEntity::getId).orElse(3);
        Integer utilCatId = categoryRepository.findByUserIdIsNullAndName("Tiện ích").map(CategoryEntity::getId).orElse(6);
        Integer entCatId = categoryRepository.findByUserIdIsNullAndName("Giải trí").map(CategoryEntity::getId).orElse(5);

        List<com.budgetbuddy.template.TemplateEntity> defaults = List.of(
                new com.budgetbuddy.template.TemplateEntity(null, "Ăn trưa", foodCatId, 45000L, "Bữa trưa hàng ngày", "🍜", false),
                new com.budgetbuddy.template.TemplateEntity(null, "Cà phê", foodCatId, 35000L, "Cà phê sáng / gặp gỡ bạn bè", "☕", false),
                new com.budgetbuddy.template.TemplateEntity(null, "Đi chợ / Siêu thị", shoppingCatId, 200000L, "Mua thực phẩm / gia vị", "🛒", false),
                new com.budgetbuddy.template.TemplateEntity(null, "Đổ xăng", transportCatId, 50000L, "Đổ xăng xe máy", "⛽", false),
                new com.budgetbuddy.template.TemplateEntity(null, "Tiền điện nước", utilCatId, 500000L, "Hóa đơn sinh hoạt hàng tháng", "💡", false),
                new com.budgetbuddy.template.TemplateEntity(null, "Xem phim", entCatId, 120000L, "Vé xem phim cuối tuần", "🎬", false)
        );
        templateRepository.saveAll(defaults);
    }

    private void seedCategories() {
        List<CategoryEntity> list = List.of(
                new CategoryEntity("Ăn uống", true),
                new CategoryEntity("Di chuyển", true),
                new CategoryEntity("Mua sắm", true),
                new CategoryEntity("Thực phẩm", true),
                new CategoryEntity("Giải trí", true),
                new CategoryEntity("Tiện ích", true),
                new CategoryEntity("Giáo dục", true),
                new CategoryEntity("Sức khỏe", true),
                new CategoryEntity("Nhà ở", true),
                new CategoryEntity("Khác", true)
        );
        categoryRepository.saveAll(list);
    }

    private void seedUsers() {
        UserEntity demoUser = new UserEntity(
                "Nguyễn Văn A",
                "demo@budgetbuddy.vn",
                passwordEncoder.encode("demo123")
        );

        UserEntity testUser = new UserEntity(
                "Trần Thị B",
                "test@budgetbuddy.vn",
                passwordEncoder.encode("test123")
        );

        userRepository.saveAll(List.of(demoUser, testUser));
    }

    private void seedTransactions() {
        LocalDateTime now = LocalDateTime.now();
        UserEntity demo = userRepository.findByEmail("demo@budgetbuddy.vn").orElse(null);
        Integer userId = demo != null ? demo.getId() : 1;

        List<CategoryEntity> cats = categoryRepository.findAll();
        Integer catFood = !cats.isEmpty() ? cats.get(0).getId() : 1;
        Integer catTransport = cats.size() > 1 ? cats.get(1).getId() : 1;
        Integer catShopping = cats.size() > 2 ? cats.get(2).getId() : 1;
        Integer catGroceries = cats.size() > 3 ? cats.get(3).getId() : 1;
        Integer catEntertainment = cats.size() > 4 ? cats.get(4).getId() : 1;
        Integer catUtilities = cats.size() > 5 ? cats.get(5).getId() : 1;

        List<TransactionEntity> list = List.of(
                new TransactionEntity(userId, catFood, 45000L, now.minusDays(1), "Grab", "MANUAL", null),
                new TransactionEntity(userId, catFood, 60000L, now.minusDays(1), "Ăn trưa văn phòng", "MANUAL", null),
                new TransactionEntity(userId, catFood, 30000L, now.minusDays(1), "Cà phê", "MANUAL", null),
                new TransactionEntity(userId, catTransport, 85000L, now.minusDays(2), "Xăng xe", "MANUAL", null),
                new TransactionEntity(userId, catFood, 120000L, now.minusDays(2), "Ăn tối gia đình", "MANUAL", null),
                new TransactionEntity(userId, catShopping, 350000L, now.minusDays(3), "Mua quần áo", "MANUAL", null),
                new TransactionEntity(userId, catGroceries, 280000L, now.minusDays(4), "Siêu thị VinMart", "MANUAL", null),
                new TransactionEntity(userId, catEntertainment, 150000L, now.minusDays(5), "Xem phim", "MANUAL", null),
                new TransactionEntity(userId, catUtilities, 320000L, now.minusDays(6), "Hóa đơn điện", "MANUAL", null)
        );

        transactionRepository.saveAll(list);
    }

    private void seedBudgets() {
        LocalDate nowMonth = LocalDate.now().withDayOfMonth(1);
        UserEntity demo = userRepository.findByEmail("demo@budgetbuddy.vn").orElse(null);
        Integer userId = demo != null ? demo.getId() : 1;

        List<CategoryEntity> cats = categoryRepository.findAll();
        Integer catFood = !cats.isEmpty() ? cats.get(0).getId() : 1;
        Integer catTransport = cats.size() > 1 ? cats.get(1).getId() : 1;
        Integer catShopping = cats.size() > 2 ? cats.get(2).getId() : 1;
        Integer catUtilities = cats.size() > 5 ? cats.get(5).getId() : 1;
        Integer catGroceries = cats.size() > 3 ? cats.get(3).getId() : 1;

        BudgetEntity currentMonthBudget = new BudgetEntity(
                userId,
                nowMonth,
                10000000L, // 10,000,000 VND
                new ArrayList<>()
        );
        currentMonthBudget = budgetRepository.save(currentMonthBudget);

        List<BudgetCategoryLimitEntity> limits = List.of(
                new BudgetCategoryLimitEntity(currentMonthBudget.getId(), catFood, 3000000L),
                new BudgetCategoryLimitEntity(currentMonthBudget.getId(), catTransport, 1000000L),
                new BudgetCategoryLimitEntity(currentMonthBudget.getId(), catShopping, 1500000L),
                new BudgetCategoryLimitEntity(currentMonthBudget.getId(), catUtilities, 1000000L),
                new BudgetCategoryLimitEntity(currentMonthBudget.getId(), catGroceries, 2000000L)
        );
        currentMonthBudget.getCategoryLimits().addAll(limits);
        budgetRepository.save(currentMonthBudget);
    }
}
