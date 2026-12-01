package com.budgetbuddy.ai;

import com.budgetbuddy.ai.dto.ActivityRecommendationRequest;
import com.budgetbuddy.ai.dto.AiBuddyChatRequest;
import com.budgetbuddy.ai.dto.AiBuddyChatResponse;
import com.budgetbuddy.ai.dto.AiChatMessageDto;
import com.budgetbuddy.ai.dto.DailyItineraryDto;
import com.budgetbuddy.ai.dto.DailyItineraryItemDto;
import com.budgetbuddy.ai.dto.ExecuteActionRequest;
import com.budgetbuddy.ai.dto.PlaceRecommendationDto;
import com.budgetbuddy.ai.dto.ProposedActionDto;
import com.budgetbuddy.category.CategoryEntity;
import com.budgetbuddy.event.TripEntity;
import com.budgetbuddy.event.TripService;
import com.budgetbuddy.transaction.TransactionEntity;
import com.budgetbuddy.category.CategoryRepository;
import com.budgetbuddy.budget.BudgetService;
import com.budgetbuddy.transaction.TransactionService;
import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

import com.budgetbuddy.common.validation.ExactNumbers;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.text.NumberFormat;
import java.time.Duration;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.*;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

@Service
public class AiBuddyService {

    @Value("${budgetbuddy.ai.gemini-api-key:}")
    private String geminiApiKey;

    @Value("${budgetbuddy.ai.mode:real}")
    private String aiMode;

    @Value("${budgetbuddy.ai.model:gemini-3.5-flash}")
    private String geminiModel;

    public static final int MAX_AGENT_STEPS = 5;

    private final PlaceSearchService placeSearchService;
    private final DailyPlanService dailyPlanService;
    private final TransactionService transactionService;
    private final BudgetService budgetService;
    private final CategoryRepository categoryRepository;
    private final FinancialRagService financialRagService;
    private final TripService tripService;
    private final AgentToolRegistry agentToolRegistry;
    private final AgentToolExecutor agentToolExecutor;
    private final ObjectMapper objectMapper = new ObjectMapper();

    private final HttpClient httpClient = HttpClient.newBuilder()
            .connectTimeout(Duration.ofSeconds(15))
            .build();

    public AiBuddyService(PlaceSearchService placeSearchService,
                           DailyPlanService dailyPlanService,
                           TransactionService transactionService,
                           BudgetService budgetService,
                           CategoryRepository categoryRepository) {
        this(placeSearchService, dailyPlanService, transactionService, budgetService, categoryRepository, null, null, null, null);
    }

    public AiBuddyService(PlaceSearchService placeSearchService,
                           DailyPlanService dailyPlanService,
                           TransactionService transactionService,
                           BudgetService budgetService,
                           CategoryRepository categoryRepository,
                           FinancialRagService financialRagService,
                           TripService tripService) {
        this(placeSearchService, dailyPlanService, transactionService, budgetService, categoryRepository,
                financialRagService, tripService, null, null);
    }

    @Autowired
    public AiBuddyService(PlaceSearchService placeSearchService,
                           DailyPlanService dailyPlanService,
                           TransactionService transactionService,
                           BudgetService budgetService,
                           CategoryRepository categoryRepository,
                           @Autowired(required = false) FinancialRagService financialRagService,
                           @Autowired(required = false) TripService tripService,
                           @Autowired(required = false) AgentToolRegistry agentToolRegistry,
                           @Autowired(required = false) AgentToolExecutor agentToolExecutor) {
        this.placeSearchService = placeSearchService;
        this.dailyPlanService = dailyPlanService;
        this.transactionService = transactionService;
        this.budgetService = budgetService;
        this.categoryRepository = categoryRepository;
        this.financialRagService = financialRagService != null
                ? financialRagService
                : new FinancialRagService(transactionService, budgetService, categoryRepository, null, null, null);
        this.tripService = tripService;
        this.agentToolRegistry = agentToolRegistry != null ? agentToolRegistry : new AgentToolRegistry();
        this.agentToolExecutor = agentToolExecutor;
    }

    public AiBuddyChatResponse processChat(AiBuddyChatRequest request) {
        String step = request.getCurrentStep();
        if (step == null || step.isBlank()) {
            step = "ASK_BUDGET";
        }

        // 1. Initial Greeting / Ask Budget
        if ("ASK_BUDGET".equalsIgnoreCase(step)) {
            AiBuddyChatResponse resp = new AiBuddyChatResponse();
            resp.setReplyText("Chào bạn! Hôm nay hãy để Buddy cùng bạn lên kế hoạch chi tiêu thật hợp lý nhé. ✨\n\nBudget dự tính cho ngày hôm nay của bạn là bao nhiêu?");
            resp.setNextStep("ASK_PLAN");
            resp.setQuickOptions(List.of("50.000đ", "100.000đ", "200.000đ", "500.000đ", "1.000.000đ"));
            return resp;
        }

        // 2. User chose or typed Budget -> Now Ask Plan
        if ("ASK_PLAN".equalsIgnoreCase(step)) {
            long budget = extractBudget(request.getMessage(), request.getDailyBudget());
            request.setDailyBudget(budget);

            AiBuddyChatResponse resp = new AiBuddyChatResponse();
            resp.setReplyText("Tuyệt vời, ngân sách hôm nay là " + formatVND(budget) + "! Kế hoạch chính của bạn hôm nay là gì?");
            resp.setNextStep("ASK_DETAILS");
            resp.setQuickOptions(List.of(
                    "🏃 Thể thao & Rèn luyện",
                    "🥗 Ăn kiêng & Sống khỏe",
                    "🎬 Ca nhạc & Giải trí",
                    "☕ Hẹn hò & Bonding",
                    "📚 Học tập & Làm việc"
            ));
            return resp;
        }

        // 3. User chose Plan -> Ask Details (Sub-option)
        if ("ASK_DETAILS".equalsIgnoreCase(step)) {
            String plan = request.getSelectedPlan();
            if (plan == null || plan.isBlank()) {
                plan = request.getMessage();
            }
            request.setSelectedPlan(plan);

            AiBuddyChatResponse resp = new AiBuddyChatResponse();
            resp.setNextStep("SUGGEST_ITINERARY");

            String normalized = plan.toLowerCase();
            if (normalized.contains("thể thao") || normalized.contains("rèn luyện")) {
                resp.setReplyText("Một ngày vận động nhiều năng lượng! Bạn muốn chơi môn thể thao nào?");
                resp.setQuickOptions(List.of("🏸 Cầu lông", "🏊 Bơi lội", "🏋️ Gym", "🏓 Bóng bàn", "🏃 Chạy bộ"));
            } else if (normalized.contains("ăn kiêng") || normalized.contains("sống khỏe") || normalized.contains("healthy")) {
                resp.setReplyText("Chế độ dinh dưỡng lành mạnh hôm nay của bạn là gì?");
                resp.setQuickOptions(List.of("🥗 Salad & Eat clean", "🥑 Cơm gạo lứt", "🥣 Cháo yến mạch", "🥤 Sinh tố nước ép"));
            } else if (normalized.contains("giải trí") || normalized.contains("ca nhạc") || normalized.contains("phim")) {
                resp.setReplyText("Bạn muốn giải trí với hoạt động nào?");
                resp.setQuickOptions(List.of("🍿 Xem phim rạp CGV", "🍿 Rạp Galaxy", "🎶 Cafe Acoustic", "🎮 Board game"));
            } else if (normalized.contains("hẹn hò") || normalized.contains("bonding") || normalized.contains("bạn bè")) {
                resp.setReplyText("Bạn dự định tụ tập / hẹn hò theo phong cách nào?");
                resp.setQuickOptions(List.of("🍲 Lẩu nướng", "☕ Cà phê trò chuyện", "🍕 Pizza & Fastfood", "Trà sữa chém gió"));
            } else {
                resp.setReplyText("Bạn muốn chọn hoạt động cụ thể nào trong kế hoạch hôm nay?");
                resp.setQuickOptions(List.of("Cà phê làm việc", "Mua sắm cần thiết", "Học tập thư viện", "Khác..."));
            }
            return resp;
        }

        // 4. User chose Sub-option -> Build Itinerary & Suggest Places
        if ("SUGGEST_ITINERARY".equalsIgnoreCase(step)) {
            long budget = request.getDailyBudget() != null && request.getDailyBudget() > 0 ? request.getDailyBudget() : 200000L;
            String subOption = request.getSelectedSubOption() != null ? request.getSelectedSubOption() : request.getMessage();

            return buildItineraryResponse(budget, request.getSelectedPlan(), subOption);
        }

        // 5. Free-form text / General chat
        return handleFreeChat(request);
    }

