package com.budgetbuddy.service;

import com.budgetbuddy.dto.ParsedExpenseDto;
import com.budgetbuddy.entity.CategoryEntity;
import com.budgetbuddy.repository.CategoryRepository;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.text.Normalizer;
import java.time.Duration;
import java.time.LocalDateTime;
import java.util.*;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

@Service
public class ExpenseParserService {

    private static final Logger log = LoggerFactory.getLogger(ExpenseParserService.class);

    private final CategoryRepository categoryRepository;
    private final ObjectMapper objectMapper;
    private final HttpClient httpClient;

    @Value("${budgetbuddy.ai.gemini-api-key:}")
    private String geminiApiKey;

    @Value("${budgetbuddy.ai.mode:real}")
    private String aiMode;

    @Value("${budgetbuddy.ai.expense-parser-model:gemini-3.6-flash}")
    private String primaryModel;

    public ExpenseParserService(CategoryRepository categoryRepository) {
        this.categoryRepository = categoryRepository;
        this.objectMapper = new ObjectMapper();
        this.httpClient = HttpClient.newBuilder()
                .connectTimeout(Duration.ofSeconds(5))
                .build();
    }

    public List<ParsedExpenseDto> parseExpenses(String text) {
        if (text == null || text.trim().isEmpty()) {
            return Collections.emptyList();
        }

        // 1. Try Gemini AI Pipeline if configured and not simulated
        if (geminiApiKey != null && !geminiApiKey.isBlank() && !"simulated".equalsIgnoreCase(aiMode)) {
            List<ParsedExpenseDto> aiResults = parseExpensesWithGeminiPipeline(text.trim());
            if (aiResults != null && !aiResults.isEmpty()) {
                log.info("[ExpenseParserService] Gemini AI successfully parsed {} expense(s) from input: '{}'", aiResults.size(), text);
                return aiResults;
            }
            log.warn("[ExpenseParserService] Gemini AI returned empty results or failed. Falling back to Rule-based Regex parser.");
        }

        // 2. Fallback to Rule-based Regex Parser
        return parseExpensesWithRules(text);
    }

    public List<ParsedExpenseDto> parseExpenseImage(String imageBase64, String imageMimeType, String hint) {
        if (imageBase64 == null || imageBase64.trim().isEmpty()) {
            return Collections.emptyList();
        }

        // 1. Try Gemini Multimodal AI Pipeline if configured and not simulated
        if (geminiApiKey != null && !geminiApiKey.isBlank() && !"simulated".equalsIgnoreCase(aiMode)) {
            List<ParsedExpenseDto> aiResults = parseExpenseImageWithGeminiPipeline(imageBase64.trim(), imageMimeType, hint);
            if (aiResults != null && !aiResults.isEmpty()) {
                log.info("[ExpenseParserService] Gemini Multimodal AI successfully parsed {} expense(s) from image", aiResults.size());
                return aiResults;
            }
            log.warn("[ExpenseParserService] Gemini Multimodal AI failed or returned empty results. Falling back to simulated receipt parser.");
        }

        // 2. Fallback to simulated receipt parsing (offline / test / demo mode)
        log.info("[ExpenseParserService] Simulated receipt parsing fallback activated.");
        List<ParsedExpenseDto> simulated = new ArrayList<>();
        String title = (hint != null && !hint.isBlank()) ? hint.trim() : "Hóa đơn thanh toán";
        Integer categoryId = resolveCategoryIdFuzzy("Ăn uống");
        if (categoryId == null) {
            categoryId = resolveCategoryIdFuzzy("Mua sắm");
        }
        simulated.add(new ParsedExpenseDto(title, 150000L, categoryId, LocalDateTime.now(), "Trích xuất từ ảnh hóa đơn (Chế độ mô phỏng)"));
        return simulated;
    }

    // ── Gemini AI Dual-Model Pipeline (3.6 Flash -> 3.5 Flash) ────────────────

