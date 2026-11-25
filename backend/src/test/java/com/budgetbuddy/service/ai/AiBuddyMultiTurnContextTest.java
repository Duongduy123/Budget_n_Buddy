package com.budgetbuddy.service.ai;

import com.budgetbuddy.dto.ai.AiChatMessageDto;
import com.budgetbuddy.repository.CategoryRepository;
import com.budgetbuddy.service.BudgetService;
import com.budgetbuddy.service.TransactionService;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.mockito.Mockito;

import java.util.ArrayList;
import java.util.List;

import static org.junit.jupiter.api.Assertions.*;

class AiBuddyMultiTurnContextTest {

    private AiBuddyService aiBuddyService;
    private final ObjectMapper objectMapper = new ObjectMapper();

    @BeforeEach
    void setUp() {
        PlaceSearchService placeSearchService = Mockito.mock(PlaceSearchService.class);
        DailyPlanService dailyPlanService = Mockito.mock(DailyPlanService.class);
        TransactionService transactionService = Mockito.mock(TransactionService.class);
        BudgetService budgetService = Mockito.mock(BudgetService.class);
        CategoryRepository categoryRepository = Mockito.mock(CategoryRepository.class);

        aiBuddyService = new AiBuddyService(
                placeSearchService,
                dailyPlanService,
                transactionService,
                budgetService,
                categoryRepository
        );
    }

    @Test
    @DisplayName("Empty or null history generates a single turn with role 'user'")
    void testEmptyHistory() throws Exception {
        String json = aiBuddyService.buildMultiTurnContentsJson(null, "Hôm nay tôi nên ăn gì?", null, null, null);
        assertNotNull(json);

        JsonNode root = objectMapper.readTree(json);
        assertTrue(root.isArray());
        assertEquals(1, root.size());
        assertEquals("user", root.get(0).path("role").asText());
        assertEquals("Hôm nay tôi nên ăn gì?", root.get(0).path("parts").get(0).path("text").asText());
    }

    @Test
    @DisplayName("Leading model greeting is skipped so first turn in contents is always 'user'")
    void testLeadingModelGreetingSkipped() throws Exception {
        List<AiChatMessageDto> history = new ArrayList<>();
        history.add(new AiChatMessageDto("buddy", "Chào bạn! Tôi là Mascot Buddy.", "2026-11-23T19:00:00"));
        history.add(new AiChatMessageDto("user", "Tháng này tôi tiêu gì?", "2026-11-23T19:00:05"));
        history.add(new AiChatMessageDto("buddy", "Bạn có 3 khoản chưa lưu: Escape Room (300k), Ăn uống (150k), Xăng (50k). Có muốn lưu không?", "2026-11-23T19:00:10"));

        String json = aiBuddyService.buildMultiTurnContentsJson(history, "Ghi chép chi tiêu", null, null, null);
        assertNotNull(json);

        JsonNode root = objectMapper.readTree(json);
        assertTrue(root.isArray());
        // Leading greeting from Buddy must be skipped -> Remaining turns:
        // 1. user: "Tháng này tôi tiêu gì?"
        // 2. model: "Bạn có 3 khoản..."
        // 3. user: "Ghi chép chi tiêu"
        assertEquals(3, root.size());

        // First turn must be user
        assertEquals("user", root.get(0).path("role").asText());
        assertEquals("Tháng này tôi tiêu gì?", root.get(0).path("parts").get(0).path("text").asText());

        // Second turn must be model
        assertEquals("model", root.get(1).path("role").asText());
        assertTrue(root.get(1).path("parts").get(0).path("text").asText().contains("Escape Room"));

        // Third turn is the latest user prompt
        assertEquals("user", root.get(2).path("role").asText());
        assertEquals("Ghi chép chi tiêu", root.get(2).path("parts").get(0).path("text").asText());
    }

    @Test
    @DisplayName("Deduplicates current user prompt if already appended at end of history by client")
    void testDeduplicateLastUserMessage() throws Exception {
        List<AiChatMessageDto> history = new ArrayList<>();
        history.add(new AiChatMessageDto("user", "Câu hỏi trước", "2026-11-23T19:00:00"));
        history.add(new AiChatMessageDto("buddy", "Trả lời trước", "2026-11-23T19:00:05"));
        // Frontend added current user prompt to history before dispatching request:
        history.add(new AiChatMessageDto("user", "Lưu chi tiêu nhé", "2026-11-23T19:00:10"));

        String json = aiBuddyService.buildMultiTurnContentsJson(history, "Lưu chi tiêu nhé", null, null, null);
        JsonNode root = objectMapper.readTree(json);

        assertEquals(3, root.size());
        assertEquals("user", root.get(0).path("role").asText());
        assertEquals("model", root.get(1).path("role").asText());
        assertEquals("user", root.get(2).path("role").asText());
        assertEquals("Lưu chi tiêu nhé", root.get(2).path("parts").get(0).path("text").asText());
    }

    @Test
    @DisplayName("Transient loading messages are filtered out")
    void testTransientMessagesFiltered() throws Exception {
        List<AiChatMessageDto> history = new ArrayList<>();
        history.add(new AiChatMessageDto("user", "Chào Buddy", "2026-11-23T19:00:00"));
        history.add(new AiChatMessageDto("buddy", "⏳ Buddy vẫn đang xử lý tin nhắn...", "2026-11-23T19:00:05"));

        String json = aiBuddyService.buildMultiTurnContentsJson(history, "Hôm nay thời tiết đẹp quá", null, null, null);
        JsonNode root = objectMapper.readTree(json);

        // Since the transient message was filtered, turns: "Chào Buddy" + "Hôm nay thời tiết đẹp quá" merged into 1 user turn
        assertEquals(1, root.size());
        assertEquals("user", root.get(0).path("role").asText());
        assertTrue(root.get(0).path("parts").get(0).path("text").asText().contains("Chào Buddy"));
        assertTrue(root.get(0).path("parts").get(0).path("text").asText().contains("Hôm nay thời tiết đẹp quá"));
    }

    @Test
    @DisplayName("Attaches image inline_data to final user turn when imageBase64 is present")
    void testImageAttachedToFinalTurn() throws Exception {
        String json = aiBuddyService.buildMultiTurnContentsJson(null, "Đọc hóa đơn này giúp tôi", "base64ImgBytes==", "image/png", null);
        JsonNode root = objectMapper.readTree(json);

        assertEquals(1, root.size());
        JsonNode parts = root.get(0).path("parts");
        assertEquals(2, parts.size());
        assertEquals("Đọc hóa đơn này giúp tôi", parts.get(0).path("text").asText());
        assertEquals("image/png", parts.get(1).path("inline_data").path("mime_type").asText());
        assertEquals("base64ImgBytes==", parts.get(1).path("inline_data").path("data").asText());
    }
}
