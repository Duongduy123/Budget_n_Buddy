package com.budgetbuddy.ai;

import com.budgetbuddy.ai.dto.ActivityRecommendationRequest;
import com.budgetbuddy.ai.dto.AiBuddyChatResponse;
import com.budgetbuddy.ai.dto.DailyItineraryItemDto;
import com.budgetbuddy.budget.BudgetService;
import com.budgetbuddy.category.CategoryEntity;
import com.budgetbuddy.category.CategoryRepository;
import com.budgetbuddy.transaction.TransactionService;
import com.budgetbuddy.transaction.dto.SpendingSummaryDto;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.mockito.Mockito;

import java.util.List;
import java.util.Map;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.anyInt;
import static org.mockito.Mockito.when;

class FinancialRagServiceTest {

    private TransactionService transactionService;
    private BudgetService budgetService;
    private CategoryRepository categoryRepository;
    private ActivityCatalogRepository activityCatalogRepository;
    private FinancialRagService financialRagService;
    private AiBuddyService aiBuddyService;

    @BeforeEach
    void setUp() {
        transactionService = Mockito.mock(TransactionService.class);
        budgetService = Mockito.mock(BudgetService.class);
        categoryRepository = Mockito.mock(CategoryRepository.class);
        activityCatalogRepository = Mockito.mock(ActivityCatalogRepository.class);

        when(transactionService.getSpendingSummary(anyInt(), anyInt(), anyInt()))
                .thenReturn(new SpendingSummaryDto(450000L, 3, Map.of(1, 450000L)));
        when(budgetService.getBudgetForMonth(anyInt(), anyInt(), anyInt())).thenReturn(Optional.empty());
        when(categoryRepository.findByUserIdIsNullAndName("Giải trí")).thenReturn(Optional.of(new CategoryEntity(5, null, "Giải trí", null, null, true)));
        when(categoryRepository.findByUserIdIsNullAndName("Ăn uống")).thenReturn(Optional.of(new CategoryEntity(1, null, "Ăn uống", null, null, true)));

        financialRagService = new FinancialRagService(
                transactionService, budgetService, categoryRepository, null, null, activityCatalogRepository
        );
        aiBuddyService = new AiBuddyService(
                Mockito.mock(PlaceSearchService.class),
                Mockito.mock(DailyPlanService.class),
                transactionService,
                budgetService,
                categoryRepository,
                financialRagService,
                null
        );
    }

    @Test
    @DisplayName("Activity series for group of 4 indoor fits strictly within total budget")
    void testIndoorActivitySeriesFitsBudget() {
        ActivityRecommendationRequest req = new ActivityRecommendationRequest();
        req.setUserId(1);
        req.setBudget(800000L);
        req.setGroupSize(4);
        req.setSetting("INDOOR");
        req.setPreferences("board game ăn uống");

        AiBuddyChatResponse resp = aiBuddyService.recommendGroupActivities(req);

        assertNotNull(resp.getItinerary());
        assertFalse(resp.getItinerary().getItems().isEmpty());
        assertTrue(resp.getItinerary().getTotalAllocated() <= 800000L,
                "Allocated amount must fit within 800,000 VND budget");
        assertNotNull(resp.getProposedAction());
        assertEquals("CREATE_EVENT_BUDGET", resp.getProposedAction().getActionType());
        for (DailyItineraryItemDto item : resp.getItinerary().getItems()) {
            assertFalse(item.getActivityTitle().contains("OUTDOOR"),
                    "Indoor preference should not include outdoor-only activities");
        }
    }
}
