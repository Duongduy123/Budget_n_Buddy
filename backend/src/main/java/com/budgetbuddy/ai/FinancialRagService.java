package com.budgetbuddy.ai;

import com.budgetbuddy.ai.dto.DailyItineraryDto;
import com.budgetbuddy.ai.dto.DailyItineraryItemDto;
import com.budgetbuddy.budget.BudgetEntity;
import com.budgetbuddy.budget.BudgetService;
import com.budgetbuddy.category.CategoryEntity;
import com.budgetbuddy.category.CategoryRepository;
import com.budgetbuddy.event.TripService;
import com.budgetbuddy.event.dto.TripDto;
import com.budgetbuddy.transaction.TransactionEntity;
import com.budgetbuddy.transaction.TransactionService;
import com.budgetbuddy.transaction.dto.SpendingSummaryDto;
import com.budgetbuddy.wallet.WalletService;
import com.budgetbuddy.wallet.dto.WalletDto;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;

import java.text.NumberFormat;
import java.time.LocalDate;
import java.util.*;

/**
 * Hybrid SQL + Knowledge-Base RAG Service for Personal Finance & Budget-Constrained Activity Planning.
 */
@Service
public class FinancialRagService {

    private final TransactionService transactionService;
    private final BudgetService budgetService;
    private final CategoryRepository categoryRepository;
    private final WalletService walletService;
    private final TripService tripService;
    private final ActivityCatalogRepository activityCatalogRepository;

    @Autowired
    public FinancialRagService(
            TransactionService transactionService,
            BudgetService budgetService,
            CategoryRepository categoryRepository,
            @Autowired(required = false) WalletService walletService,
            @Autowired(required = false) TripService tripService,
            @Autowired(required = false) ActivityCatalogRepository activityCatalogRepository
    ) {
        this.transactionService = transactionService;
        this.budgetService = budgetService;
        this.categoryRepository = categoryRepository;
        this.walletService = walletService;
        this.tripService = tripService;
        this.activityCatalogRepository = activityCatalogRepository;
    }

