package com.budgetbuddy.service.ai;

import com.budgetbuddy.dto.ai.*;
import com.budgetbuddy.entity.CategoryEntity;
import com.budgetbuddy.entity.DailyPlanEntity;
import com.budgetbuddy.entity.TransactionEntity;
import com.budgetbuddy.repository.CategoryRepository;
import com.budgetbuddy.service.BudgetService;
import com.budgetbuddy.service.TransactionService;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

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

    private final PlaceSearchService placeSearchService;
    private final DailyPlanService dailyPlanService;
    private final TransactionService transactionService;
    private final BudgetService budgetService;
    private final CategoryRepository categoryRepository;

    private final HttpClient httpClient = HttpClient.newBuilder()
            .connectTimeout(Duration.ofSeconds(15))
            .build();

    public AiBuddyService(PlaceSearchService placeSearchService,
                           DailyPlanService dailyPlanService,
                           TransactionService transactionService,
                           BudgetService budgetService,
                           CategoryRepository categoryRepository) {
        this.placeSearchService = placeSearchService;
        this.dailyPlanService = dailyPlanService;
        this.transactionService = transactionService;
        this.budgetService = budgetService;
        this.categoryRepository = categoryRepository;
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
        Integer userId = request.getUserId() != null ? request.getUserId() : 1;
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

        // ── 2. Fetch live financial context from DB ──────────────────────────────────
        String financialContext = buildFinancialContext(userId, currentYear, currentMonth);

        // ── 3. Try Gemini with enriched system prompt ────────────────────────────────
        System.out.println("[AiBuddyService] handleFreeChat: key=" +
                (geminiApiKey != null ? "PRESENT(len=" + geminiApiKey.length() + ")" : "NULL") +
                ", aiMode=" + aiMode + ", model=" + geminiModel);
        if (geminiApiKey != null && !geminiApiKey.isBlank() && !"simulated".equalsIgnoreCase(aiMode)) {
            String geminiReply = callGeminiApi(msg, request.getHistory(), financialContext, request.getImageBase64(), request.getImageMimeType(), request.getReplyToText());
            if (geminiReply != null && !geminiReply.isBlank()) {
                AiBuddyChatResponse resp = new AiBuddyChatResponse();
                resp.setReplyText(geminiReply);
                resp.setQuickOptions(List.of("Lên kế hoạch hôm nay", "Ghi chép chi tiêu", "Xem ngân sách tháng"));
                return resp;
            }
        }

        // ── 4. Offline Smart Rule-based fallback (includes DB-sourced numbers) ───────
        return buildOfflineFallback(msg, financialContext);
    }

    /**
     * Queries the DB for spending summary and budget of the given user/month,
     * returns a human-readable Vietnamese paragraph to inject into the prompt.
     */
    private String buildFinancialContext(Integer userId, int year, int month) {
        StringBuilder sb = new StringBuilder();
        sb.append("\n\n[THÔNG TIN TÀI CHÍNH THỰC TẾ CỦA NGƯỜI DÙNG (lấy từ cơ sở dữ liệu hệ thống)]\n");
        sb.append("Tháng hiện tại: ").append(month).append("/").append(year).append("\n");
        try {
            com.budgetbuddy.dto.SpendingSummaryDto summary =
                    transactionService.getSpendingSummary(userId, year, month);
            sb.append("• Tổng chi tiêu đã ghi nhận trong tháng: ")
              .append(formatVND(summary.getTotalSpending()))
              .append(" (").append(summary.getTransactionCount()).append(" giao dịch)\n");

            // Category breakdown (resolve IDs to names)
            if (summary.getCategorySpending() != null && !summary.getCategorySpending().isEmpty()) {
                sb.append("• Chi tiết theo danh mục:\n");
                summary.getCategorySpending().forEach((catId, spent) -> {
                    String catName = categoryRepository.findById(catId)
                            .map(c -> c.getName()).orElse("Danh mục #" + catId);
                    sb.append("  - ").append(catName).append(": ").append(formatVND(spent)).append("\n");
                });
            }
        } catch (Exception e) {
            sb.append("• (Chưa có dữ liệu chi tiêu tháng này)\n");
            System.err.println("[AiBuddyService] buildFinancialContext spending error: " + e.getMessage());
        }
        try {
            java.util.Optional<com.budgetbuddy.entity.BudgetEntity> budgetOpt =
                    budgetService.getBudgetForMonth(userId, year, month);
            if (budgetOpt.isPresent()) {
                com.budgetbuddy.entity.BudgetEntity budget = budgetOpt.get();
                long limit = budget.getTotalLimit() != null ? budget.getTotalLimit() : 0L;
                sb.append("• Ngân sách tháng đã thiết lập: ").append(formatVND(limit)).append("\n");
            } else {
                sb.append("• Người dùng chưa thiết lập ngân sách cho tháng này.\n");
            }
        } catch (Exception e) {
            System.err.println("[AiBuddyService] buildFinancialContext budget error: " + e.getMessage());
        }
        return sb.toString();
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

    private String callGeminiApi(String userPrompt, List<AiChatMessageDto> history, String financialContext, String imageBase64, String imageMimeType, String replyToText) {
        String primaryModel = (geminiModel != null && !geminiModel.isBlank()) ? geminiModel : "gemini-3.5-flash";
        List<String> modelsToTry = new ArrayList<>();
        modelsToTry.add(primaryModel);
        if (!primaryModel.equals("gemini-3.5-flash-lite")) {
            modelsToTry.add("gemini-3.5-flash-lite");
        }
        if (!primaryModel.equals("gemini-3.5-flash")) {
            modelsToTry.add("gemini-3.5-flash");
        }

        // ════════════════════════════════════════════════════════════════════════
        //  SYSTEM PROMPT — Guardrails + API Documentation + Response Format Rules
        // ════════════════════════════════════════════════════════════════════════
        String systemInstruction =
            "# VAI TRÒ VÀ NHÂN VẬT\n" +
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
            "Ứng dụng Budget" + "&" + "Buddy có các chức năng mà bạn có thể hướng dẫn người dùng sử dụng:\n" +
            "• Xem tổng chi tiêu tháng: GET /api/transactions/summary\n" +
            "• Xem ngân sách tháng: GET /api/budgets\n" +
            "• Tạo giao dịch: POST /api/transactions {amount, categoryName, note, date}\n" +
            "• Tạo chi tiêu qua Buddy: POST /api/ai/buddy/execute-action {actionType, payload}\n" +
            "• Xem lịch trình ngày đã lưu: GET /api/ai/buddy/plans\n\n" +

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

        String escapedSystem = escapeJson(systemInstruction);
        String contentsJson = buildMultiTurnContentsJson(history, userPrompt, imageBase64, imageMimeType, replyToText);

        String requestBody = "{\n"
                + "  \"system_instruction\": { \"parts\": [ { \"text\": \"" + escapedSystem + "\" } ] },\n"
                + "  \"contents\": " + contentsJson + "\n"
                + "}";

        for (String model : modelsToTry) {
            try {
                String endpoint = "https://generativelanguage.googleapis.com/v1beta/models/" + model + ":generateContent?key=" + geminiApiKey;

                HttpRequest req = HttpRequest.newBuilder()
                        .uri(URI.create(endpoint))
                        .header("Content-Type", "application/json")
                        .POST(HttpRequest.BodyPublishers.ofString(requestBody))
                        .timeout(Duration.ofSeconds(20))
                        .build();

                HttpResponse<String> httpResp = httpClient.send(req, HttpResponse.BodyHandlers.ofString());
                if (httpResp.statusCode() == 200) {
                    String body = httpResp.body();
                    com.fasterxml.jackson.databind.JsonNode root = new com.fasterxml.jackson.databind.ObjectMapper().readTree(body);
                    com.fasterxml.jackson.databind.JsonNode parts = root.path("candidates").path(0).path("content").path("parts");
                    if (parts != null && parts.isArray() && parts.size() > 0) {
                        return parts.get(0).path("text").asText();
                    }
                } else {
                    System.err.println("[AiBuddyService] Model " + model + " returned HTTP " + httpResp.statusCode() + ", trying next fallback...");
                }
            } catch (Exception e) {
                System.err.println("[AiBuddyService] Exception for model " + model + ": " + e.getMessage());
            }
        }
        return null;
    }

    public Map<String, Object> executeAction(ExecuteActionRequest request) {
        String actionType = request.getActionType();
        Integer userId = request.getUserId() != null ? request.getUserId() : 1;
        Map<String, Object> payload = request.getPayload() != null ? request.getPayload() : Map.of();

        if ("CREATE_TRANSACTION".equalsIgnoreCase(actionType)) {
            String title = (String) payload.getOrDefault("title", "Chi tiêu Buddy");
            long amount = ((Number) payload.getOrDefault("amount", 0L)).longValue();
            String catName = (String) payload.getOrDefault("categoryName", "Ăn uống");
            String note = (String) payload.getOrDefault("note", "Tạo tự động bởi Mascot Buddy");

            Integer catId = resolveCategoryId(catName);

            TransactionEntity tx = new TransactionEntity();
            tx.setUserId(userId);
            tx.setCategoryId(catId);
            tx.setAmount(amount);
            tx.setDate(LocalDateTime.now());
            tx.setNote(note);
            tx.setInputSource("AI"); // Adheres to V1 check constraint

            TransactionEntity saved = transactionService.createTransaction(tx);
            return Map.of("success", true, "message", "Đã tạo chi tiêu thành công!", "transactionId", saved.getId());
        }

        if ("SAVE_PLAN".equalsIgnoreCase(actionType)) {
            DailyPlanEntity plan = new DailyPlanEntity(
                    userId,
                    LocalDate.now(),
                    (String) payload.getOrDefault("title", "Kế hoạch ngày"),
                    ((Number) payload.getOrDefault("totalBudget", 0L)).longValue(),
                    ((Number) payload.getOrDefault("allocatedAmount", 0L)).longValue()
            );
            DailyPlanEntity saved = dailyPlanService.saveItineraryAsDailyPlan(userId, LocalDate.now(), new DailyItineraryDto());
            return Map.of("success", true, "message", "Đã lưu lịch trình thành công!", "planId", saved.getId());
        }

        return Map.of("success", false, "message", "Unknown action: " + actionType);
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

    private long parseAmount(String text) {
        if (text == null) return 0L;
        String s = text.toLowerCase().replaceAll("[^0-9km.]", "");
        if (s.isEmpty()) {
            Pattern p = Pattern.compile("(\\d+)");
            Matcher m = p.matcher(text);
            if (m.find()) return Long.parseLong(m.group(1));
            return 0L;
        }
        try {
            if (s.contains("tr") || s.contains("m")) {
                double val = Double.parseDouble(s.replaceAll("[^0-9.]", ""));
                return (long) (val * 1000000);
            }
            if (s.contains("k")) {
                double val = Double.parseDouble(s.replaceAll("[^0-9.]", ""));
                return (long) (val * 1000);
            }
            return Long.parseLong(s.replaceAll("[^0-9]", ""));
        } catch (Exception e) {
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

