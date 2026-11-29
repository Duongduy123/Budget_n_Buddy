package com.budgetbuddy.transaction;

import com.budgetbuddy.transaction.dto.ParsedExpenseDto;
import com.budgetbuddy.category.CategoryEntity;
import com.budgetbuddy.category.CategoryRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.mockito.Mockito;

import java.util.List;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.when;

class ExpenseParserServiceTest {

    private CategoryRepository categoryRepository;
    private ExpenseParserService expenseParserService;

    @BeforeEach
    void setUp() {
        categoryRepository = Mockito.mock(CategoryRepository.class);

        // Mock common system categories
        CategoryEntity foodCat = new CategoryEntity();
        foodCat.setId(1);
        foodCat.setName("Ăn uống");

        CategoryEntity transportCat = new CategoryEntity();
        transportCat.setId(2);
        transportCat.setName("Di chuyển");

        CategoryEntity shoppingCat = new CategoryEntity();
        shoppingCat.setId(3);
        shoppingCat.setName("Mua sắm");

        CategoryEntity utilCat = new CategoryEntity();
        utilCat.setId(4);
        utilCat.setName("Tiền ích");

        when(categoryRepository.findByUserIdIsNullAndName("Ăn uống")).thenReturn(Optional.of(foodCat));
        when(categoryRepository.findByUserIdIsNullAndName("Di chuyển")).thenReturn(Optional.of(transportCat));
        when(categoryRepository.findByUserIdIsNullAndName("Mua sắm")).thenReturn(Optional.of(shoppingCat));
        when(categoryRepository.findByUserIdIsNullAndName("Tiện ích")).thenReturn(Optional.of(utilCat));

        expenseParserService = new ExpenseParserService(categoryRepository);
    }

    @Test
    @DisplayName("parseExpenses: returns empty list for null or blank input")
    void testBlankInput() {
        assertTrue(expenseParserService.parseExpenses(null).isEmpty());
        assertTrue(expenseParserService.parseExpenses("   ").isEmpty());
    }

    @Test
    @DisplayName("parseExpensesWithRules: correctly parses rule-based patterns")
    void testRuleBasedParsing() {
        List<ParsedExpenseDto> results = expenseParserService.parseExpensesWithRules("Ăn trưa 45k");
        assertFalse(results.isEmpty());
        ParsedExpenseDto dto = results.get(0);
        assertEquals(45000L, dto.getAmount());
        assertEquals("Ăn trưa", dto.getTitle());
        assertEquals(1, dto.getCategoryId());
    }

    @Test
    @DisplayName("resolveCategoryIdFuzzy: resolves without diacritics and fuzzy names")
    void testFuzzyCategoryResolution() {
        assertEquals(1, expenseParserService.resolveCategoryIdFuzzy("An uong"));
        assertEquals(1, expenseParserService.resolveCategoryIdFuzzy("ăn uống"));
        assertEquals(2, expenseParserService.resolveCategoryIdFuzzy("di chuyen"));
        assertEquals(3, expenseParserService.resolveCategoryIdFuzzy("mua sam"));
    }

    @Test
    @DisplayName("parseExpenseImage: rejects null or blank imageBase64")
    void testBlankImageInput() {
        assertThrows(ExpenseImageException.class, () -> expenseParserService.parseExpenseImage(null, "image/jpeg", null));
        assertThrows(ExpenseImageException.class, () -> expenseParserService.parseExpenseImage("   ", "image/jpeg", "note"));
    }

    @Test
    @DisplayName("parseExpenseImage: invalid or offline images never fabricate an expense")
    void testInvalidImageDoesNotFabricateExpense() {
        assertThrows(ExpenseImageException.class, () -> expenseParserService.parseExpenseImage("fakeBase64String", "image/jpeg", "receipt"));
    }
}
