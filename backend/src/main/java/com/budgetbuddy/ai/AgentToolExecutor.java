package com.budgetbuddy.ai;

import com.budgetbuddy.budget.BudgetEntity;
import com.budgetbuddy.budget.BudgetService;
import com.budgetbuddy.category.CategoryEntity;
import com.budgetbuddy.category.CategoryRepository;
import com.budgetbuddy.event.TripEntity;
import com.budgetbuddy.event.TripService;
import com.budgetbuddy.event.dto.TripDto;
import com.budgetbuddy.transaction.TransactionEntity;
import com.budgetbuddy.transaction.TransactionService;
import com.budgetbuddy.transaction.dto.SpendingSummaryDto;
import com.budgetbuddy.wallet.WalletService;
import com.budgetbuddy.wallet.dto.WalletDto;
import com.budgetbuddy.wallet.dto.WalletTransferRequest;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.databind.node.ArrayNode;
import com.fasterxml.jackson.databind.node.ObjectNode;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.*;

/**
 * Executes whitelisted Gemini function calls against internal Budget&Buddy services.
 * Always enforces {@code authenticatedUserId} from the server session and validates
 * all write-tool arguments before mutating state.
 */
@Component
public class AgentToolExecutor {

    public static final long MAX_TRANSACTION_AMOUNT = 100_000_000L;

    public static final Set<String> ALLOWED_TOOLS = Set.of(
            "get_wallets",
            "get_spending_summary",
            "get_monthly_budget",
            "get_event_budgets",
            "search_activities",
            "create_transaction",
            "create_event_budget",
            "transfer_wallet"
    );

    private final WalletService walletService;
    private final TransactionService transactionService;
    private final BudgetService budgetService;
    private final TripService tripService;
    private final FinancialRagService financialRagService;
    private final CategoryRepository categoryRepository;
    private final ObjectMapper objectMapper;
    private boolean agentAutoWrite;

    @Autowired
    public AgentToolExecutor(
            @Autowired(required = false) WalletService walletService,
            @Autowired(required = false) TransactionService transactionService,
            @Autowired(required = false) BudgetService budgetService,
            @Autowired(required = false) TripService tripService,
            @Autowired(required = false) FinancialRagService financialRagService,
            @Autowired(required = false) CategoryRepository categoryRepository,
            @Value("${budgetbuddy.ai.agent-auto-write:false}") boolean agentAutoWrite
    ) {
        this.walletService = walletService;
        this.transactionService = transactionService;
        this.budgetService = budgetService;
        this.tripService = tripService;
        this.financialRagService = financialRagService;
        this.categoryRepository = categoryRepository;
        this.agentAutoWrite = agentAutoWrite;
        this.objectMapper = new ObjectMapper();
    }

    public boolean isAgentAutoWrite() {
        return agentAutoWrite;
    }

    public void setAgentAutoWrite(boolean agentAutoWrite) {
        this.agentAutoWrite = agentAutoWrite;
    }

    /**
     * Dispatches a Gemini tool call using the server-authenticated {@code authenticatedUserId}.
     * Any userId parameter supplied inside {@code args} is strictly ignored.
     */
    public JsonNode execute(Integer authenticatedUserId, String toolName, JsonNode args) {
        if (authenticatedUserId == null || authenticatedUserId <= 0) {
            return errorNode("Invalid authenticated user");
        }
        if (toolName == null || !ALLOWED_TOOLS.contains(toolName)) {
            return errorNode("Tool not allowed: " + toolName);
        }
        JsonNode safeArgs = args != null ? args : objectMapper.createObjectNode();

        try {
            return switch (toolName) {
                case "get_wallets" -> handleGetWallets(authenticatedUserId);
                case "get_spending_summary" -> handleGetSpendingSummary(authenticatedUserId, safeArgs);
                case "get_monthly_budget" -> handleGetMonthlyBudget(authenticatedUserId, safeArgs);
                case "get_event_budgets" -> handleGetEventBudgets(authenticatedUserId);
                case "search_activities" -> handleSearchActivities(safeArgs);
                case "create_transaction" -> handleCreateTransaction(authenticatedUserId, safeArgs);
                case "create_event_budget" -> handleCreateEventBudget(authenticatedUserId, safeArgs);
                case "transfer_wallet" -> handleTransferWallet(authenticatedUserId, safeArgs);
                default -> errorNode("Tool not allowed: " + toolName);
            };
        } catch (IllegalArgumentException | SecurityException | NoSuchElementException | IllegalStateException e) {
            return errorNode(e.getMessage() != null ? e.getMessage() : e.getClass().getSimpleName());
        } catch (Exception e) {
            return errorNode("Internal error executing tool " + toolName + ": " + e.getMessage());
        }
    }

