package com.budgetbuddy.budget;

import java.time.LocalDate;
import java.util.List;

/** Numeric month wire contract shared with Flutter. */
public record BudgetDto(Integer id, Integer userId, Integer year, Integer month,
                        Long totalLimit, List<BudgetCategoryLimitEntity> categoryLimits) {
    public static BudgetDto from(BudgetEntity entity) {
        return new BudgetDto(entity.getId(), entity.getUserId(), entity.getYear(),
                entity.getMonthValue(), entity.getTotalLimit(), entity.getCategoryLimits());
    }

    public BudgetEntity toEntity(Integer actorId, boolean create) {
        if ((year == null) != (month == null)) {
            throw new IllegalArgumentException("Both year and month must be supplied together");
        }
        if (create && (year == null || month == null)) {
            throw new IllegalArgumentException("Year and month are required");
        }
        BudgetEntity entity = new BudgetEntity();
        entity.setUserId(actorId);
        if (year != null) {
            if (year < 1900 || year > 9999 || month < 1 || month > 12) {
                throw new IllegalArgumentException("Invalid year or month");
            }
            entity.setMonth(LocalDate.of(year, month, 1));
        }
        entity.setTotalLimit(totalLimit);
        entity.setCategoryLimits(categoryLimits);
        return entity;
    }
}