    public String buildPersonalFinanceContext(Integer userId, int year, int month) {
        StringBuilder sb = new StringBuilder();
        sb.append("\n\n[NGỮ CẢNH TÀI CHÍNH CÁ NHÂN RAG (TRUY XUẤT TỪ DATABASE)]\n");
        sb.append("Tháng hiện tại: ").append(month).append("/").append(year).append("\n");

        long totalSpending = 0L;
        try {
            SpendingSummaryDto summary = transactionService.getSpendingSummary(userId, year, month);
            totalSpending = summary.getTotalSpending();
            sb.append("• Tổng chi tiêu tháng: ").append(formatVND(totalSpending))
                    .append(" (").append(summary.getTransactionCount()).append(" giao dịch)\n");

            if (summary.getCategorySpending() != null && !summary.getCategorySpending().isEmpty()) {
                sb.append("• Chi tiết theo danh mục:\n");
                summary.getCategorySpending().forEach((catId, spent) -> {
                    String catName = categoryRepository.findById(catId)
                            .map(CategoryEntity::getName).orElse("Danh mục #" + catId);
                    sb.append("  - ").append(catName).append(": ").append(formatVND(spent)).append("\n");
                });
            }

            List<TransactionEntity> recent = transactionService.getTransactions(userId, year, month);
            if (!recent.isEmpty()) {
                sb.append("• 5 giao dịch gần nhất:\n");
                recent.stream().limit(5).forEach(tx -> sb.append("  - ")
                        .append(tx.getTitle() != null ? tx.getTitle() : (tx.getNote() != null ? tx.getNote() : "Chi tiêu"))
                        .append(": ").append(formatVND(tx.getAmount()))
                        .append(" (").append(tx.getDate() != null ? tx.getDate().toLocalDate() : "").append(")\n"));
            }
        } catch (Exception e) {
            sb.append("• (Chưa có dữ liệu giao dịch tháng này)\n");
        }

        try {
            Optional<BudgetEntity> budgetOpt = budgetService.getBudgetForMonth(userId, year, month);
            if (budgetOpt.isPresent()) {
                long limit = budgetOpt.get().getTotalLimit() != null ? budgetOpt.get().getTotalLimit() : 0L;
                long remaining = limit - totalSpending;
                sb.append("• Ngân sách tháng: ").append(formatVND(limit))
                        .append(" | Còn lại: ").append(formatVND(Math.max(0, remaining))).append("\n");
            } else {
                sb.append("• Người dùng chưa thiết lập ngân sách tháng này.\n");
            }
        } catch (Exception ignored) {}

        if (walletService != null) {
            try {
                List<WalletDto> wallets = walletService.listWallets(userId);
                if (!wallets.isEmpty()) {
                    long totalWallet = walletService.getTotalBalance(userId);
                    sb.append("• Ví hiện có (Tổng số dư: ").append(formatVND(totalWallet)).append("):\n");
                    wallets.forEach(w -> sb.append("  - ").append(w.getName())
                            .append(" [").append(w.getWalletType()).append("]: ")
                            .append(formatVND(w.getBalance() != null ? w.getBalance() : 0L)).append("\n"));
                }
            } catch (Exception ignored) {}
        }

        if (tripService != null) {
            try {
                List<TripDto> events = tripService.listTripDtosForUser(userId);
                if (!events.isEmpty()) {
                    sb.append("• Event Budgets đang tham gia:\n");
                    events.stream().limit(4).forEach(ev -> sb.append("  - ").append(ev.getName())
                            .append(" (Hạn mức: ")
                            .append(ev.getTotalLimit() != null ? formatVND(ev.getTotalLimit()) : "Không giới hạn")
                            .append(", ").append(ev.getMembers() != null ? ev.getMembers().size() : 1)
                            .append(" thành viên)\n"));
                }
            } catch (Exception ignored) {}
        }

        return sb.toString();
    }

    /**
     * Retrieves curated activities matching group size, indoor/outdoor setting, and budget.
     */
    public List<ActivityCatalogEntity> retrieveCandidateActivities(long totalBudget, int groupSize, String setting, String preferences) {
        int safeGroup = Math.max(1, groupSize);
        long maxPerPerson = Math.max(30000L, totalBudget / safeGroup);
        String normalizedSetting = normalizeSetting(setting);

        List<ActivityCatalogEntity> candidates = new ArrayList<>();
        if (activityCatalogRepository != null) {
            try {
                candidates.addAll(activityCatalogRepository.findMatchingActivities(safeGroup, maxPerPerson, normalizedSetting));
                if (candidates.isEmpty()) {
                    candidates.addAll(activityCatalogRepository.findAll());
                }
            } catch (Exception ignored) {}
        }
        if (candidates.isEmpty()) {
            candidates.addAll(builtInFallbackCatalog());
        }

        String prefLower = preferences != null ? preferences.toLowerCase() : "";
        return candidates.stream()
                .filter(a -> a.getMinGroupSize() <= safeGroup && a.getMaxGroupSize() >= safeGroup)
                .filter(a -> "ANY".equals(normalizedSetting) || normalizedSetting.equalsIgnoreCase(a.getSetting()) || "HYBRID".equalsIgnoreCase(a.getSetting()))
                .filter(a -> a.getEstimatedCostPerPerson() <= maxPerPerson)
                .sorted((a, b) -> Integer.compare(scoreMatch(b, prefLower), scoreMatch(a, prefLower)))
                .toList();
    }