    private long wholeAmount(JsonNode value) {
        if (!value.isIntegralNumber() || !value.canConvertToLong() || value.longValue() <= 0)
            throw new IllegalArgumentException("Amount must be a positive JSON integer within long range");
        return value.longValue();
    }

    private JsonNode handleGetWallets(Integer userId) {
        if (walletService == null) {
            return errorNode("WalletService unavailable");
        }
        List<WalletDto> wallets = walletService.listWallets(userId);
        ObjectNode out = objectMapper.createObjectNode();
        ArrayNode arr = out.putArray("wallets");
        long total = 0L;
        for (WalletDto w : wallets) {
            ObjectNode node = arr.addObject();
            node.put("id", w.getId() != null ? w.getId() : 0);
            node.put("name", w.getName() != null ? w.getName() : "");
            node.put("walletType", w.getWalletType() != null ? w.getWalletType() : "CASH");
            long bal = w.getBalance() != null ? w.getBalance() : 0L;
            node.put("balance", bal);
            node.put("isDefault", w.isDefaultWallet());
            total += bal;
        }
        out.put("totalBalance", total);
        return out;
    }

    private JsonNode handleGetSpendingSummary(Integer userId, JsonNode args) {
        if (transactionService == null) {
            return errorNode("TransactionService unavailable");
        }
        int year = args.hasNonNull("year") ? args.get("year").asInt() : LocalDate.now().getYear();
        int month = args.hasNonNull("month") ? args.get("month").asInt() : LocalDate.now().getMonthValue();
        if (month < 1 || month > 12) {
            throw new IllegalArgumentException("Month must be between 1 and 12");
        }
        SpendingSummaryDto summary = transactionService.getSpendingSummary(userId, year, month);
        ObjectNode out = objectMapper.createObjectNode();
        out.put("year", year);
        out.put("month", month);
        out.put("totalSpending", summary.getTotalSpending());
        out.put("transactionCount", summary.getTransactionCount());
        ObjectNode cats = out.putObject("categorySpending");
        if (summary.getCategorySpending() != null) {
            summary.getCategorySpending().forEach((catId, sum) -> {
                String catName = resolveCategoryName(catId);
                cats.put(catName, sum);
            });
        }
        return out;
    }

    private JsonNode handleGetMonthlyBudget(Integer userId, JsonNode args) {
        if (budgetService == null) {
            return errorNode("BudgetService unavailable");
        }
        int year = args.hasNonNull("year") ? args.get("year").asInt() : LocalDate.now().getYear();
        int month = args.hasNonNull("month") ? args.get("month").asInt() : LocalDate.now().getMonthValue();
        if (month < 1 || month > 12) {
            throw new IllegalArgumentException("Month must be between 1 and 12");
        }
        Optional<BudgetEntity> opt = budgetService.getBudgetForMonth(userId, year, month);
        ObjectNode out = objectMapper.createObjectNode();
        out.put("year", year);
        out.put("month", month);
        if (opt.isPresent()) {
            BudgetEntity b = opt.get();
            out.put("configured", true);
            out.put("totalLimit", b.getTotalLimit() != null ? b.getTotalLimit() : 0L);
        } else {
            out.put("configured", false);
            out.put("totalLimit", 0L);
        }
        return out;
    }

    private JsonNode handleGetEventBudgets(Integer userId) {
        if (tripService == null) {
            return errorNode("TripService unavailable");
        }
        List<TripDto> trips = tripService.listTripDtosForUser(userId);
        ObjectNode out = objectMapper.createObjectNode();
        ArrayNode arr = out.putArray("eventBudgets");
        for (TripDto t : trips) {
            ObjectNode node = arr.addObject();
            node.put("id", t.getId() != null ? t.getId() : 0);
            node.put("name", t.getName() != null ? t.getName() : "");
            if (t.getTotalLimit() != null) {
                node.put("totalLimit", t.getTotalLimit());
            } else {
                node.putNull("totalLimit");
            }
            node.put("startDate", t.getStartDate() != null ? t.getStartDate().toString() : "");
            node.put("endDate", t.getEndDate() != null ? t.getEndDate().toString() : "");
            node.put("memberCount", t.getMembers() != null ? t.getMembers().size() : 1);
        }
        return out;
    }