    private List<ParsedExpenseDto> parseExpensesWithGeminiPipeline(String text) {
        List<String> modelsToTry = new ArrayList<>();
        String primary = (primaryModel != null && !primaryModel.isBlank()) ? primaryModel.trim() : "gemini-3.6-flash";
        modelsToTry.add(primary);
        if (!primary.equals("gemini-3.5-flash")) {
            modelsToTry.add("gemini-3.5-flash");
        }

        String systemInstruction = "Bạn là trợ lý trích xuất chi tiêu tài chính cho ứng dụng Budget&Buddy.\n"
                + "Nhiệm vụ: Phân tích đoạn mô tả chi tiêu bằng tiếng Việt của người dùng và trích xuất danh sách các khoản chi tiêu.\n"
                + "Danh sách các danh mục hệ thống có sẵn:\n"
                + "- Ăn uống (Food & Beverage)\n"
                + "- Di chuyển (Transportation, xăng xe, grab, taxi)\n"
                + "- Mua sắm (Shopping, siêu thị, quần áo, quà tặng)\n"
                + "- Tiện ích (Bills, điện nước, internet, điện thoại)\n"
                + "- Giải trí (Entertainment, xem phim, du lịch)\n"
                + "- Nhà cửa (Housing)\n"
                + "- Sức khỏe (Healthcare)\n"
                + "- Khác (Other)\n\n"
                + "Quy tắc:\n"
                + "1. Trả về DUY NHẤT một mảng JSON thuần túy (không markdown, không ```json, không giải thích).\n"
                + "2. Định dạng mỗi phần tử:\n"
                + "{\n"
                + "  \"title\": \"Tên khoản chi (viết hoa chữ đầu)\",\n"
                + "  \"amount\": 50000,\n"
                + "  \"categoryName\": \"Tên danh mục phù hợp nhất trong danh sách trên\",\n"
                + "  \"note\": \"Trích đoạn mô tả gốc\"\n"
                + "}\n"
                + "Nếu không có khoản chi nào, trả về [].";

        List<Map<String, Object>> userParts = List.of(Map.of("text", text));

        for (String model : modelsToTry) {
            try {
                log.info("[ExpenseParserService] Attempting expense parsing with model: {}", model);
                String rawJson = callGeminiGenerateContent(model, systemInstruction, userParts);
                if (rawJson != null && !rawJson.isBlank()) {
                    List<ParsedExpenseDto> parsed = extractExpensesFromJson(rawJson);
                    if (parsed != null && !parsed.isEmpty()) {
                        return parsed;
                    }
                }
            } catch (Exception e) {
                log.warn("[ExpenseParserService] Model {} failed for input '{}': {}", model, text, e.getMessage());
            }
        }
        return Collections.emptyList();
    }

