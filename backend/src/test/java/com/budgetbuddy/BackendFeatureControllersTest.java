package com.budgetbuddy;

import com.budgetbuddy.ai.AiBuddyController;
import com.budgetbuddy.ai.AiBuddyService;
import com.budgetbuddy.ai.DailyPlanService;
import com.budgetbuddy.ai.dto.ActivityRecommendationRequest;
import com.budgetbuddy.ai.dto.AiBuddyChatResponse;
import com.budgetbuddy.ai.dto.DailyItineraryDto;
import com.budgetbuddy.ai.dto.ProposedActionDto;
import com.budgetbuddy.common.exception.GlobalExceptionHandler;
import com.budgetbuddy.common.security.AuthenticatedUserResolver;
import com.budgetbuddy.wallet.WalletController;
import com.budgetbuddy.wallet.WalletService;
import com.budgetbuddy.wallet.dto.CreateWalletRequest;
import com.budgetbuddy.wallet.dto.WalletDto;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.mockito.Mockito;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;

import java.time.LocalDateTime;
import java.util.List;
import java.util.Map;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

class BackendFeatureControllersTest {

    private WalletService walletService;
    private AiBuddyService aiBuddyService;
    private AuthenticatedUserResolver userResolver;
    private MockMvc mockMvc;
    private final ObjectMapper objectMapper = new ObjectMapper();

    @BeforeEach
    void setUp() {
        walletService = Mockito.mock(WalletService.class);
        aiBuddyService = Mockito.mock(AiBuddyService.class);
        userResolver = Mockito.mock(AuthenticatedUserResolver.class);

        WalletController walletController = new WalletController(walletService, userResolver);
        AiBuddyController aiBuddyController = new AiBuddyController(aiBuddyService, Mockito.mock(DailyPlanService.class));

        mockMvc = MockMvcBuilders.standaloneSetup(walletController, aiBuddyController)
                .setControllerAdvice(new GlobalExceptionHandler())
                .build();
    }

    @Test
    @DisplayName("WalletController CRUD endpoints return expected JSON and HTTP status codes")
    void testWalletControllerEndpoints() throws Exception {
        when(userResolver.resolveUserIdOrFallback(any(), any())).thenReturn(1);
        WalletDto dto = new WalletDto(1, 1, "Ví MoMo", "E_WALLET", "MOMO", 500000L, "VND", true, "**** 8842", true, LocalDateTime.now());
        when(walletService.createWallet(eq(1), any(CreateWalletRequest.class))).thenReturn(dto);
        when(walletService.listWallets(1)).thenReturn(List.of(dto));
        when(walletService.getTotalBalance(1)).thenReturn(500000L);

        CreateWalletRequest req = new CreateWalletRequest();
        req.setName("Ví MoMo");
        req.setWalletType("E_WALLET");
        req.setProvider("MOMO");
        req.setBalance(500000L);

        mockMvc.perform(post("/api/wallets")
                        .param("userId", "1")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(req)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.name").value("Ví MoMo"))
                .andExpect(jsonPath("$.maskedAccount").value("**** 8842"));

        mockMvc.perform(get("/api/wallets/summary").param("userId", "1"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.totalBalance").value(500000))
                .andExpect(jsonPath("$.walletCount").value(1));
    }

    @Test
    @DisplayName("AiBuddyController /recommend-activities returns itinerary and CREATE_EVENT_BUDGET action")
    void testRecommendActivitiesEndpoint() throws Exception {
        AiBuddyChatResponse resp = new AiBuddyChatResponse();
        resp.setReplyText("Gợi ý nhóm 4 người");
        resp.setItinerary(new DailyItineraryDto("Chuỗi hoạt động nhóm 4 người", 800000L, 650000L, List.of()));
        resp.setProposedAction(new ProposedActionDto("CREATE_EVENT_BUDGET", "Tạo Event Budget", Map.of("totalLimit", 800000L)));

        when(aiBuddyService.recommendGroupActivities(any(ActivityRecommendationRequest.class))).thenReturn(resp);

        ActivityRecommendationRequest req = new ActivityRecommendationRequest();
        req.setUserId(9999);
        req.setBudget(800000L);
        req.setGroupSize(4);
        req.setSetting("INDOOR");

        mockMvc.perform(post("/api/ai/buddy/recommend-activities")
                        .requestAttr(AuthenticatedUserResolver.AUTHENTICATED_USER_ID, 1)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(req)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.itinerary.totalBudget").value(800000))
                .andExpect(jsonPath("$.proposedAction.actionType").value("CREATE_EVENT_BUDGET"));
        org.mockito.ArgumentCaptor<ActivityRecommendationRequest> received =
                org.mockito.ArgumentCaptor.forClass(ActivityRecommendationRequest.class);
        Mockito.verify(aiBuddyService).recommendGroupActivities(received.capture());
        org.junit.jupiter.api.Assertions.assertEquals(1, received.getValue().getUserId());
    }
}

