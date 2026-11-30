package com.budgetbuddy.alert;

import com.budgetbuddy.budget.BudgetAlertStateRepository;
import com.budgetbuddy.category.CategoryRepository;
import com.budgetbuddy.event.GroupBudgetCategoryLimitRepository;
import com.budgetbuddy.event.GroupBudgetMemberRepository;
import com.budgetbuddy.event.GroupBudgetRepository;
import com.budgetbuddy.event.GroupBudgetService;
import com.budgetbuddy.event.TripRepository;
import com.budgetbuddy.notification.NotificationRepository;
import com.budgetbuddy.payment.FinancialMutationGuard;
import com.budgetbuddy.transaction.TransactionRepository;
import org.junit.jupiter.api.Test;
import org.mockito.Mockito;
import org.springframework.jdbc.core.JdbcTemplate;

import static org.junit.jupiter.api.Assertions.*;

/** GB-05A: mandatory safety collaborators fail fast instead of being silently skipped. */
class RequiredSafetyDependenciesTest {
    private GroupAlertEvaluationService evaluator(FinancialMutationGuard guard) {
        return new GroupAlertEvaluationService(Mockito.mock(GroupBudgetRepository.class),
                Mockito.mock(GroupBudgetCategoryLimitRepository.class), Mockito.mock(GroupBudgetMemberRepository.class),
                Mockito.mock(TripRepository.class), Mockito.mock(TransactionRepository.class),
                Mockito.mock(CategoryRepository.class), Mockito.mock(BudgetAlertStateRepository.class),
                Mockito.mock(NotificationRepository.class), guard);
    }

    @Test void evaluatorRequiresFinancialMutationGuard() {
        var failure = assertThrows(NullPointerException.class, () -> evaluator(null));
        assertTrue(failure.getMessage().contains("mutationGuard"));
        assertNotNull(evaluator(Mockito.mock(FinancialMutationGuard.class)));
    }

    @Test void groupBudgetServiceRequiresGuardAndAlertEnqueueService() {
        var db = Mockito.mock(JdbcTemplate.class);
        var guard = Mockito.mock(FinancialMutationGuard.class);
        var enqueue = Mockito.mock(GroupAlertEvaluationJobEnqueueService.class);
        assertTrue(assertThrows(NullPointerException.class, () -> new GroupBudgetService(db, guard, null, null)).getMessage().contains("alertJobs"));
        assertTrue(assertThrows(NullPointerException.class, () -> new GroupBudgetService(db, null, null, enqueue)).getMessage().contains("guard"));
        assertNotNull(new GroupBudgetService(db, guard, null, enqueue));
    }
}
