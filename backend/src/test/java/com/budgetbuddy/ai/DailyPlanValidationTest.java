package com.budgetbuddy.ai;

import com.budgetbuddy.ai.dto.*;
import com.budgetbuddy.category.*;
import org.junit.jupiter.api.Test;
import java.time.LocalDate;
import java.util.*;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

class DailyPlanValidationTest {
    final DailyPlanRepository plans = mock(DailyPlanRepository.class);
    final DailyPlanItemRepository items = mock(DailyPlanItemRepository.class);
    final CategoryRepository categories = mock(CategoryRepository.class);
    final DailyPlanService service = new DailyPlanService(plans, items, categories, mock(com.budgetbuddy.payment.FinancialMutationGuard.class), mock(org.springframework.jdbc.core.JdbcTemplate.class));

    @Test void invalidReplacementDoesNotDeleteExistingItems() {
        CategoryEntity category = new CategoryEntity(); category.setId(5); category.setActive(true);
        when(categories.findById(5)).thenReturn(Optional.of(category));
        DailyItineraryItemDto item = new DailyItineraryItemDto();
        item.setCategoryId(5); item.setActivityTitle("Lunch"); item.setEstimatedAmount(100L);
        assertThrows(IllegalArgumentException.class, () -> service.savePlan(1, LocalDate.now(), DailyPlanService.Mode.CREATE, null, "test",
                new DailyItineraryDto("Day", 200L, 90L, List.of(item))));
        assertThrows(IllegalArgumentException.class, () -> service.savePlan(1, LocalDate.now(), DailyPlanService.Mode.CREATE, null, "test",
                new DailyItineraryDto("Day", 200L, 0L, List.of())));
        verifyNoInteractions(plans, items);
    }
}