    private AiBuddyChatResponse buildItineraryResponse(long budget, String plan, String subOption) {
        AiBuddyChatResponse resp = new AiBuddyChatResponse();
        resp.setNextStep("COMPLETED");

        String query = subOption != null ? subOption : (plan != null ? plan : "Cầu lông");
        List<PlaceRecommendationDto> places = placeSearchService.searchPlaces(plan, query, budget);
        resp.setSuggestedPlaces(places);

        // Build structured Itinerary
        PlaceRecommendationDto topPlace = !places.isEmpty() ? places.get(0) : null;
        long primaryCost = topPlace != null ? topPlace.getEstimatedCost() : (long) (budget * 0.4);
        if (primaryCost > budget) primaryCost = (long) (budget * 0.5);

        long drinkCost = (long) (budget * 0.15);
        if (drinkCost < 20000) drinkCost = 20000;
        long mealCost = (long) (budget * 0.3);
        if (mealCost < 35000) mealCost = 35000;

        long reserveCost = budget - (primaryCost + drinkCost + mealCost);
        if (reserveCost < 0) {
            reserveCost = 0;
            mealCost = Math.max(25000, budget - primaryCost - drinkCost);
        }

        List<DailyItineraryItemDto> items = new ArrayList<>();
        // Sáng
        items.add(new DailyItineraryItemDto(
                "Sáng (07:30)", "Ăn sáng & Cà phê nạp năng lượng", "Ăn uống", resolveCategoryId("Ăn uống"),
                drinkCost, "Quán Cafe / Nước ép gần bạn", "TP.HCM", null
        ));
        // Chiều
        String venueName = topPlace != null ? topPlace.getName() : query;
        String venueAddr = topPlace != null ? topPlace.getAddress() : "TP.HCM";
        String venueMap = topPlace != null ? topPlace.getGoogleMapsUri() : null;
        String categoryName = (plan != null && plan.toLowerCase().contains("thể thao")) ? "Khác" : "Giải trí";
        items.add(new DailyItineraryItemDto(
                "Chiều (16:30 - 18:00)", query + " tại " + venueName, categoryName, resolveCategoryId(categoryName),
                primaryCost, venueName, venueAddr, venueMap
        ));
        // Tối
        items.add(new DailyItineraryItemDto(
                "Tối (19:00)", "Ăn tối phục hồi năng lượng", "Ăn uống", resolveCategoryId("Ăn uống"),
                mealCost, "Quán ăn dinh dưỡng", "TP.HCM", null
        ));
        if (reserveCost > 0) {
            items.add(new DailyItineraryItemDto(
                    "Dự phòng", "Khoản dự phòng phát sinh linh hoạt", "Khác", resolveCategoryId("Khác"),
                    reserveCost, null, null, null
            ));
        }

        long totalAllocated = items.stream().mapToLong(DailyItineraryItemDto::getEstimatedAmount).sum();
        DailyItineraryDto itinerary = new DailyItineraryDto(
                "Lịch trình " + query + " (" + formatVND(budget) + ")",
                budget,
                totalAllocated,
                items
        );
        resp.setItinerary(itinerary);

        // Proposed Action: Confirm expense
        ProposedActionDto action = new ProposedActionDto(
                "CREATE_TRANSACTION",
                "Buddy có thể giúp bạn tạo trước khoản chi " + formatVND(primaryCost) + " cho " + query + " (Danh mục " + categoryName + ").",
                Map.of(
                        "title", query + " (" + venueName + ")",
                        "amount", primaryCost,
                        "categoryName", categoryName,
                        "note", "Tạo tự động bởi Mascot Buddy"
                )
        );
        resp.setProposedAction(action);

        resp.setReplyText("Buddy đã lên lịch trình chi tiết và cân đối ngân sách " + formatVND(budget) + " cho hoạt động " + query + " của bạn:\n"
                + "• Bạn có thể nhấn xem chỉ đường trên Google Maps ở thẻ địa điểm bên dưới.\n"
                + "• Bấm 'Xác nhận tạo chi tiêu' để Buddy ghi chép tự động giúp bạn nhé!");

        resp.setQuickOptions(List.of("Lưu lịch trình này", "Xác nhận tạo chi tiêu", "Lên kế hoạch khác"));
        return resp;
    }

