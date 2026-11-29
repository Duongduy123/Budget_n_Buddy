package com.budgetbuddy.event;

import com.budgetbuddy.auth.UserEntity;
import com.budgetbuddy.auth.UserRepository;
import com.budgetbuddy.category.CategoryRepository;
import com.budgetbuddy.event.dto.EventMemberSummaryDto;
import com.budgetbuddy.transaction.TransactionEntity;
import com.budgetbuddy.transaction.TransactionRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.mockito.Mockito;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.when;

class EventMemberSummaryTest {

    private TripRepository tripRepository;
    private GroupBudgetRepository groupBudgetRepository;
    private GroupBudgetMemberRepository memberRepository;
    private GroupBudgetCategoryLimitRepository categoryLimitRepository;
    private UserRepository userRepository;
    private CategoryRepository categoryRepository;
    private TransactionRepository transactionRepository;
    private TripService tripService;

    @BeforeEach
    void setUp() {
        tripRepository = Mockito.mock(TripRepository.class);
        groupBudgetRepository = Mockito.mock(GroupBudgetRepository.class);
        memberRepository = Mockito.mock(GroupBudgetMemberRepository.class);
        categoryLimitRepository = Mockito.mock(GroupBudgetCategoryLimitRepository.class);
        userRepository = Mockito.mock(UserRepository.class);
        categoryRepository = Mockito.mock(CategoryRepository.class);
        transactionRepository = Mockito.mock(TransactionRepository.class);

        tripService = new TripService(
                tripRepository, groupBudgetRepository, memberRepository,
                categoryLimitRepository, userRepository, categoryRepository, transactionRepository
        );
    }

    @Test
    @DisplayName("Legacy expenses remain unallocated without fabricated participant shares")
    void testMemberSummariesNetBalance() {
        TripEntity event = new TripEntity("Team Boardgame", 1, LocalDate.now(), LocalDate.now(), 10);
        event.setId(5);
        when(tripRepository.findById(5)).thenReturn(Optional.of(event));
        when(memberRepository.existsByGroupBudgetIdAndUserIdAndLeftAtIsNull(10, 1)).thenReturn(true);

        GroupBudgetMemberEntity m1 = new GroupBudgetMemberEntity(10, 1, "OWNER", LocalDateTime.now());
        GroupBudgetMemberEntity m2 = new GroupBudgetMemberEntity(10, 2, "MEMBER", LocalDateTime.now());
        when(memberRepository.findByGroupBudgetId(10)).thenReturn(List.of(m1, m2));

        UserEntity u1 = new UserEntity(1, "Alice", "alice@test.vn", "x");
        UserEntity u2 = new UserEntity(2, "Bob", "bob@test.vn", "x");
        when(userRepository.findById(1)).thenReturn(Optional.of(u1));
        when(userRepository.findById(2)).thenReturn(Optional.of(u2));

        TransactionEntity tx1 = new TransactionEntity(1, 1, 300000L, LocalDateTime.now(), "Lẩu", "MANUAL", 5);
        tx1.setId(1);
        tx1.setPaidByUserId(1);
        TransactionEntity tx2 = new TransactionEntity(2, 5, 100000L, LocalDateTime.now(), "Nước", "MANUAL", 5);
        tx2.setId(2);
        tx2.setPaidByUserId(2);
        when(transactionRepository.findByTripId(5)).thenReturn(List.of(tx1, tx2));

        List<EventMemberSummaryDto> summaries = tripService.getMemberSummaries(5, 1);
        assertEquals(2, summaries.size());

        // Existing transactions without allocation retain paid totals and expose unallocated amounts.
        EventMemberSummaryDto alice = summaries.get(0);
        EventMemberSummaryDto bob = summaries.get(1);
        assertEquals(300000L, alice.getTotalPaid());
        assertEquals(0L, alice.getFairShare());
        assertEquals(300000L, alice.getUnallocatedAmount());
        assertEquals(300000L, alice.getNetBalance());

        assertEquals(100000L, bob.getTotalPaid());
        assertEquals(0L, bob.getFairShare());
        assertEquals(100000L, bob.getUnallocatedAmount());
        assertEquals(100000L, bob.getNetBalance());
    }
}