    private JsonNode handleSearchActivities(JsonNode args) {
        if (financialRagService == null) {
            return errorNode("FinancialRagService unavailable");
        }
        long totalBudget = args.hasNonNull("total_budget") ? wholeAmount(args.get("total_budget")) : 600_000L;
        int groupSize = args.hasNonNull("group_size") ? args.get("group_size").asInt() : 4;
        String setting = args.hasNonNull("setting") ? args.get("setting").asText() : "ANY";
        String preferences = args.hasNonNull("preferences") ? args.get("preferences").asText() : "";

        if (totalBudget <= 0 || groupSize <= 0) {
            throw new IllegalArgumentException("total_budget and group_size must be positive");
        }

        List<ActivityCatalogEntity> matches = financialRagService.retrieveCandidateActivities(
                totalBudget, groupSize, setting, preferences);
        ObjectNode out = objectMapper.createObjectNode();
        out.put("totalBudget", totalBudget);
        out.put("groupSize", groupSize);
        out.put("setting", setting);
        ArrayNode arr = out.putArray("activities");
        for (ActivityCatalogEntity act : matches.stream().limit(6).toList()) {
            ObjectNode node = arr.addObject();
            node.put("title", act.getTitle());
            node.put("setting", act.getSetting());
            node.put("category", act.getCategory());
            node.put("costPerPerson", act.getEstimatedCostPerPerson());
            node.put("estimatedGroupCost", act.getEstimatedCostPerPerson() * groupSize);
            node.put("description", act.getDescription());
        }
        return out;
    }

    private JsonNode handleCreateTransaction(Integer userId, JsonNode args) {
        if (transactionService == null) {
            return errorNode("TransactionService unavailable");
        }
        String title = args.hasNonNull("title") ? args.get("title").asText().trim() : "";
        long amount = args.hasNonNull("amount") ? wholeAmount(args.get("amount")) : 0L;
        String categoryName = args.hasNonNull("category_name") ? args.get("category_name").asText().trim() : "Khác";
        String note = args.hasNonNull("note") ? args.get("note").asText().trim() : title;
        String walletName = args.hasNonNull("wallet_name") ? args.get("wallet_name").asText().trim() : null;

        if (title.isEmpty()) {
            throw new IllegalArgumentException("Transaction title cannot be blank");
        }
        if (amount <= 0 || amount > MAX_TRANSACTION_AMOUNT) {
            throw new IllegalArgumentException("Transaction amount must be between 1 and " + MAX_TRANSACTION_AMOUNT);
        }

        Integer walletId = null;
        if (walletName != null && !walletName.isEmpty()) {
            WalletDto wallet = resolveWalletByName(userId, walletName);
            walletId = wallet.getId();
        }

        if (!agentAutoWrite) {
            ObjectNode payload = objectMapper.createObjectNode();
            payload.put("title", title);
            payload.put("amount", amount);
            payload.put("categoryName", categoryName);
            payload.put("note", note);
            if (walletId != null) {
                payload.put("walletId", walletId);
            }
            return proposedActionNode(
                    "CREATE_TRANSACTION",
                    "Tạo khoản chi " + amount + "đ cho '" + title + "' (" + categoryName + ")",
                    payload
            );
        }

        Integer categoryId = resolveCategoryId(categoryName);
        TransactionEntity tx = new TransactionEntity();
        tx.setUserId(userId);
        tx.setCategoryId(categoryId);
        tx.setWalletId(walletId);
        tx.setTitle(title);
        tx.setAmount(amount);
        tx.setDate(LocalDateTime.now());
        tx.setNote(note);
        tx.setInputSource("AI");

        TransactionEntity saved = transactionService.createTransaction(tx);
        ObjectNode out = objectMapper.createObjectNode();
        out.put("status", "EXECUTED");
        out.put("transactionId", saved.getId() != null ? saved.getId() : 0);
        out.put("title", title);
        out.put("amount", amount);
        if (walletId != null) {
            out.put("walletId", walletId);
        }
        return out;
    }

    private JsonNode handleCreateEventBudget(Integer userId, JsonNode args) {
        if (tripService == null) {
            return errorNode("TripService unavailable");
        }
        String name = args.hasNonNull("name") ? args.get("name").asText().trim() : "";
        long totalLimit = args.hasNonNull("total_limit") ? wholeAmount(args.get("total_limit")) : 0L;
        LocalDate startDate = args.hasNonNull("start_date") && !args.get("start_date").asText().isBlank()
                ? LocalDate.parse(args.get("start_date").asText().trim())
                : LocalDate.now();
        LocalDate endDate = args.hasNonNull("end_date") && !args.get("end_date").asText().isBlank()
                ? LocalDate.parse(args.get("end_date").asText().trim())
                : startDate;

        if (name.isEmpty()) {
            throw new IllegalArgumentException("Event budget name cannot be blank");
        }
        if (totalLimit <= 0) {
            throw new IllegalArgumentException("Total limit must be positive");
        }
        if (startDate.isAfter(endDate)) {
            throw new IllegalArgumentException("start_date cannot be after end_date");
        }

        if (!agentAutoWrite) {
            ObjectNode payload = objectMapper.createObjectNode();
            payload.put("name", name);
            payload.put("totalLimit", totalLimit);
            payload.put("startDate", startDate.toString());
            payload.put("endDate", endDate.toString());
            return proposedActionNode(
                    "CREATE_EVENT_BUDGET",
                    "Tạo Event Budget '" + name + "' với hạn mức " + totalLimit + "đ",
                    payload
            );
        }

        TripEntity created = tripService.createTrip(userId, name, startDate, endDate, totalLimit);
        ObjectNode out = objectMapper.createObjectNode();
        out.put("status", "EXECUTED");
        out.put("eventId", created.getId() != null ? created.getId() : 0);
        out.put("name", created.getName());
        out.put("totalLimit", totalLimit);
        return out;
    }