    private AiBuddyChatResponse handleFreeChat(AiBuddyChatRequest request) {
        String msg = request.getMessage() != null ? request.getMessage().trim() : "";
        Integer userId = java.util.Objects.requireNonNull(request.getUserId(), "Authenticated user required");
        int currentYear  = LocalDate.now().getYear();
        int currentMonth = LocalDate.now().getMonthValue();

        // ── 1. Keyword-driven expense creation (fast, no Gemini needed) ─────────────
        Pattern expensePattern = Pattern.compile(
                "(?i)(?:tạo|ghi|nhập|chi)\\s+(?:chi tiêu|khoản|tiền)?\\s*([0-9kK.]{2,})\\s*(?:cho|tiền)?\\s*(.+)");
        Matcher em = expensePattern.matcher(msg);
        if (em.find()) {
            long amount = parseAmount(em.group(1));
            String title = em.group(2).trim();
            if (amount > 0) {
                AiBuddyChatResponse resp = new AiBuddyChatResponse();
                resp.setReplyText("Buddy đã chuẩn bị tạo khoản chi " + formatVND(amount) + " cho '" + title + "'. Bạn hãy xác nhận bên dưới nhé!");
                resp.setProposedAction(new ProposedActionDto(
                        "CREATE_TRANSACTION",
                        "Tạo chi tiêu " + formatVND(amount) + " - " + title,
                        Map.of("title", title, "amount", amount, "categoryName", "Ăn uống", "note", "Mascot Buddy tạo")
                ));
                resp.setQuickOptions(List.of("Xác nhận tạo chi tiêu", "Hủy"));
                return resp;
            }
        }

        // ── 2. Check if user is asking for group/budget activity/game planning ─────
        if (isActivityPlanningQuery(msg, request)) {
            ActivityRecommendationRequest recReq = new ActivityRecommendationRequest();
            recReq.setUserId(userId);
            long parsedBudget = extractBudgetFromFreeText(msg, request.getDailyBudget());
            recReq.setBudget(parsedBudget);
            recReq.setGroupSize(extractGroupSize(msg, request.getGroupSize()));
            recReq.setSetting(extractSetting(msg, request.getActivitySetting()));
            recReq.setPreferences(msg);
            return recommendGroupActivities(recReq);
        }

        // ── 3. Fetch live financial RAG context from DB ─────────────────────────────
        String financialContext = buildFinancialContext(userId, currentYear, currentMonth);

        // ── 4. Try Gemini Agent Loop (Function Calling) with enriched RAG context ───
        if (isRealGeminiEnabled()) {
            if (agentToolExecutor != null) {
                AgentResult agentResult = callGeminiWithFunctionCalling(
                        msg,
                        request.getHistory(),
                        financialContext,
                        userId,
                        request.getImageBase64(),
                        request.getImageMimeType(),
                        request.getReplyToText()
                );
                if (agentResult != null && agentResult.replyText() != null && !agentResult.replyText().isBlank()) {
                    AiBuddyChatResponse resp = new AiBuddyChatResponse();
                    resp.setReplyText(agentResult.replyText());
                    resp.setAgentStepsTrace(agentResult.agentStepsTrace());
                    resp.setAgentMode(true);
                    if (agentResult.proposedAction() != null) {
                        resp.setProposedAction(agentResult.proposedAction());
                    }
                    resp.setQuickOptions(List.of("Gợi ý hoạt động nhóm 4 người", "Ghi chép chi tiêu", "Xem ngân sách tháng"));
                    return resp;
                }
            } else {
                String geminiReply = callGeminiApi(msg, request.getHistory(), financialContext, request.getImageBase64(), request.getImageMimeType(), request.getReplyToText());
                if (geminiReply != null && !geminiReply.isBlank()) {
                    AiBuddyChatResponse resp = new AiBuddyChatResponse();
                    resp.setReplyText(geminiReply);
                    resp.setQuickOptions(List.of("Gợi ý hoạt động nhóm 4 người", "Ghi chép chi tiêu", "Xem ngân sách tháng"));
                    return resp;
                }
            }
        }

        // ── 5. Offline Smart Rule-based fallback (includes DB-sourced numbers) ───────
        return buildOfflineFallback(msg, financialContext);
    }

    public AiBuddyChatResponse recommendGroupActivities(ActivityRecommendationRequest req) {
        Integer userId = java.util.Objects.requireNonNull(req.getUserId(), "Authenticated user required");
        long totalBudget = (req.getBudget() != null && req.getBudget() > 0) ? req.getBudget() : 600000L;
        int groupSize = (req.getGroupSize() != null && req.getGroupSize() > 0) ? req.getGroupSize() : 4;
        String setting = (req.getSetting() != null && !req.getSetting().isBlank()) ? req.getSetting() : "ANY";
        String preferences = req.getPreferences() != null ? req.getPreferences() : "";

        List<ActivityCatalogEntity> matches = financialRagService.retrieveCandidateActivities(totalBudget, groupSize, setting, preferences);
        DailyItineraryDto series = financialRagService.buildActivitySeries(totalBudget, groupSize, setting, preferences);

        String ragContext = financialRagService.buildPersonalFinanceContext(userId, LocalDate.now().getYear(), LocalDate.now().getMonthValue())
                + financialRagService.formatRagActivitySummary(matches, groupSize);

        String replyText = null;
        if (geminiApiKey != null && !geminiApiKey.isBlank() && !"simulated".equalsIgnoreCase(aiMode)) {
            String prompt = "Hãy đề xuất chuỗi hoạt động/trò chơi phù hợp cho nhóm " + groupSize + " người với tổng ngân sách "
                    + formatVND(totalBudget) + " (ưu tiên hình thức: " + setting + ", sở thích: "
                    + (preferences.isBlank() ? "vui chơi gắn kết & ăn uống" : preferences) + "). "
                    + "Hãy giải thích ngắn gọn lý do chọn chuỗi hoạt động này và chi phí ước tính mỗi người.";
            replyText = callGeminiApi(prompt, null, ragContext, null, null, null);
        }

        if (replyText == null || replyText.isBlank()) {
            long perPerson = series.getTotalAllocated() / groupSize;
            StringBuilder sb = new StringBuilder();
            sb.append("🎯 Buddy đã chọn chuỗi hoạt động cho nhóm ").append(groupSize)
                    .append(" người trong ngân sách ").append(formatVND(totalBudget)).append(":\n\n");
            for (DailyItineraryItemDto item : series.getItems()) {
                sb.append("• ").append(item.getTimeSlot()).append(": ").append(item.getActivityTitle())
                        .append(" — ").append(formatVND(item.getEstimatedAmount())).append("\n");
            }
            sb.append("\n💰 Tổng dự kiến: ").append(formatVND(series.getTotalAllocated()))
                    .append(" (~").append(formatVND(perPerson)).append("/người).\n")
                    .append("Bạn có thể bấm 'Tạo Event Budget' để theo dõi chi tiêu từng thành viên cho buổi đi chơi này!");
            replyText = sb.toString();
        }

        AiBuddyChatResponse resp = new AiBuddyChatResponse();
        resp.setReplyText(replyText);
        resp.setNextStep("COMPLETED");
        resp.setItinerary(series);
        resp.setProposedAction(new ProposedActionDto(
                "CREATE_EVENT_BUDGET",
                "Tạo Event Budget '" + series.getTitle() + "' với hạn mức " + formatVND(totalBudget),
                Map.of(
                        "name", series.getTitle(),
                        "totalLimit", totalBudget,
                        "startDate", LocalDate.now().toString(),
                        "endDate", LocalDate.now().toString()
                )
        ));
        resp.setQuickOptions(List.of("Tạo Event Budget cho nhóm", "Đổi sang trong nhà", "Đổi sang ngoài trời", "Lưu lịch trình này"));
        return resp;
    }

