package com.budgetbuddy.service.ai;

import com.budgetbuddy.dto.ai.DailyItineraryDto;
import com.budgetbuddy.dto.ai.DailyItineraryItemDto;
import com.budgetbuddy.entity.DailyPlanEntity;
import com.budgetbuddy.entity.DailyPlanItemEntity;
import com.budgetbuddy.repository.DailyPlanItemRepository;
import com.budgetbuddy.repository.DailyPlanRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.util.List;
import java.util.Optional;

@Service
public class DailyPlanService {

    private final DailyPlanRepository dailyPlanRepository;
    private final DailyPlanItemRepository dailyPlanItemRepository;

    public DailyPlanService(DailyPlanRepository dailyPlanRepository, DailyPlanItemRepository dailyPlanItemRepository) {
        this.dailyPlanRepository = dailyPlanRepository;
        this.dailyPlanItemRepository = dailyPlanItemRepository;
    }

    @Transactional
    public DailyPlanEntity saveItineraryAsDailyPlan(Integer userId, LocalDate date, DailyItineraryDto itinerary) {
        LocalDate planDate = (date != null) ? date : LocalDate.now();

        // If a plan already exists for today, update it or replace
        Optional<DailyPlanEntity> existing = dailyPlanRepository.findByUserIdAndPlanDate(userId, planDate);
        DailyPlanEntity plan = existing.orElseGet(DailyPlanEntity::new);

        plan.setUserId(userId);
        plan.setPlanDate(planDate);
        plan.setTitle(itinerary.getTitle() != null ? itinerary.getTitle() : "Kế hoạch ngày " + planDate);
        plan.setTotalBudget(itinerary.getTotalBudget() != null ? itinerary.getTotalBudget() : 0L);
        plan.setAllocatedAmount(itinerary.getTotalAllocated() != null ? itinerary.getTotalAllocated() : 0L);
        plan.setStatus("ACTIVE");

        DailyPlanEntity savedPlan = dailyPlanRepository.save(plan);

        // Save items
        if (itinerary.getItems() != null && !itinerary.getItems().isEmpty()) {
            for (DailyItineraryItemDto item : itinerary.getItems()) {
                DailyPlanItemEntity itemEntity = new DailyPlanItemEntity(
                        savedPlan.getId(),
                        item.getTimeSlot() != null ? item.getTimeSlot() : "Cả ngày",
                        item.getActivityTitle() != null ? item.getActivityTitle() : "Hoạt động",
                        item.getCategoryId() != null ? item.getCategoryId() : 1, // Fallback to category 1 if not given
                        item.getEstimatedAmount() != null ? item.getEstimatedAmount() : 0L,
                        item.getVenueName(),
                        item.getVenueAddress(),
                        item.getGoogleMapsUri()
                );
                dailyPlanItemRepository.save(itemEntity);
            }
        }

        return savedPlan;
    }

    public List<DailyPlanEntity> getPlansByUser(Integer userId) {
        return dailyPlanRepository.findByUserIdOrderByPlanDateDesc(userId);
    }

    public List<DailyPlanItemEntity> getPlanItems(Integer planId) {
        return dailyPlanItemRepository.findByPlanIdOrderByTimeSlotAsc(planId);
    }
}