    /**
     * Builds a cohesive multi-step sequence of activities (series) fitting within totalBudget for groupSize.
     */
    public DailyItineraryDto buildActivitySeries(long totalBudget, int groupSize, String setting, String preferences) {
        int safeGroup = Math.max(1, groupSize);
        long safeBudget = totalBudget > 0 ? totalBudget : 500000L;
        String normalizedSetting = normalizeSetting(setting);

        List<ActivityCatalogEntity> ranked = retrieveCandidateActivities(safeBudget, safeGroup, normalizedSetting, preferences);
        if (ranked.isEmpty()) {
            ranked = builtInFallbackCatalog();
        }

        // Select up to 3 complementary activities (e.g., GAME/SPORT + CAFE/BONDING + FOOD) within totalBudget
        List<ActivityCatalogEntity> selected = new ArrayList<>();
        Set<String> usedCategories = new HashSet<>();
        long runningTotal = 0L;

        // First pass: prefer diverse categories (Game -> Food/Cafe -> Bonding/Entertainment)
        for (ActivityCatalogEntity act : ranked) {
            if (selected.size() >= 3) break;
            long groupCost = act.getEstimatedCostPerPerson() * safeGroup;
            if (runningTotal + groupCost <= safeBudget && !usedCategories.contains(act.getCategory())) {
                selected.add(act);
                usedCategories.add(act.getCategory());
                runningTotal += groupCost;
            }
        }
        // Second pass: fill up to 2-3 items if room remains in budget
        for (ActivityCatalogEntity act : ranked) {
            if (selected.size() >= 3) break;
            if (selected.contains(act)) continue;
            long groupCost = act.getEstimatedCostPerPerson() * safeGroup;
            if (runningTotal + groupCost <= safeBudget) {
                selected.add(act);
                runningTotal += groupCost;
            }
        }
        // Guarantee at least 1 activity scaled to budget if everything exceeded
        if (selected.isEmpty() && !ranked.isEmpty()) {
            selected.add(ranked.get(0));
            runningTotal = Math.min(safeBudget, ranked.get(0).getEstimatedCostPerPerson() * safeGroup);
        }

        String[] slots = {"Chặng 1 (14:00)", "Chặng 2 (16:30)", "Chặng 3 (18:30)"};
        List<DailyItineraryItemDto> items = new ArrayList<>();
        Integer entertainmentCatId = resolveCategoryId("Giải trí");
        Integer foodCatId = resolveCategoryId("Ăn uống");
        long allocated = 0L;

        for (int i = 0; i < selected.size(); i++) {
            ActivityCatalogEntity act = selected.get(i);
            long groupCost = act.getEstimatedCostPerPerson() * safeGroup;
            if (allocated + groupCost > safeBudget) {
                groupCost = Math.max(0L, safeBudget - allocated);
            }
            allocated += groupCost;
            boolean isFood = "FOOD".equalsIgnoreCase(act.getCategory()) || "CAFE".equalsIgnoreCase(act.getCategory());
            String catName = isFood ? "Ăn uống" : "Giải trí";
            Integer catId = isFood ? foodCatId : entertainmentCatId;

            items.add(new DailyItineraryItemDto(
                    slots[Math.min(i, slots.length - 1)],
                    act.getTitle() + " (" + act.getSetting() + " • ~" + formatVND(act.getEstimatedCostPerPerson()) + "/người)",
                    catName,
                    catId,
                    groupCost,
                    act.getLocationHint() != null ? act.getLocationHint() : "TP.HCM",
                    act.getDescription(),
                    null
            ));
        }

        String settingLabel = "INDOOR".equals(normalizedSetting) ? "Trong nhà"
                : ("OUTDOOR".equals(normalizedSetting) ? "Ngoài trời" : "Linh hoạt");
        String title = "Chuỗi hoạt động nhóm " + safeGroup + " người (" + settingLabel + " • " + formatVND(safeBudget) + ")";
        return new DailyItineraryDto(title, safeBudget, allocated, items);
    }