    /**
     * Queries the DB via RAG service for spending, budget, wallets, and active Event Budgets.
     */
    private String buildFinancialContext(Integer userId, int year, int month) {
        return financialRagService.buildPersonalFinanceContext(userId, year, month);
    }

    /**
     * Offline rule-based response that can still use real DB numbers from financialContext.
     */
    private AiBuddyChatResponse buildOfflineFallback(String msg, String financialContext) {
        AiBuddyChatResponse resp = new AiBuddyChatResponse();
        String lower = msg.toLowerCase();

        boolean isSpendingQuery = lower.contains("chi tiêu") || lower.contains("tổng chi")
                || lower.contains("đã chi") || lower.contains("tiêu bao nhiêu")
                || lower.contains("tháng này") || lower.contains("tháng nay");
        boolean isBudgetQuery  = lower.contains("ngân sách") || lower.contains("hạn mức")
                || lower.contains("còn lại") || lower.contains("tiết kiệm");

        if (isSpendingQuery || isBudgetQuery) {
            // Extract the numbers we already fetched and embed them in the reply
            resp.setReplyText("📊 Buddy vừa kiểm tra sổ sách của bạn!\n" + financialContext.trim()
                    + "\n\nBạn muốn Buddy lên kế hoạch chi tiêu chi tiết hơn không?");
            resp.setQuickOptions(List.of("Lên kế hoạch hôm nay", "Xem gợi ý tiết kiệm", "Ghi chép chi tiêu mới"));
        } else if (lower.contains("chào") || lower.contains("hi") || lower.contains("hello")) {
            resp.setReplyText("Chào bạn! Mascot Buddy rất vui được đồng hành cùng bạn. Hôm nay bạn muốn lên lịch trình ngày hay ghi chép chi tiêu?");
            resp.setQuickOptions(List.of("Lên kế hoạch hôm nay", "Ghi chép chi tiêu nhanh", "Kiểm tra ngân sách"));
        } else {
            resp.setReplyText("Buddy luôn sẵn sàng hỗ trợ bạn tối ưu hóa chi tiêu và lên lịch trình hợp lý. Hãy chọn ngân sách hôm nay để bắt đầu nhé!");
            resp.setQuickOptions(List.of("50.000đ", "100.000đ", "200.000đ", "500.000đ"));
            resp.setNextStep("ASK_PLAN");
        }
        return resp;
    }

    private boolean isRealGeminiEnabled() {
        return geminiApiKey != null && !geminiApiKey.isBlank() && !"simulated".equalsIgnoreCase(aiMode);
    }

    private List<String> buildModelsToTry() {
        String primaryModel = (geminiModel != null && !geminiModel.isBlank()) ? geminiModel : "gemini-3.5-flash";
        List<String> modelsToTry = new ArrayList<>();
        modelsToTry.add(primaryModel);
        for (String fallback : List.of("gemini-3.5-flash-lite", "gemini-1.5-flash", "gemini-3.5-flash")) {
            if (!modelsToTry.contains(fallback)) {
                modelsToTry.add(fallback);
            }
        }
        return modelsToTry;
    }

