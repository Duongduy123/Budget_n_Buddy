package com.budgetbuddy.ai;

import com.budgetbuddy.ai.dto.AiBuddyChatRequest;
import com.budgetbuddy.ai.dto.AiBuddyChatResponse;
import com.budgetbuddy.budget.BudgetService;
import com.budgetbuddy.category.CategoryEntity;
import com.budgetbuddy.category.CategoryRepository;
import com.budgetbuddy.event.TripService;
import com.budgetbuddy.transaction.TransactionEntity;
import com.budgetbuddy.transaction.TransactionService;
import com.budgetbuddy.transaction.dto.SpendingSummaryDto;
import com.budgetbuddy.wallet.WalletService;
import com.budgetbuddy.wallet.dto.WalletDto;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.test.util.ReflectionTestUtils;

import java.time.LocalDateTime;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.concurrent.atomic.AtomicInteger;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class AiAgentWorkflowTest {

    @Mock private PlaceSearchService placeSearchService;
    @Mock private DailyPlanService dailyPlanService;
    @Mock private TransactionService transactionService;
    @Mock private BudgetService budgetService;
    @Mock private CategoryRepository categoryRepository;
    @Mock private WalletService walletService;
    @Mock private TripService tripService;
    @Mock private ActivityCatalogRepository activityCatalogRepository;

    private FinancialRagService financialRagService;
    private AgentToolRegistry agentToolRegistry;
    private AgentToolExecutor agentToolExecutor;
    private ObjectMapper objectMapper;

    @BeforeEach
    void setUp() {
        objectMapper = new ObjectMapper();
        financialRagService = new FinancialRagService(
                transactionService, budgetService, categoryRepository,
                walletService, tripService, activityCatalogRepository);
        agentToolRegistry = new AgentToolRegistry();
        agentToolExecutor = new AgentToolExecutor(
                walletService, transactionService, budgetService,
                tripService, financialRagService, categoryRepository, true);

        lenient().when(transactionService.getSpendingSummary(anyInt(), anyInt(), anyInt()))
                .thenReturn(new SpendingSummaryDto(0L, 0, Map.of()));
        lenient().when(transactionService.getTransactions(anyInt(), anyInt(), anyInt()))
                .thenReturn(List.of());
        lenient().when(budgetService.getBudgetForMonth(anyInt(), anyInt(), anyInt()))
                .thenReturn(Optional.empty());
        lenient().when(tripService.listTripDtosForUser(anyInt()))
                .thenReturn(List.of());
    }

    private AiBuddyService createAgentServiceWithScriptedResponses(List<String> geminiResponses) {
        AtomicInteger callIndex = new AtomicInteger(0);
        AiBuddyService service = new AiBuddyService(
                placeSearchService, dailyPlanService, transactionService, budgetService,
                categoryRepository, financialRagService, tripService,
                agentToolRegistry, agentToolExecutor
        ) {
            @Override
            protected String sendGeminiRequest(String model, String requestBody) {
                int idx = callIndex.getAndIncrement();
                if (idx < geminiResponses.size()) {
                    return geminiResponses.get(idx);
                }
                return geminiResponses.get(geminiResponses.size() - 1);
            }
        };
        ReflectionTestUtils.setField(service, "geminiApiKey", "test-api-key");
        ReflectionTestUtils.setField(service, "aiMode", "real");
        ReflectionTestUtils.setField(service, "geminiModel", "gemini-3.5-flash");
        return service;
    }

    private String functionCallResponse(String name, Map<String, Object> args) throws Exception {
        Map<String, Object> payload = Map.of(
                "candidates", List.of(Map.of(
                        "content", Map.of(
                                "role", "model",
                                "parts", List.of(Map.of(
                                        "functionCall", Map.of("name", name, "args", args)
                                ))
                        )
                ))
        );
        return objectMapper.writeValueAsString(payload);
    }

    private String textResponse(String text) throws Exception {
        Map<String, Object> payload = Map.of(
                "candidates", List.of(Map.of(
                        "content", Map.of(
                                "role", "model",
                                "parts", List.of(Map.of("text", text))
                        )
                ))
        );
        return objectMapper.writeValueAsString(payload);
    }

    @Test
    void scenario1_multiStepReadAndPlan_callsGetWalletsThenSearchActivities() throws Exception {
        WalletDto momo = new WalletDto(2, 1, "Ví MoMo", "E_WALLET", "MOMO", 450_000L, "VND", true, "**** 1234", false, LocalDateTime.now());
        when(walletService.listWallets(1)).thenReturn(List.of(momo));

        AiBuddyService service = createAgentServiceWithScriptedResponses(List.of(
                functionCallResponse("get_wallets", Map.of()),
                functionCallResponse("search_activities", Map.of(
                        "total_budget", 600_000,
                        "group_size", 4,
                        "setting", "INDOOR",
                        "preferences", "board game"
                )),
                textResponse("Ví MoMo của bạn hiện còn 450.000đ. Buddy gợi ý nhóm 4 người chơi Board Game Cafe (260.000đ) và Cafe Acoustic (240.000đ)!")
        ));

        AiBuddyChatRequest req = new AiBuddyChatRequest();
        req.setUserId(1);
        req.setCurrentStep("FREE_CHAT");
        req.setMessage("Kiểm tra ví MoMo còn bao nhiêu, rồi tư vấn giúp mình");

        AiBuddyChatResponse resp = service.processChat(req);

        assertTrue(resp.isAgentMode());
        assertEquals(2, resp.getAgentStepsTrace().size());
        assertTrue(resp.getAgentStepsTrace().get(0).contains("get_wallets"));
        assertTrue(resp.getAgentStepsTrace().get(1).contains("search_activities"));
        assertTrue(resp.getReplyText().contains("450.000đ"));
    }

    @Test
    void scenario2_multiStepReadThenWrite_resolvesWalletAndCreatesTransactionWithAuthUserId() throws Exception {
        WalletDto cashWallet = new WalletDto(5, 1, "Ví tiền mặt", "CASH", "MANUAL", 500_000L, "VND", false, null, true, LocalDateTime.now());
        when(walletService.listWallets(1)).thenReturn(List.of(cashWallet));

        CategoryEntity foodCat = new CategoryEntity();
        foodCat.setId(3);
        foodCat.setName("Ăn uống");
        when(categoryRepository.findByUserIdIsNullAndName("Ăn uống")).thenReturn(Optional.of(foodCat));

        TransactionEntity savedTx = new TransactionEntity();
        savedTx.setId(99);
        savedTx.setUserId(1);
        savedTx.setAmount(45_000L);
        when(transactionService.createTransaction(any(TransactionEntity.class))).thenReturn(savedTx);

        AiBuddyService service = createAgentServiceWithScriptedResponses(List.of(
                functionCallResponse("get_wallets", Map.of()),
                functionCallResponse("create_transaction", Map.of(
                        "userId", 999, // Attempted prompt injection — must be ignored!
                        "title", "Ăn trưa",
                        "amount", 45_000,
                        "category_name", "Ăn uống",
                        "wallet_name", "Ví tiền mặt"
                )),
                textResponse("Đã ghi khoản chi 45.000đ cho 'Ăn trưa' vào Ví tiền mặt!")
        ));

        AiBuddyChatRequest req = new AiBuddyChatRequest();
        req.setUserId(1);
        req.setCurrentStep("FREE_CHAT");
        req.setMessage("Ghi chi tiêu ăn trưa 45k trừ vào ví tiền mặt");

        AiBuddyChatResponse resp = service.processChat(req);

        assertTrue(resp.isAgentMode());
        assertEquals(2, resp.getAgentStepsTrace().size());
        assertTrue(resp.getAgentStepsTrace().get(0).contains("get_wallets"));
        assertTrue(resp.getAgentStepsTrace().get(1).contains("create_transaction"));

        ArgumentCaptor<TransactionEntity> txCaptor = ArgumentCaptor.forClass(TransactionEntity.class);
        verify(transactionService, times(1)).createTransaction(txCaptor.capture());
        TransactionEntity captured = txCaptor.getValue();
        assertEquals(1, captured.getUserId());
        assertEquals(45_000L, captured.getAmount());
        assertEquals(5, captured.getWalletId());
        assertEquals(3, captured.getCategoryId());
        assertEquals("AI", captured.getInputSource());
    }

    @Test
    void scenario3_safeguards_rejectsNegativeAmountEnforcesUserIdAndBlocksUnknownTool() throws Exception {
        // A: Negative amount rejected
        JsonNode negArgs = objectMapper.readTree("{\"title\":\"Chuyển nhầm\",\"amount\":-500000,\"category_name\":\"Khác\"}");
        JsonNode negResult = agentToolExecutor.execute(1, "create_transaction", negArgs);
        assertTrue(negResult.has("error"));
        verify(transactionService, never()).createTransaction(any());

        // B: Prompt-injected userId=999 in args is ignored; authenticatedUserId=1 is enforced
        when(walletService.listWallets(1)).thenReturn(List.of());
        JsonNode spoofArgs = objectMapper.readTree("{\"userId\":999}");
        JsonNode walletResult = agentToolExecutor.execute(1, "get_wallets", spoofArgs);
        assertFalse(walletResult.has("error"));
        verify(walletService, times(1)).listWallets(1);
        verify(walletService, never()).listWallets(999);

        // C: Unknown tool rejected
        JsonNode unknownResult = agentToolExecutor.execute(1, "hack_the_system", objectMapper.createObjectNode());
        assertTrue(unknownResult.has("error"));
        assertTrue(unknownResult.get("error").asText().contains("Tool not allowed"));
    }

    @Test
    void scenario4_maxStepsAndFallbackGuard_stopsAtMaxStepsWithoutInfiniteLoop() throws Exception {
        when(walletService.listWallets(1)).thenReturn(List.of());

        String endlessFunctionCall = functionCallResponse("get_wallets", Map.of());
        AiBuddyService service = createAgentServiceWithScriptedResponses(List.of(endlessFunctionCall));

        AiBuddyChatRequest req = new AiBuddyChatRequest();
        req.setUserId(1);
        req.setCurrentStep("FREE_CHAT");
        req.setMessage("Kiểm tra ví giúp mình nhé");

        AiBuddyChatResponse resp = service.processChat(req);

        assertTrue(resp.isAgentMode());
        assertEquals(AiBuddyService.MAX_AGENT_STEPS, resp.getAgentStepsTrace().size());
        assertNotNull(resp.getReplyText());
        assertFalse(resp.getReplyText().isBlank());
    }
}