    private JsonNode handleTransferWallet(Integer userId, JsonNode args) {
        if (walletService == null) {
            return errorNode("WalletService unavailable");
        }
        String fromName = args.hasNonNull("from_wallet_name") ? args.get("from_wallet_name").asText().trim() : "";
        String toName = args.hasNonNull("to_wallet_name") ? args.get("to_wallet_name").asText().trim() : "";
        long amount = args.hasNonNull("amount") ? wholeAmount(args.get("amount")) : 0L;

        if (fromName.isEmpty() || toName.isEmpty()) {
            throw new IllegalArgumentException("Both from_wallet_name and to_wallet_name are required");
        }
        if (amount <= 0) {
            throw new IllegalArgumentException("Transfer amount must be positive");
        }

        WalletDto fromWallet = resolveWalletByName(userId, fromName);
        WalletDto toWallet = resolveWalletByName(userId, toName);
        if (Objects.equals(fromWallet.getId(), toWallet.getId())) {
            throw new IllegalArgumentException("Source and destination wallets must differ");
        }
        long sourceBalance = fromWallet.getBalance() != null ? fromWallet.getBalance() : 0L;
        if (sourceBalance < amount) {
            throw new IllegalArgumentException("Insufficient balance in wallet '" + fromWallet.getName() + "'");
        }

        if (!agentAutoWrite) {
            ObjectNode payload = objectMapper.createObjectNode();
            payload.put("fromWalletId", fromWallet.getId());
            payload.put("toWalletId", toWallet.getId());
            payload.put("amount", amount);
            return proposedActionNode(
                    "TRANSFER_WALLET",
                    "Chuyển " + amount + "đ từ '" + fromWallet.getName() + "' sang '" + toWallet.getName() + "'",
                    payload
            );
        }

        WalletTransferRequest req = new WalletTransferRequest();
        req.setFromWalletId(fromWallet.getId());
        req.setToWalletId(toWallet.getId());
        req.setAmount(amount);
        walletService.transfer(userId, req);

        ObjectNode out = objectMapper.createObjectNode();
        out.put("status", "EXECUTED");
        out.put("fromWallet", fromWallet.getName());
        out.put("toWallet", toWallet.getName());
        out.put("amount", amount);
        return out;
    }

    private WalletDto resolveWalletByName(Integer userId, String name) {
        if (walletService == null) {
            throw new IllegalStateException("WalletService unavailable");
        }
        List<WalletDto> wallets = walletService.listWallets(userId);
        String needle = name.toLowerCase(Locale.ROOT);
        return wallets.stream()
                .filter(w -> w.getName() != null && w.getName().equalsIgnoreCase(name))
                .findFirst()
                .or(() -> wallets.stream()
                        .filter(w -> w.getName() != null && w.getName().toLowerCase(Locale.ROOT).contains(needle))
                        .findFirst())
                .orElseThrow(() -> new NoSuchElementException("Wallet not found: " + name));
    }

    private Integer resolveCategoryId(String name) {
        if (categoryRepository == null) {
            return 1;
        }
        if (name != null) {
            Optional<CategoryEntity> cat = categoryRepository.findByUserIdIsNullAndName(name);
            if (cat.isPresent()) {
                return cat.get().getId();
            }
        }
        List<CategoryEntity> list = categoryRepository.findByUserIdIsNullAndIsActiveTrue();
        return list.isEmpty() ? 1 : list.get(0).getId();
    }

    private String resolveCategoryName(Integer categoryId) {
        if (categoryRepository == null || categoryId == null) {
            return "Danh mục #" + categoryId;
        }
        return categoryRepository.findById(categoryId)
                .map(CategoryEntity::getName)
                .orElse("Danh mục #" + categoryId);
    }

    private ObjectNode proposedActionNode(String actionType, String description, ObjectNode payload) {
        ObjectNode out = objectMapper.createObjectNode();
        out.put("status", "PROPOSED_ACTION");
        out.put("message", "Hành động đã được chuẩn bị để người dùng xác nhận.");
        ObjectNode pa = out.putObject("proposedAction");
        pa.put("actionType", actionType);
        pa.put("description", description);
        pa.set("payload", payload);
        return out;
    }

    private ObjectNode errorNode(String message) {
        ObjectNode err = objectMapper.createObjectNode();
        err.put("error", message);
        return err;
    }
}