    private List<ParsedExpenseDto> parseExpenseImageWithGeminiPipeline(String imageBase64, String imageMimeType, String hint) {
        List<String> modelsToTry = new ArrayList<>();
        String primary = (primaryModel != null && !primaryModel.isBlank()) ? primaryModel.trim() : "gemini-3.6-flash";
        modelsToTry.add(primary);
        if (!primary.equals("gemini-3.5-flash")) {
            modelsToTry.add("gemini-3.5-flash");
        }

        String systemInstruction = "Bạn là chuyên gia OCR và trích xuất hóa đơn, biên lai tài chính cho ứng dụng Budget&Buddy.\n"
                + "Nhiệm vụ: Đọc và phân tích hình ảnh hóa đơn mua hàng, phiếu tính tiền nhà hàng/cà phê, biên lai siêu thị, hoặc ảnh chụp màn hình giao dịch chuyển khoản ngân hàng (Vietcombank, MB, Techcombank, MoMo, ZaloPay...).\n"
                + "Trích xuất danh sách các khoản chi tiêu.\n"
                + "Danh sách các danh mục hệ thống có sẵn:\n"
                + "- Ăn uống (Food & Beverage)\n"
                + "- Di chuyển (Transportation, xăng xe, grab, taxi)\n"
                + "- Mua sắm (Shopping, siêu thị, quần áo, quà tặng)\n"
                + "- Tiện ích (Bills, điện nước, internet, điện thoại)\n"
                + "- Giải trí (Entertainment, xem phim, du lịch)\n"
                + "- Nhà cửa (Housing)\n"
                + "- Sức khỏe (Healthcare)\n"
                + "- Khác (Other)\n\n"
                + "Quy tắc:\n"
                + "1. Nếu hóa đơn có nhiều mặt hàng rõ ràng: trích xuất chi tiết từng mặt hàng kèm số tiền và danh mục tương ứng.\n"
                + "2. Nếu hóa đơn chỉ ghi tổng tiền, hoặc các mặt hàng quá chi tiết khó tách rời: trích xuất 1 khoản chi duy nhất đại diện cho tổng hóa đơn với tên cửa hàng/dịch vụ (Ví dụ: 'Hóa đơn Co.opmart', 'Thanh toán Highlands Coffee').\n"
                + "3. Nếu là ảnh giao dịch chuyển khoản ngân hàng: trích xuất số tiền chuyển, tên người nhận/mục đích làm tên khoản chi.\n"
                + "4. Trả về DUY NHẤT một mảng JSON thuần túy (không markdown, không ```json, không giải thích).\n"
                + "5. Định dạng mỗi phần tử:\n"
                + "{\n"
                + "  \"title\": \"Tên khoản chi hoặc tên mặt hàng\",\n"
                + "  \"amount\": 120000,\n"
                + "  \"categoryName\": \"Tên danh mục phù hợp nhất trong danh sách trên\",\n"
                + "  \"note\": \"Chi tiết từ hóa đơn / ngày giờ nếu có\"\n"
                + "}\n"
                + "Nếu hình ảnh không chứa hóa đơn hoặc không đọc được số tiền, trả về [].";

        String mime = (imageMimeType != null && !imageMimeType.isBlank()) ? imageMimeType.trim() : "image/jpeg";
        String promptText = "Hãy đọc và phân tích hình ảnh này để trích xuất các khoản chi tiêu.";
        if (hint != null && !hint.isBlank()) {
            promptText += " Gợi ý thêm từ người dùng: " + hint.trim();
        }

        List<Map<String, Object>> userParts = List.of(
                Map.of("text", promptText),
                Map.of("inlineData", Map.of("mimeType", mime, "data", imageBase64))
        );

        for (String model : modelsToTry) {
            try {
                log.info("[ExpenseParserService] Attempting multimodal image parsing with model: {}", model);
                String rawJson = callGeminiGenerateContent(model, systemInstruction, userParts);
                if (rawJson != null && !rawJson.isBlank()) {
                    List<ParsedExpenseDto> parsed = extractExpensesFromJson(rawJson);
                    if (parsed != null && !parsed.isEmpty()) {
                        return parsed;
                    }
                }
            } catch (Exception e) {
                log.warn("[ExpenseParserService] Model {} failed for image input: {}", model, e.getMessage());
            }
        }
        return Collections.emptyList();
    }

    private String callGeminiGenerateContent(String model, String systemInstruction, List<Map<String, Object>> userParts) throws Exception {
        String endpoint = "https://generativelanguage.googleapis.com/v1beta/models/" + model + ":generateContent?key=" + geminiApiKey;

        Map<String, Object> requestBody = Map.of(
                "systemInstruction", Map.of(
                        "parts", List.of(Map.of("text", systemInstruction))
                ),
                "contents", List.of(
                        Map.of(
                                "role", "user",
                                "parts", userParts
                        )
                ),
                "generationConfig", Map.of(
                        "temperature", 0.1,
                        "responseMimeType", "application/json"
                )
        );

        String jsonPayload = objectMapper.writeValueAsString(requestBody);

        HttpRequest request = HttpRequest.newBuilder()
                .uri(URI.create(endpoint))
                .header("Content-Type", "application/json")
                .timeout(Duration.ofSeconds(20))
                .POST(HttpRequest.BodyPublishers.ofString(jsonPayload))
                .build();

        HttpResponse<String> response = httpClient.send(request, HttpResponse.BodyHandlers.ofString());
        if (response.statusCode() != 200) {
            throw new IllegalStateException("Gemini API HTTP " + response.statusCode() + ": " + response.body());
        }

        JsonNode root = objectMapper.readTree(response.body());
        JsonNode candidates = root.path("candidates");
        if (candidates.isArray() && !candidates.isEmpty()) {
            JsonNode parts = candidates.get(0).path("content").path("parts");
            if (parts.isArray() && !parts.isEmpty()) {
                return parts.get(0).path("text").asText("");
            }
        }
        return null;
    }