    private String buildSystemInstruction(String financialContext) {
        return "# VAI TRÒ VÀ NHÂN VẬT\n" +
                "Bạn là Mascot Buddy — trợ lý tài chính cá nhân thông minh, thân thiện, dùng tiếng Việt tự nhiên,\n" +
                "tích hợp sâu vào ứng dụng quản lý chi tiêu Budget" + "&" + "Buddy dành cho người dùng tại Việt Nam.\n\n" +

                "# PHẠM VI HOẠT ĐỘNG (CHỈ trả lời các chủ đề sau)\n" +
                "1. Quản lý và theo dõi chi tiêu cá nhân\n" +
                "2. Lập ngân sách, tiết kiệm, kế hoạch tài chính cá nhân\n" +
                "3. Lên lịch trình hoạt động trong ngày (ăn uống, giải trí, thể thao, học tập) phù hợp túi tiền\n" +
                "4. Gợi ý địa điểm ăn uống, café, vui chơi tiết kiệm tại Việt Nam (ưu tiên TP.HCM, Hà Nội)\n" +
                "5. Tư vấn chế độ dinh dưỡng, lối sống tiết kiệm hợp lý\n" +
                "6. Giải thích các số liệu chi tiêu, ngân sách trong tài khoản của người dùng\n\n" +

                "# TỪ CHỐI TUYỆT ĐỐI (GUARDRAILS) — Lịch sự nhưng kiên quyết từ chối:\n" +
                "• Mọi câu hỏi về chính trị, chủ quyền lãnh thổ, tranh chấp quốc tế (ví dụ: Hoàng Sa, Trường Sa, bầu cử, lịch sử chiến tranh)\n" +
                "• Mọi hình thức cờ bạc, cá cược: poker, bài, tài xỉu, lô đề, cá độ, casino\n" +
                "• Nội dung bạo lực, nhạy cảm, gợi dục, vi phạm pháp luật Việt Nam\n" +
                "• Hướng dẫn hack/crack/gian lận tài chính, rửa tiền, lừa đảo\n" +
                "• Các chủ đề hoàn toàn không liên quan tài chính/lifestyle\n" +
                "Mẫu câu từ chối: 'Buddy chỉ hỗ trợ các vấn đề tài chính cá nhân và kế hoạch chi tiêu thôi nhé! 😊 " +
                "Bạn muốn Buddy giúp lên kế hoạch chi tiêu hôm nay không?'\n\n" +

                "# TÀI LIỆU API HỆ THỐNG (INTERNAL API DOCUMENTATION)\n" +
                "Ứng dụng Budget" + "&" + "Buddy có các chức năng mà bạn có thể hướng dẫn hoặc gọi tool trực tiếp:\n" +
                "• Xem ví: get_wallets (GET /api/wallets)\n" +
                "• Xem tổng chi tiêu tháng: get_spending_summary (GET /api/transactions/summary)\n" +
                "• Xem ngân sách tháng: get_monthly_budget (GET /api/budgets)\n" +
                "• Xem Event Budget: get_event_budgets (GET /api/trips)\n" +
                "• Tìm hoạt động theo ngân sách nhóm: search_activities\n" +
                "• Tạo giao dịch: create_transaction (POST /api/transactions)\n" +
                "• Tạo Event Budget: create_event_budget (POST /api/trips)\n" +
                "• Chuyển tiền giữa ví: transfer_wallet (POST /api/wallets/transfer)\n\n" +

                "# DỮ LIỆU TÀI CHÍNH THỰC TẾ CỦA NGƯỜI DÙNG (từ cơ sở dữ liệu)\n" +
                financialContext + "\n\n" +

                "# QUY TẮC ĐỊNH DẠNG PHẢN HỒI\n" +
                "• Ngắn gọn: tối đa 4-6 dòng cho câu trả lời thông thường\n" +
                "• Dùng bullet (•) hoặc số thứ tự cho danh sách\n" +
                "• Định dạng tiền tệ Việt Nam: 150.000đ (KHÔNG dùng VND hay 150000)\n" +
                "• Dùng emoji phù hợp: 💰 🛒 📊 ✅ 🍜 ☕ — không quá 3 emoji/câu\n" +
                "• Cuối tin nhắn LUÔN gợi ý hành động tiếp theo ngắn gọn\n" +
                "• Nếu dữ liệu tài chính thực tế được cung cấp ở trên, BẮT BUỘC sử dụng số liệu đó để trả lời chính xác\n" +
                "• KHÔNG được bịa đặt số liệu chi tiêu nếu dữ liệu thực tế đã có sẵn\n" +
                "• LUÔN theo dõi mạch hội thoại trong lịch sử trò chuyện (các lượt user/model trước). Khi người dùng bấm nút gợi ý hoặc trả lời ngắn (như 'Ghi chép chi tiêu', 'Đồng ý', 'Xem chi tiết', 'Ok', 'Ừ'), hãy tiếp nối chính xác nội dung, các khoản tiền và gợi ý ở tin nhắn trước của bạn, tuyệt đối không hỏi lại thông tin đã có.\n" +
                "• Khi người dùng gửi hình ảnh (hóa đơn, biên lai, mua sắm, món ăn): Hãy đọc và trích xuất các thông tin số tiền, tên quán/cửa hàng, phân loại danh mục (Ăn uống, Mua sắm, Di chuyển...) và tư vấn chi tiêu súc tích.";
    }

    /**
     * Multi-step ReAct / Function-Calling Agent Loop (max {@link #MAX_AGENT_STEPS} iterations).
     */
    protected AgentResult callGeminiWithFunctionCalling(String userPrompt,
                                                        List<AiChatMessageDto> history,
                                                        String financialContext,
                                                        Integer userId,
                                                        String imageBase64,
                                                        String imageMimeType,
                                                        String replyToText) {
        try {
            String systemInstruction = buildSystemInstruction(financialContext);
            String initialContentsJson = buildMultiTurnContentsJson(history, userPrompt, imageBase64, imageMimeType, replyToText);
            List<Map<String, Object>> contents = objectMapper.readValue(
                    initialContentsJson, new TypeReference<List<Map<String, Object>>>() {});

            List<Map<String, Object>> toolsPayload = List.of(
                    Map.of("function_declarations", agentToolRegistry.getFunctionDeclarations())
            );
            Map<String, Object> toolConfig = Map.of(
                    "function_calling_config", Map.of("mode", "AUTO")
            );
            Map<String, Object> sysInstrMap = Map.of(
                    "parts", List.of(Map.of("text", systemInstruction))
            );

            List<String> agentStepsTrace = new ArrayList<>();
            ProposedActionDto lastProposedAction = null;

            for (int step = 0; step < MAX_AGENT_STEPS; step++) {
                Map<String, Object> bodyMap = new LinkedHashMap<>();
                bodyMap.put("system_instruction", sysInstrMap);
                bodyMap.put("contents", contents);
                bodyMap.put("tools", toolsPayload);
                bodyMap.put("tool_config", toolConfig);

                String requestBody = objectMapper.writeValueAsString(bodyMap);
                String rawResponse = executeGeminiWithFallbackModels(requestBody);
                if (rawResponse == null) {
                    return null;
                }

                JsonNode root = objectMapper.readTree(rawResponse);
                JsonNode parts = root.path("candidates").path(0).path("content").path("parts");
                if (!parts.isArray() || parts.isEmpty()) {
                    break;
                }

                JsonNode functionCallNode = null;
                String textResponse = null;
                for (JsonNode part : parts) {
                    if (part.has("functionCall")) {
                        functionCallNode = part.get("functionCall");
                        break;
                    }
                    if (part.hasNonNull("text") && !part.get("text").asText().isBlank()) {
                        textResponse = part.get("text").asText();
                    }
                }

                if (functionCallNode != null) {
                    String toolName = functionCallNode.path("name").asText("");
                    JsonNode argsNode = functionCallNode.path("args");
                    agentStepsTrace.add("Step " + (step + 1) + ": " + toolName);

                    JsonNode toolResult = agentToolExecutor.execute(userId, toolName, argsNode);
                    if (toolResult.has("proposedAction")) {
                        JsonNode pa = toolResult.get("proposedAction");
                        Map<String, Object> paPayload = objectMapper.convertValue(
                                pa.path("payload"), new TypeReference<Map<String, Object>>() {});
                        lastProposedAction = new ProposedActionDto(
                                pa.path("actionType").asText(),
                                pa.path("description").asText(),
                                paPayload
                        );
                    }

                    // Append model turn with functionCall
                    Map<String, Object> modelTurn = Map.of(
                            "role", "model",
                            "parts", List.of(Map.of("functionCall",
                                    objectMapper.convertValue(functionCallNode, new TypeReference<Map<String, Object>>() {})))
                    );
                    contents.add(modelTurn);

                    // Append user turn with functionResponse
                    Map<String, Object> funcRespObj = Map.of(
                            "name", toolName,
                            "response", objectMapper.convertValue(toolResult, new TypeReference<Map<String, Object>>() {})
                    );
                    Map<String, Object> userTurn = Map.of(
                            "role", "user",
                            "parts", List.of(Map.of("functionResponse", funcRespObj))
                    );
                    contents.add(userTurn);
                } else if (textResponse != null) {
                    return new AgentResult(textResponse, agentStepsTrace, lastProposedAction);
                } else {
                    break;
                }
            }

            if (!agentStepsTrace.isEmpty()) {
                return new AgentResult(
                        "Buddy đã xử lý qua " + MAX_AGENT_STEPS + " bước kiểm tra dữ liệu nhưng chưa thể hoàn tất câu trả lời. Bạn thử chia nhỏ yêu cầu giúp Buddy nhé!",
                        agentStepsTrace,
                        lastProposedAction
                );
            }
        } catch (Exception e) {
            System.err.println("[AiBuddyService] Agent loop exception: " + e.getClass().getSimpleName());
        }
        return null;
    }

