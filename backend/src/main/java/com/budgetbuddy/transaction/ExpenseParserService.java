package com.budgetbuddy.transaction;

import com.budgetbuddy.transaction.dto.ParsedExpenseDto;
import com.budgetbuddy.category.CategoryEntity;
import com.budgetbuddy.category.CategoryRepository;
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

    @Value("${budgetbuddy.ai.provider-base-url:https://generativelanguage.googleapis.com}")
    private String providerBaseUrl = "https://generativelanguage.googleapis.com";
    @Value("${budgetbuddy.ai.provider-timeout-ms:45000}")
    private long providerTimeoutMs = 45000;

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
            return parseExpensesWithGeminiPipeline(text.trim());
        }

        // 2. Fallback to Rule-based Regex Parser
        return parseExpensesWithRules(text);
    }

    @Value("${budgetbuddy.ai.image-max-bytes:4194304}")
    private long imageMaxBytes = 4194304;

    @Value("${budgetbuddy.ai.image-max-pixels:24000000}")
    private long imageMaxPixels = 24000000;

    private void validateImage(String encoded, String mime) {
        if (encoded == null || encoded.isBlank()) throw new ExpenseImageException(400, "INVALID_IMAGE", "Image data is required", false);
        if (encoded.length() > ((imageMaxBytes + 2) / 3) * 4)
            throw new ExpenseImageException(413, "IMAGE_TOO_LARGE", "Image exceeds the server size limit", false);
        try {
            byte[] bytes = Base64.getDecoder().decode(encoded);
            if (bytes.length > imageMaxBytes) throw new ExpenseImageException(413, "IMAGE_TOO_LARGE", "Image exceeds the server size limit", false);
            try (var input = javax.imageio.ImageIO.createImageInputStream(new java.io.ByteArrayInputStream(bytes))) {
                var readers = javax.imageio.ImageIO.getImageReaders(input);
                if (!readers.hasNext()) throw new IllegalArgumentException();
                var reader = readers.next();
                try {
                    reader.setInput(input);
                    String format = reader.getFormatName().toLowerCase(Locale.ROOT);
                    String actual = format.equals("jpeg") ? "image/jpeg" : format.equals("png") ? "image/png" : "";
                    if (actual.isEmpty() || !actual.equals(mime)) throw new IllegalArgumentException();
                    long width = reader.getWidth(0), height = reader.getHeight(0);
                    if (width <= 0 || height <= 0 || width * height > imageMaxPixels)
                        throw new ExpenseImageException(413, "IMAGE_TOO_LARGE", "Image dimensions exceed the server limit", false);
                    java.awt.image.BufferedImage decoded = reader.read(0);
                    if (decoded == null) throw new IllegalArgumentException();
                    decoded.flush();
                } finally { reader.dispose(); }
            }
        } catch (ExpenseImageException ex) { throw ex; }
        catch (Exception ex) { throw new ExpenseImageException(400, "INVALID_IMAGE", "Expected a valid JPEG or PNG image matching its MIME type", false); }
    }

    public List<ParsedExpenseDto> parseExpenseImage(String imageBase64, String imageMimeType, String hint) {
        String mime = imageMimeType == null || imageMimeType.isBlank() ? "image/jpeg" : imageMimeType.trim();
        validateImage(imageBase64, mime);
        if (!"simulated".equalsIgnoreCase(aiMode)) {
            if (geminiApiKey == null || geminiApiKey.isBlank())
                throw new ExpenseImageException(503, "AI_UNAVAILABLE", "Expense recognition is temporarily unavailable", true);
            return parseExpenseImageWithGeminiPipeline(imageBase64, mime, hint);
        }

        // Explicit simulation only.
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

        ExpenseImageException failure = null;
        for (String model : modelsToTry) {
            try {
                return extractImageExpenses(callGeminiGenerateContent(model, systemInstruction, userParts));
            } catch (ExpenseImageException ex) {
                if (!ex.retryable()) throw ex;
                failure = ex;
            } catch (java.net.http.HttpTimeoutException ex) {
                failure = new ExpenseImageException(504, "AI_TIMEOUT", "Expense recognition timed out", true);
            } catch (InterruptedException ex) {
                Thread.currentThread().interrupt();
                throw new ExpenseImageException(503, "AI_UNAVAILABLE", "Expense recognition was interrupted", true);
            } catch (Exception ex) {
                failure = new ExpenseImageException(503, "AI_UNAVAILABLE", "Expense recognition is unavailable", true);
            }
        }
        throw failure != null ? failure : new ExpenseImageException(503, "AI_UNAVAILABLE", "Expense recognition is unavailable", true);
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

        ExpenseImageException failure = null;
        for (String model : modelsToTry) {
            try {
                String rawJson = callGeminiGenerateContent(model, systemInstruction, userParts);
                return extractImageExpenses(rawJson);
            } catch (ExpenseImageException ex) {
                if (!ex.retryable()) throw ex;
                failure = ex;
            } catch (java.net.http.HttpTimeoutException ex) {
                failure = new ExpenseImageException(504, "AI_TIMEOUT", "Expense recognition timed out; please retry", true);
            } catch (InterruptedException ex) {
                Thread.currentThread().interrupt();
                throw new ExpenseImageException(503, "AI_UNAVAILABLE", "Expense recognition was interrupted", true);
            } catch (Exception ex) {
                failure = new ExpenseImageException(503, "AI_UNAVAILABLE", "Expense recognition is temporarily unavailable", true);
            }
        }
        throw failure != null ? failure : new ExpenseImageException(503, "AI_UNAVAILABLE", "Expense recognition is unavailable", true);
    }

    List<ParsedExpenseDto> extractImageExpenses(String raw) {
        try {
            if (raw == null) throw new IllegalArgumentException();
            String cleaned = raw.trim().replaceFirst("^```(?:json)?\\s*", "").replaceFirst("\\s*```$", "");
            JsonNode array = objectMapper.reader().with(com.fasterxml.jackson.databind.DeserializationFeature.FAIL_ON_TRAILING_TOKENS).readTree(cleaned);
            if (array == null || !array.isArray()) throw new IllegalArgumentException();
            if (array.isEmpty()) throw new ExpenseImageException(422, "NO_EXPENSE", "No readable expense was found; provide another input or enter it manually", false);
            List<ParsedExpenseDto> result = new ArrayList<>();
            for (JsonNode item : array) {
                JsonNode amount = item.path("amount"), title = item.path("title");
                if (!amount.isIntegralNumber() || !amount.canConvertToLong() || amount.longValue() <= 0
                        || !title.isTextual() || title.asText().isBlank()) throw new IllegalArgumentException();
                result.add(new ParsedExpenseDto(title.asText(), amount.longValue(),
                        resolveCategoryIdFuzzy(item.path("categoryName").asText("")), LocalDateTime.now(), item.path("note").asText("")));
            }
            return result;
        } catch (ExpenseImageException ex) { throw ex; }
        catch (Exception ex) { throw new ExpenseImageException(502, "INVALID_MODEL_OUTPUT", "AI returned an invalid expense result; please retry or enter it manually", true); }
    }

    protected String callGeminiGenerateContent(String model, String systemInstruction, List<Map<String, Object>> userParts) throws Exception {
        String endpoint = providerBaseUrl + "/v1beta/models/" + model + ":generateContent?key=" + geminiApiKey;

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
                .timeout(Duration.ofMillis(providerTimeoutMs))
                .POST(HttpRequest.BodyPublishers.ofString(jsonPayload))
                .build();

        HttpResponse<String> response = httpClient.send(request, HttpResponse.BodyHandlers.ofString());
        if (response.statusCode() != 200) {
            throw new java.io.IOException("AI provider request failed");
        }

        JsonNode root;
        try {
            root = objectMapper.reader().with(com.fasterxml.jackson.databind.DeserializationFeature.FAIL_ON_TRAILING_TOKENS).readTree(response.body());
            if (root == null) throw new IllegalArgumentException();
        } catch (Exception ex) {
            throw new ExpenseImageException(502, "INVALID_MODEL_OUTPUT", "AI returned an invalid response", true);
        }
        JsonNode candidates = root.path("candidates");
        String blocked = root.path("promptFeedback").path("blockReason").asText("");
        if (!blocked.isBlank()) throw new ExpenseImageException(422,"AI_BLOCKED","AI could not process this input; provide another input or enter manually",false);
        if (!candidates.isArray() || candidates.isEmpty())
            throw new ExpenseImageException(502,"INVALID_MODEL_OUTPUT","AI returned no result",true);
        JsonNode candidate = candidates.get(0);
        String finish = candidate.path("finishReason").asText("");
        if (Set.of("SAFETY","RECITATION","BLOCKLIST","PROHIBITED_CONTENT","SPII","IMAGE_SAFETY").contains(finish))
            throw new ExpenseImageException(422,"AI_BLOCKED","AI could not process this input; provide another input or enter manually",false);
        if (!finish.equals("STOP"))
            throw new ExpenseImageException(502,"INVALID_MODEL_OUTPUT","AI output did not complete normally",true);
        JsonNode parts = candidate.path("content").path("parts");
        StringBuilder text = new StringBuilder();
        if (parts.isArray()) for (JsonNode part:parts) {
            if (!part.path("thought").asBoolean(false) && part.path("text").isTextual()) text.append(part.path("text").asText());
        }
        if (text.isEmpty()) throw new ExpenseImageException(502,"INVALID_MODEL_OUTPUT","AI returned no text",true);
        return text.toString();
    }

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
            List<CategoryEntity> allCats = categoryRepository.findByUserIdIsNullAndIsActiveTrue();
            for (CategoryEntity c : allCats) {
                if (c.getUserId() == null && c.getName() != null) {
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
        String cleaned = raw.trim();
        if (cleaned.matches("[0-9]{1,3}([.,][0-9]{3})+")) cleaned = cleaned.replace(".", "").replace(",", "");
        else if (!cleaned.matches("[0-9]+")) return 0;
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