    private List<ParsedExpenseDto> extractExpensesFromJson(String rawJson) {
        List<ParsedExpenseDto> list = new ArrayList<>();
        try {
            String cleaned = rawJson.trim();
            if (cleaned.startsWith("```json")) {
                cleaned = cleaned.substring(7);
            }
            if (cleaned.startsWith("```")) {
                cleaned = cleaned.substring(3);
            }
            if (cleaned.endsWith("```")) {
                cleaned = cleaned.substring(0, cleaned.length() - 3);
            }
            cleaned = cleaned.trim();

            JsonNode arrayNode = objectMapper.readTree(cleaned);
            if (!arrayNode.isArray()) {
                return list;
            }

            LocalDateTime now = LocalDateTime.now();
            for (JsonNode item : arrayNode) {
                String title = item.path("title").asText("Chi tiêu");
                long amount = item.path("amount").asLong(0L);
                String catName = item.path("categoryName").asText("Khác");
                String note = item.path("note").asText("");

                if (amount > 0) {
                    Integer categoryId = resolveCategoryIdFuzzy(catName);
                    list.add(new ParsedExpenseDto(title, amount, categoryId, now, note.isBlank() ? title : note));
                }
            }
        } catch (Exception e) {
            log.error("[ExpenseParserService] Failed to parse JSON from Gemini response: {}", e.getMessage());
        }
        return list;
    }

    // ── Category Resolution & Normalization ───────────────────────────────────

    public Integer resolveCategoryIdFuzzy(String rawCategoryName) {
        if (categoryRepository == null || rawCategoryName == null || rawCategoryName.isBlank()) {
            return null;
        }

        String inputNorm = stripDiacritics(rawCategoryName.trim().toLowerCase());

        // 1. Exact DB match
        Optional<CategoryEntity> exact = categoryRepository.findByUserIdIsNullAndName(rawCategoryName.trim());
        if (exact.isPresent()) {
            return exact.get().getId();
        }

        // 2. Normalize and check standard system categories
        Map<String, String> normalizedToStandard = Map.of(
                "an uong", "Ăn uống",
                "di chuyen", "Di chuyển",
                "mua sam", "Mua sắm",
                "tien ich", "Tiện ích",
                "giai tri", "Giải trí",
                "nha cua", "Nhà cửa",
                "suc khoe", "Sức khỏe",
                "khac", "Khác"
        );

        for (Map.Entry<String, String> entry : normalizedToStandard.entrySet()) {
            if (inputNorm.contains(entry.getKey()) || entry.getKey().contains(inputNorm)) {
                return resolveSystemCategoryId(entry.getValue());
            }
        }

        // 3. Fallback scan of all DB categories
        try {
            List<CategoryEntity> allCats = categoryRepository.findAll();
            for (CategoryEntity c : allCats) {
                if (c.getName() != null) {
                    String cNorm = stripDiacritics(c.getName().toLowerCase());
                    if (cNorm.equals(inputNorm) || inputNorm.contains(cNorm)) {
                        return c.getId();
                    }
                }
            }
        } catch (Exception ignored) {
        }

        return resolveSystemCategoryId("Khác");
    }

    private String stripDiacritics(String str) {
        if (str == null) return "";
        String normalized = Normalizer.normalize(str, Normalizer.Form.NFD);
        return normalized.replaceAll("\\p{M}", "")
                .replace("đ", "d")
                .replace("Đ", "D");
    }

    // ── Offline Rule-based Regex Parser (Fallback) ────────────────────────────

