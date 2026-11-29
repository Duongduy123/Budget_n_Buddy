package com.budgetbuddy.ai;

import com.budgetbuddy.ai.dto.*;
import com.budgetbuddy.category.CategoryRepository;
import com.budgetbuddy.transaction.TransactionService;
import com.budgetbuddy.budget.BudgetService;
import com.budgetbuddy.event.TripService;
import org.junit.jupiter.api.Test;
import java.util.*;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

class AiActionValidationTest {
    final DailyPlanService plans = mock(DailyPlanService.class);
    final TransactionService transactions = mock(TransactionService.class);
    final TripService events = mock(TripService.class);
    final AiBuddyService service = new AiBuddyService(mock(PlaceSearchService.class), plans,
            transactions, mock(BudgetService.class), mock(CategoryRepository.class), null, events);

    @Test void rejectsFractionalStringNullAndOverflowAmountsBeforeMutation() {
        for (String action : List.of("CREATE_TRANSACTION", "CREATE_EVENT_BUDGET")) {
            for (Object amount : Arrays.asList(40000.9, "40000", null, new java.math.BigInteger("9223372036854775808"), -1, 0)) {
                Map<String,Object> payload = new HashMap<>();
                payload.put(action.equals("CREATE_TRANSACTION") ? "amount" : "totalLimit", amount);
                assertThrows(IllegalArgumentException.class, () -> service.executeAction(new ExecuteActionRequest(1, action, payload)));
            }
        }
        verifyNoInteractions(transactions, events);
    }

    @Test void missingOrInvalidItemsCannotReplaceAPlan() {
        for (Object items : Arrays.asList(null, List.of(), List.of(Map.of("estimatedAmount", 100.5)))) {
            Map<String,Object> payload = new HashMap<>(Map.of("title", "Day", "totalBudget", 1000, "allocatedAmount", 100));
            payload.put("items", items);
            assertThrows(IllegalArgumentException.class, () -> service.executeAction(new ExecuteActionRequest(1, "SAVE_PLAN", payload)));
        }
        verifyNoInteractions(plans);
    }

    @Test void rejectsNonTextPlanTitlesBeforeMutation() {
        for (Object title : Arrays.asList(null, 123, Map.of("a",1), " ", "x".repeat(256))) {
            var payload = new HashMap<String,Object>(); payload.put("title",title);
            assertThrows(IllegalArgumentException.class, () -> service.executeAction(new ExecuteActionRequest(1,"SAVE_PLAN",payload)));
        }
        verifyNoInteractions(plans);
    }

    @Test void forwardsAllPlanItemsAndAmounts() {
        when(plans.savePlan(eq(1), any(), any(), any(), any(), any())).thenReturn(new DailyPlanService.Receipt(17,0,"CREATE"));
        var item = Map.of("activityTitle", "Lunch", "timeSlot", "12:00", "estimatedAmount", 100, "categoryId", 5);
        service.executeAction(new ExecuteActionRequest(1, "SAVE_PLAN", Map.of("mode","CREATE","planDate","2026-11-29","idempotencyKey","unit-key","title", "Day", "totalBudget", 200,
                "allocatedAmount", 100, "items", List.of(item))));
        verify(plans).savePlan(eq(1), any(), any(), any(), any(), argThat(dto -> dto.getItems().size() == 1
                && dto.getItems().get(0).getEstimatedAmount() == 100 && dto.getItems().get(0).getCategoryId() == 5));
    }
}