    public String formatRagActivitySummary(List<ActivityCatalogEntity> activities, int groupSize) {
        if (activities.isEmpty()) return "";
        StringBuilder sb = new StringBuilder("\n[DANH SÁCH HOẠT ĐỘNG & TRÒ CHƠI PHÙ HỢP TỪ CATALOG]\n");
        activities.stream().limit(6).forEach(a -> sb.append("• ")
                .append(a.getTitle())
                .append(" [").append(a.getSetting()).append(" / ").append(a.getCategory()).append("]: ")
                .append(formatVND(a.getEstimatedCostPerPerson())).append("/người (~")
                .append(formatVND(a.getEstimatedCostPerPerson() * groupSize)).append("/nhóm ")
                .append(groupSize).append(" người) — ").append(a.getDescription()).append("\n"));
        return sb.toString();
    }

    private int scoreMatch(ActivityCatalogEntity a, String prefLower) {
        int score = 0;
        if ("GAME".equalsIgnoreCase(a.getCategory())) score += 3;
        if (prefLower.isEmpty()) return score;
        String combined = (a.getTitle() + " " + a.getDescription() + " " + a.getTags() + " " + a.getCategory()).toLowerCase();
        for (String token : prefLower.split("[\\s,;]+")) {
            if (token.length() >= 2 && combined.contains(token)) {
                score += 5;
            }
        }
        return score;
    }

    private String normalizeSetting(String setting) {
        if (setting == null || setting.isBlank()) return "ANY";
        String upper = setting.trim().toUpperCase();
        if (upper.contains("INDOOR") || upper.contains("TRONG")) return "INDOOR";
        if (upper.contains("OUTDOOR") || upper.contains("NGOÀI") || upper.contains("NGOAI")) return "OUTDOOR";
        return "ANY";
    }

    private Integer resolveCategoryId(String name) {
        try {
            Optional<CategoryEntity> cat = categoryRepository.findByUserIdIsNullAndName(name);
            if (cat.isPresent()) return cat.get().getId();
            List<CategoryEntity> list = categoryRepository.findByUserIdIsNullAndIsActiveTrue();
            return list.isEmpty() ? 1 : list.get(0).getId();
        } catch (Exception e) {
            return 1;
        }
    }

    private String formatVND(long amount) {
        NumberFormat nf = NumberFormat.getInstance(new Locale("vi", "VN"));
        return nf.format(amount) + "đ";
    }

    private List<ActivityCatalogEntity> builtInFallbackCatalog() {
        return List.of(
                new ActivityCatalogEntity("Board Game Cafe (Catan, Ma Sói, Uno)", "Chơi board game theo nhóm kèm nước uống.", "INDOOR", "GAME", 2, 10, 65000L, 150, "board game trong nha nhom 4 nguoi", "Board game cafe"),
                new ActivityCatalogEntity("Đánh Cầu Lông Nhóm", "Thuê sân cầu lông chia đều theo nhóm.", "INDOOR", "SPORT", 2, 8, 55000L, 120, "cau long trong nha the thao", "Sân cầu lông"),
                new ActivityCatalogEntity("Picnic Công Viên & Chơi Uno/Ma Sói", "Trải thảm picnic và chơi bài nhóm ngoài trời.", "OUTDOOR", "GAME", 3, 15, 35000L, 150, "picnic ngoai troi ma soi uno", "Công viên"),
                new ActivityCatalogEntity("Lẩu / Nướng Tụ Tập Nhóm", "Ăn lẩu hoặc BBQ chia hóa đơn theo nhóm.", "INDOOR", "FOOD", 2, 10, 145000L, 120, "lau nuong an uong", "Quán lẩu nướng"),
                new ActivityCatalogEntity("Food Tour Ẩm Thực Đường Phố", "Khám phá các món ăn vặt chia nhóm.", "OUTDOOR", "FOOD", 2, 8, 85000L, 120, "food tour ngoai troi an vat", "Phố ẩm thực"),
                new ActivityCatalogEntity("Cafe Acoustic & Trò Chuyện", "Nghe nhạc acoustic và thư giãn cùng bạn bè.", "INDOOR", "CAFE", 1, 8, 60000L, 90, "cafe acoustic trong nha", "Cafe Acoustic")
        );
    }
}

