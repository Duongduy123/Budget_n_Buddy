package com.budgetbuddy.ai;

import com.budgetbuddy.budget.BudgetService;
import com.budgetbuddy.category.CategoryRepository;
import com.budgetbuddy.transaction.TransactionService;
import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verifyNoInteractions;

/** Explicit Vietnamese budget amounts in the simulated Buddy are parsed before any normalisation strips unit letters. */
class AiBuddyAmountParsingTest {
    private final TransactionService transactions = mock(TransactionService.class);
    private final AiBuddyService service = new AiBuddyService(mock(PlaceSearchService.class), mock(DailyPlanService.class),
            transactions, mock(BudgetService.class), mock(CategoryRepository.class));

    @Test void vietnameseUnitsAreHonoured() {
        assertEquals(2_000_000L, service.extractBudgetFromFreeText("Gợi ý hoạt động nhóm 5 người ngân sách 2 triệu", null));
        assertEquals(2_000_000L, service.extractBudgetFromFreeText("đi chơi nhóm, ngân sách 2tr", null));
        assertEquals(2_000_000L, service.extractBudgetFromFreeText("hoạt động cho nhóm, 2 TRIỆU", null));
        assertEquals(1_500_000L, service.extractBudgetFromFreeText("tụ tập nhóm 6 người 1,5 triệu", null));
        assertEquals(200_000L, service.extractBudgetFromFreeText("hoạt động nhóm 4 người 200k", null));
        assertEquals(200_000L, service.extractBudgetFromFreeText("hoạt động nhóm ngân sách 200.000đ", null));
        assertEquals(350_000L, service.extractBudgetFromFreeText("hoạt động nhóm 350 nghìn", null));
    }

    @Test void presetWinsAndMissingOrTinyAmountsUseTheDocumentedDefault() {
        assertEquals(750_000L, service.extractBudgetFromFreeText("nhóm 4 người 2 triệu", 750_000L));
        assertEquals(600_000L, service.extractBudgetFromFreeText("hoạt động nhóm 4 người", null));
        assertEquals(600_000L, service.extractBudgetFromFreeText("nhóm 4 người 5k", null));
    }

    @Test void groupSizeIsNotMistakenForMoney() {
        assertEquals(5, service.extractGroupSize("nhóm 5 người ngân sách 2 triệu", null));
        assertEquals(2_000_000L, service.extractBudgetFromFreeText("nhóm 5 người ngân sách 2 triệu", null));
        assertEquals(4, service.extractGroupSize("ngân sách 2tr", null));
        assertEquals(8, service.extractGroupSize("ngân sách 2tr", 8));
    }

    @Test void parseAmountIsExactWholeVndAndFailsClosed() {
        assertEquals(2_000_000L, AiBuddyService.parseAmount("2 triệu"));
        assertEquals(2_000_000L, AiBuddyService.parseAmount("2tr"));
        assertEquals(200_000L, AiBuddyService.parseAmount("200k"));
        assertEquals(200_000L, AiBuddyService.parseAmount("200K"));
        assertEquals(1_500L, AiBuddyService.parseAmount("1.5k"));
        assertEquals(1_500_000L, AiBuddyService.parseAmount("1.500.000"));
        assertEquals(45_000L, AiBuddyService.parseAmount("45000"));
        assertEquals(0L, AiBuddyService.parseAmount("1.2345k"), "fractional VND is rejected, never rounded");
        assertEquals(0L, AiBuddyService.parseAmount("-50k"));
        assertEquals(0L, AiBuddyService.parseAmount("0"));
        assertEquals(0L, AiBuddyService.parseAmount("abc"));
        assertEquals(0L, AiBuddyService.parseAmount(null));
        assertEquals(0L, AiBuddyService.parseAmount("9223372036854775807 triệu"), "overflow fails closed");
        assertEquals(0L, AiBuddyService.parseAmount("99999999999999999999"));
        assertEquals(0L, AiBuddyService.parseAmount("9007199254740992"), "above exact JSON integer range");
    }

    @Test void parsingNeverWritesAnything() {
        service.extractBudgetFromFreeText("nhóm 4 người 2 triệu", null);
        verifyNoInteractions(transactions);
    }
}