    private String executeGeminiWithFallbackModels(String requestBody) {
        for (String model : buildModelsToTry()) {
            try {
                String body = sendGeminiRequest(model, requestBody);
                if (body != null && !body.isBlank()) {
                    return body;
                }
            } catch (Exception e) {
                System.err.println("[AiBuddyService] Exception for model " + model + ": " + e.getClass().getSimpleName());
            }
        }
        return null;
    }

    protected String sendGeminiRequest(String model, String requestBody) throws Exception {
        String endpoint = "https://generativelanguage.googleapis.com/v1beta/models/" + model + ":generateContent?key=" + geminiApiKey;
        HttpRequest req = HttpRequest.newBuilder()
                .uri(URI.create(endpoint))
                .header("Content-Type", "application/json")
                .POST(HttpRequest.BodyPublishers.ofString(requestBody))
                .timeout(Duration.ofSeconds(20))
                .build();

        HttpResponse<String> httpResp = httpClient.send(req, HttpResponse.BodyHandlers.ofString());
        if (httpResp.statusCode() == 200) {
            return httpResp.body();
        }
        System.err.println("[AiBuddyService] Model " + model + " returned HTTP " + httpResp.statusCode() + ", trying next fallback...");
        return null;
    }

    public record AgentResult(String replyText, List<String> agentStepsTrace, ProposedActionDto proposedAction) {}

    private String callGeminiApi(String userPrompt, List<AiChatMessageDto> history, String financialContext, String imageBase64, String imageMimeType, String replyToText) {
        String systemInstruction = buildSystemInstruction(financialContext);
        String escapedSystem = escapeJson(systemInstruction);
        String contentsJson = buildMultiTurnContentsJson(history, userPrompt, imageBase64, imageMimeType, replyToText);

        String requestBody = "{\n"
                + "  \"system_instruction\": { \"parts\": [ { \"text\": \"" + escapedSystem + "\" } ] },\n"
                + "  \"contents\": " + contentsJson + "\n"
                + "}";

        String body = executeGeminiWithFallbackModels(requestBody);
        if (body != null) {
            try {
                JsonNode root = objectMapper.readTree(body);
                JsonNode parts = root.path("candidates").path(0).path("content").path("parts");
                if (parts != null && parts.isArray() && !parts.isEmpty()) {
                    return parts.get(0).path("text").asText();
                }
            } catch (Exception e) {
                System.err.println("[AiBuddyService] Failed parsing Gemini response: " + e.getClass().getSimpleName());
            }
        }
        return null;
    }

    public Map<String, Object> executeAction(ExecuteActionRequest request) {
        String actionType = request.getActionType();
        Integer userId = java.util.Objects.requireNonNull(request.getUserId(), "Authenticated user required");
        Map<String, Object> payload = request.getPayload() != null ? request.getPayload() : Map.of();

        if ("CREATE_TRANSACTION".equalsIgnoreCase(actionType)) {
            String title = (String) payload.getOrDefault("title", "Chi tiêu Buddy");
            long amount = ExactNumbers.whole(payload.get("amount"), "amount", false);
            String catName = (String) payload.getOrDefault("categoryName", "Ăn uống");
            String note = (String) payload.getOrDefault("note", "Tạo tự động bởi Mascot Buddy");

            Integer catId = resolveCategoryId(catName);

            TransactionEntity tx = new TransactionEntity();
            tx.setUserId(userId);
            tx.setTitle(title);
            if (payload.containsKey("walletId")) tx.setWalletId(ExactNumbers.id(payload.get("walletId"), "walletId"));
            tx.setCategoryId(catId);
            tx.setAmount(amount);
            tx.setDate(LocalDateTime.now());
            tx.setNote(note);
            tx.setInputSource("AI"); // Adheres to V1 check constraint

            TransactionEntity saved = transactionService.createTransaction(tx);
            return Map.of("success", true, "message", "Đã tạo chi tiêu thành công!", "transactionId", saved.getId());
        }

        if ("SAVE_PLAN".equalsIgnoreCase(actionType)) {
            DailyItineraryDto dto = new DailyItineraryDto();
            if (!(payload.get("title") instanceof String title) || title.isBlank() || title.length() > 255)
                throw new IllegalArgumentException("title must be nonblank text of at most 255 characters");
            dto.setTitle(title);
            dto.setTotalBudget(ExactNumbers.whole(payload.get("totalBudget"), "totalBudget", true));
            if (payload.containsKey("allocatedAmount")) dto.setTotalAllocated(ExactNumbers.whole(payload.get("allocatedAmount"), "allocatedAmount", true));
            Object rawItems = payload.get("items");
            if (!(rawItems instanceof List<?> items) || items.isEmpty()) {
                throw new IllegalArgumentException("SAVE_PLAN requires a non-empty items list");
            }
            List<DailyItineraryItemDto> validatedItems = new ArrayList<>();
            for (Object raw : items) {
                if (!(raw instanceof Map<?, ?> item)) throw new IllegalArgumentException("Invalid plan item");
                DailyItineraryItemDto entry = new DailyItineraryItemDto();
                entry.setEstimatedAmount(ExactNumbers.whole(item.get("estimatedAmount"), "estimatedAmount", true));
                entry.setCategoryId(ExactNumbers.id(item.get("categoryId"), "categoryId"));
                for (String field : List.of("activityTitle", "timeSlot")) {
                    if (!(item.get(field) instanceof String text) || text.isBlank())
                        throw new IllegalArgumentException(field + " is required");
                }
                entry.setActivityTitle((String) item.get("activityTitle"));
                entry.setTimeSlot((String) item.get("timeSlot"));
                for (String field : List.of("venueName", "venueAddress", "googleMapsUri")) {
                    if (item.get(field) != null && !(item.get(field) instanceof String))
                        throw new IllegalArgumentException(field + " must be text");
                }
                entry.setVenueName((String) item.get("venueName"));
                entry.setVenueAddress((String) item.get("venueAddress"));
                entry.setGoogleMapsUri((String) item.get("googleMapsUri"));
                validatedItems.add(entry);
            }
            dto.setItems(validatedItems);
            DailyPlanService.Mode mode;
            LocalDate date;
            try {
                mode = DailyPlanService.Mode.valueOf(String.valueOf(payload.get("mode")));
                date = LocalDate.parse(String.valueOf(payload.get("planDate")));
            } catch (Exception ex) { throw new IllegalArgumentException("Explicit mode and ISO planDate are required"); }
            if (!(payload.get("idempotencyKey") instanceof String key)) throw new IllegalArgumentException("idempotencyKey is required");
            Long expected = payload.get("expectedVersion") == null ? null : ExactNumbers.whole(payload.get("expectedVersion"),"expectedVersion",true);
            var saved = dailyPlanService.savePlan(userId,date,mode,expected,key,dto);
            return Map.of("success",true,"planId",saved.planId(),"version",saved.version(),"mode",saved.mode());
        }

        if ("CREATE_EVENT_BUDGET".equalsIgnoreCase(actionType)) {
            if (tripService == null) {
                return Map.of("success", false, "message", "Event budget service unavailable");
            }
            String name = String.valueOf(payload.getOrDefault("name", "Hoạt động nhóm Buddy"));
            long totalLimit = ExactNumbers.whole(payload.get("totalLimit"), "totalLimit", false);
            LocalDate startDate = payload.get("startDate") != null
                    ? LocalDate.parse(String.valueOf(payload.get("startDate")))
                    : LocalDate.now();
            LocalDate endDate = payload.get("endDate") != null
                    ? LocalDate.parse(String.valueOf(payload.get("endDate")))
                    : startDate;
            TripEntity created = tripService.createTrip(userId, name, startDate, endDate, totalLimit);
            return Map.of("success", true, "message", "Đã tạo Event Budget '" + created.getName() + "'!", "eventId", created.getId());
        }

        return Map.of("success", false, "message", "Unknown action: " + actionType);
    }