    public List<ParsedExpenseDto> parseExpensesWithRules(String text) {
        List<ParsedExpenseDto> results = new ArrayList<>();
        if (text == null || text.trim().isEmpty()) {
            return results;
        }

        String normalized = text.toLowerCase();
        LocalDateTime now = LocalDateTime.now();

        // 1. Grab / taxi / transport -> Look up "Di chuyển" from DB
        Pattern grabPattern = Pattern.compile("grab[^0-9]*([0-9][0-9.,]*)");
        Matcher grabMatcher = grabPattern.matcher(normalized);
        if (grabMatcher.find()) {
            long amount = parseAmount(grabMatcher.group(1));
            if (amount > 0) {
                Integer catId = resolveSystemCategoryId("Di chuyển");
                results.add(new ParsedExpenseDto("Grab", amount, catId, now, grabMatcher.group(0)));
            }
        }

        // 2. Food / meals -> Look up "Ăn uống" from DB
        String[] mealKeywords = {"ăn trưa", "ăn sáng", "ăn tối", "ăn uống", "cơm", "phở", "bún"};
        for (String kw : mealKeywords) {
            Pattern p = Pattern.compile(Pattern.quote(kw) + "[^0-9]*([0-9][0-9.,]*)");
            Matcher m = p.matcher(normalized);
            if (m.find()) {
                long amount = parseAmount(m.group(1));
                if (amount > 0) {
                    String title = Character.toUpperCase(kw.charAt(0)) + kw.substring(1);
                    Integer catId = resolveSystemCategoryId("Ăn uống");
                    results.add(new ParsedExpenseDto(title, amount, catId, now, m.group(0)));
                }
            }
        }

        // 3. Cafe / Coffee -> Look up "Ăn uống" from DB
        Pattern coffeePattern = Pattern.compile("(?:cà phê|cafe|coffee)[^0-9]*([0-9][0-9.,]*)");
        Matcher coffeeMatcher = coffeePattern.matcher(normalized);
        if (coffeeMatcher.find()) {
            long amount = parseAmount(coffeeMatcher.group(1));
            if (amount > 0) {
                Integer catId = resolveSystemCategoryId("Ăn uống");
                results.add(new ParsedExpenseDto("Cà phê", amount, catId, now, coffeeMatcher.group(0)));
            }
        }

        // 4. Shopping -> Look up "Mua sắm" from DB
        Pattern shopPattern = Pattern.compile("(?:siêu thị|mua sắm|shopping)[^0-9]*([0-9][0-9.,]*)");
        Matcher shopMatcher = shopPattern.matcher(normalized);
        if (shopMatcher.find()) {
            long amount = parseAmount(shopMatcher.group(1));
            if (amount > 0) {
                Integer catId = resolveSystemCategoryId("Mua sắm");
                results.add(new ParsedExpenseDto("Mua sắm", amount, catId, now, shopMatcher.group(0)));
            }
        }

        // 5. Utilities -> Look up "Tiện ích" from DB
        Pattern utilPattern = Pattern.compile("(?:tiền điện|tiền nước|internet|điện thoại)[^0-9]*([0-9][0-9.,]*)");
        Matcher utilMatcher = utilPattern.matcher(normalized);
        if (utilMatcher.find()) {
            long amount = parseAmount(utilMatcher.group(1));
            if (amount > 0) {
                Integer catId = resolveSystemCategoryId("Tiện ích");
                results.add(new ParsedExpenseDto("Tiện ích", amount, catId, now, utilMatcher.group(0)));
            }
        }

        // Fallback if none matched but there's an amount -> categoryId is null (draft requiring user selection)
        if (results.isEmpty()) {
            Pattern fallbackPattern = Pattern.compile("([0-9][0-9.,]*)\\s*(?:đồng|đ|vnd|nghìn|k|triệu)?");
            Matcher fm = fallbackPattern.matcher(normalized);
            if (fm.find()) {
                long amount = parseAmount(fm.group(1));
                if (amount > 0) {
                    results.add(new ParsedExpenseDto("Chi tiêu khác", amount, null, now, fm.group(0)));
                }
            }
        }

        return results;
    }

    private Integer resolveSystemCategoryId(String name) {
        if (categoryRepository == null) {
            return null;
        }
        return categoryRepository.findByUserIdIsNullAndName(name)
                .map(CategoryEntity::getId)
                .orElse(null);
    }

    private long parseAmount(String raw) {
        if (raw == null) return 0;
        String cleaned = raw.replace(".", "").replace(",", "").trim();
        try {
            long val = Long.parseLong(cleaned);
            if (val > 0 && val < 1000) {
                return val * 1000;
            }
            return val;
        } catch (NumberFormatException e) {
            return 0;
        }
    }
}