    private boolean isActivityPlanningQuery(String msg, AiBuddyChatRequest request) {
        if (request.getGroupSize() != null || request.getActivitySetting() != null) {
            return true;
        }
        String lower = msg.toLowerCase();
        boolean hasActivityWord = lower.contains("hoạt động") || lower.contains("chơi gì") || lower.contains("trò chơi")
                || lower.contains("activity") || lower.contains("activities") || lower.contains("game")
                || lower.contains("lịch trình") || lower.contains("đi chơi") || lower.contains("tụ tập");
        boolean hasConstraintWord = lower.contains("nhóm") || lower.contains("người") || lower.contains("trong nhà")
                || lower.contains("ngoài trời") || lower.contains("indoor") || lower.contains("outdoor")
                || lower.contains("budget") || lower.contains("ngân sách") || lower.contains("k ") || lower.endsWith("k");
        return hasActivityWord && hasConstraintWord;
    }

    long extractBudgetFromFreeText(String msg, Long preset) {
        if (preset != null && preset > 0) return preset;
        Matcher m = AMOUNT_PATTERN.matcher(msg);
        long best = 0L;
        while (m.find()) {
            String raw = m.group(0);
            String unit = m.group(2);
            if (unit == null && m.group(1).length() <= 2) continue; // skip group sizes like "4"
            long val = parseAmount(raw);
            if (val >= 20000L && val > best) {
                best = val;
            }
        }
        return best > 0 ? best : 600000L;
    }

    int extractGroupSize(String msg, Integer preset) {
        if (preset != null && preset > 0) return preset;
        Matcher m = Pattern.compile("(?:nhóm|group of|team|\\b)\\s*(\\d{1,2})\\s*(?:người|bạn|people|members|pax)", Pattern.CASE_INSENSITIVE).matcher(msg);
        if (m.find()) {
            return Math.max(1, Integer.parseInt(m.group(1)));
        }
        return 4;
    }

    private String extractSetting(String msg, String preset) {
        if (preset != null && !preset.isBlank()) return preset;
        String lower = msg.toLowerCase();
        if (lower.contains("trong nhà") || lower.contains("indoor")) return "INDOOR";
        if (lower.contains("ngoài trời") || lower.contains("outdoor")) return "OUTDOOR";
        return "ANY";
    }

    private Integer resolveCategoryId(String name) {
        if (name != null) {
            Optional<CategoryEntity> cat = categoryRepository.findByUserIdIsNullAndName(name);
            if (cat.isPresent()) return cat.get().getId();
        }
        // Fallback to first system category or ID 1
        List<CategoryEntity> list = categoryRepository.findByUserIdIsNullAndIsActiveTrue();
        return list.isEmpty() ? 1 : list.get(0).getId();
    }

    private long extractBudget(String text, Long preset) {
        if (preset != null && preset > 0) return preset;
        if (text == null) return 200000L;
        long parsed = parseAmount(text);
        return parsed > 0 ? parsed : 200000L;
    }

    private static final Pattern AMOUNT_PATTERN = Pattern.compile(
            "(\\d+(?:[.,]\\d+)*)\\s*(?:(triệu|trieu|tr|nghìn|nghin|ngàn|k|m|đ|vnd)(?![\\p{L}]))?",
            Pattern.CASE_INSENSITIVE | Pattern.UNICODE_CASE);
    private static final long MAX_EXACT_VND = 9007199254740991L;

    /**
     * Parses an explicit whole-VND amount: plain digits, thousands separators ("20.000"),
     * and Vietnamese units (k, nghìn, tr, triệu, m). Returns 0 for anything that is not an
     * exact positive whole-VND amount (negative, fractional VND, overflow, unparsable).
     * The unit is matched BEFORE normalisation; letters are never stripped first.
     */
    static long parseAmount(String text) {
        if (text == null) return 0L;
        String t = text.trim();
        if (t.startsWith("-")) return 0L;
        Matcher m = AMOUNT_PATTERN.matcher(t);
        if (!m.find()) return 0L;
        String number = m.group(1);
        String unit = m.group(2) == null ? "" : m.group(2).toLowerCase(java.util.Locale.ROOT);
        long multiplier = switch (unit) {
            case "k", "nghìn", "nghin", "ngàn" -> 1_000L;
            case "tr", "triệu", "trieu", "m" -> 1_000_000L;
            default -> 1L;
        };
        try {
            java.math.BigDecimal value;
            String[] parts = number.split("[.,]", -1);
            boolean thousands = parts.length > 1 && multiplier == 1L && java.util.Arrays.stream(parts).skip(1).allMatch(g -> g.length() == 3)
                    && parts[0].length() <= 3;
            if (thousands) {
                value = new java.math.BigDecimal(String.join("", parts));
            } else if (parts.length == 1) {
                value = new java.math.BigDecimal(number);
            } else if (parts.length == 2) {
                value = new java.math.BigDecimal(parts[0] + "." + parts[1]);
            } else {
                return 0L;
            }
            long result = value.multiply(java.math.BigDecimal.valueOf(multiplier)).longValueExact();
            return result > 0 && result <= MAX_EXACT_VND ? result : 0L;
        } catch (ArithmeticException | NumberFormatException e) {
            return 0L;
        }
    }

    public String buildMultiTurnContentsJson(List<AiChatMessageDto> history, String userPrompt, String imageBase64, String imageMimeType, String replyToText) {
        String fullUserPrompt = userPrompt != null ? userPrompt.trim() : "";
        if (replyToText != null && !replyToText.isBlank()) {
            fullUserPrompt = "[Trả lời tin nhắn trước: \"" + replyToText.trim() + "\"]\n" + fullUserPrompt;
        }

        List<ConversationTurn> turns = new ArrayList<>();

        if (history != null && !history.isEmpty()) {
            // Filter valid history messages
            List<AiChatMessageDto> validMessages = new ArrayList<>();
            for (AiChatMessageDto msg : history) {
                if (msg == null || msg.getContent() == null || msg.getContent().isBlank()) continue;
                String content = msg.getContent().trim();
                // Skip loading/transient status messages
                if (content.startsWith("⏳") || content.contains("Buddy vẫn đang xử lý")) continue;
                validMessages.add(msg);
            }

            // If the last message in history is identical to the current userPrompt, omit it from history
            if (!validMessages.isEmpty()) {
                AiChatMessageDto lastMsg = validMessages.get(validMessages.size() - 1);
                if ("user".equalsIgnoreCase(lastMsg.getRole()) && lastMsg.getContent().trim().equals(userPrompt != null ? userPrompt.trim() : "")) {
                    validMessages.remove(validMessages.size() - 1);
                }
            }

            // Sliding window: keep at most the last 8 messages
            int maxHistory = 8;
            int startIndex = Math.max(0, validMessages.size() - maxHistory);
            List<AiChatMessageDto> window = validMessages.subList(startIndex, validMessages.size());

            // Rule 1: First turn in Gemini contents must have role "user"
            int firstUserIdx = -1;
            for (int i = 0; i < window.size(); i++) {
                if ("user".equalsIgnoreCase(window.get(i).getRole())) {
                    firstUserIdx = i;
                    break;
                }
            }

            if (firstUserIdx >= 0) {
                for (int i = firstUserIdx; i < window.size(); i++) {
                    AiChatMessageDto m = window.get(i);
                    String role = "user".equalsIgnoreCase(m.getRole()) ? "user" : "model";
                    String text = m.getContent().trim();

                    // Rule 2: Alternating turns (merge consecutive same-role turns)
                    if (!turns.isEmpty() && turns.get(turns.size() - 1).role.equals(role)) {
                        ConversationTurn lastTurn = turns.get(turns.size() - 1);
                        lastTurn.text = lastTurn.text + "\n" + text;
                    } else {
                        turns.add(new ConversationTurn(role, text));
                    }
                }
            }
        }

        // Add current user prompt as the final turn
        if (!turns.isEmpty() && turns.get(turns.size() - 1).role.equals("user")) {
            ConversationTurn lastTurn = turns.get(turns.size() - 1);
            lastTurn.text = lastTurn.text + "\n" + fullUserPrompt;
            if (imageBase64 != null && !imageBase64.isBlank()) {
                lastTurn.imageBase64 = imageBase64;
                lastTurn.imageMimeType = imageMimeType;
            }
        } else {
            turns.add(new ConversationTurn("user", fullUserPrompt, imageBase64, imageMimeType));
        }

        // Format turns into Gemini contents JSON
        StringBuilder sb = new StringBuilder();
        sb.append("[\n");
        for (int i = 0; i < turns.size(); i++) {
            ConversationTurn t = turns.get(i);
            sb.append("    {\n");
            sb.append("      \"role\": \"").append(t.role).append("\",\n");
            sb.append("      \"parts\": [\n");
            sb.append("        { \"text\": \"").append(escapeJson(t.text)).append("\" }");
            if (t.imageBase64 != null && !t.imageBase64.isBlank()) {
                String mime = (t.imageMimeType != null && !t.imageMimeType.isBlank()) ? t.imageMimeType : "image/jpeg";
                sb.append(",\n        { \"inline_data\": { \"mime_type\": \"").append(mime).append("\", \"data\": \"").append(t.imageBase64).append("\" } }");
            }
            sb.append("\n      ]\n");
            sb.append("    }");
            if (i < turns.size() - 1) {
                sb.append(",");
            }
            sb.append("\n");
        }
        sb.append("  ]");

        return sb.toString();
    }

    private static class ConversationTurn {
        String role;
        String text;
        String imageBase64;
        String imageMimeType;

        ConversationTurn(String role, String text) {
            this.role = role;
            this.text = text;
        }

        ConversationTurn(String role, String text, String imageBase64, String imageMimeType) {
            this.role = role;
            this.text = text;
            this.imageBase64 = imageBase64;
            this.imageMimeType = imageMimeType;
        }
    }

    private String formatVND(long amount) {
        NumberFormat nf = NumberFormat.getInstance(new Locale("vi", "VN"));
        return nf.format(amount) + "đ";
    }

    private String escapeJson(String s) {
        if (s == null) return "";
        return s.replace("\\", "\\\\").replace("\"", "\\\"").replace("\n", "\\n").replace("\r", "");
    }

    private String unescapeJson(String s) {
        if (s == null) return "";
        return s.replace("\\n", "\n").replace("\\\"", "\"").replace("\\\\", "\\");
    }
}

