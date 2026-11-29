package com.budgetbuddy.ai;

import jakarta.persistence.*;
import java.time.LocalDate;
import java.time.LocalDateTime;

@Entity
@Table(name = "daily_plans")
public class DailyPlanEntity {

    @Column(nullable = false)
    private Long version = 0L;
    public void setVersion(Long version) { this.version = version; }
    public Long getVersion() { return version; }

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Integer id;

    @Column(name = "user_id", nullable = false)
    private Integer userId;

    @Column(name = "plan_date", nullable = false)
    private LocalDate planDate;

    @Column(name = "title", nullable = false)
    private String title;

    @Column(name = "total_budget", nullable = false)
    private Long totalBudget;

    @Column(name = "allocated_amount", nullable = false)
    private Long allocatedAmount;

    @Column(name = "status", nullable = false)
    private String status = "ACTIVE";

    @Column(name = "created_at", insertable = false, updatable = false)
    private LocalDateTime createdAt;

    @Column(name = "updated_at", insertable = false, updatable = false)
    private LocalDateTime updatedAt;

    public DailyPlanEntity() {}

    public DailyPlanEntity(Integer userId, LocalDate planDate, String title, Long totalBudget, Long allocatedAmount) {
        this.userId = userId;
        this.planDate = planDate;
        this.title = title;
        this.totalBudget = totalBudget;
        this.allocatedAmount = allocatedAmount;
        this.status = "ACTIVE";
    }

    public Integer getId() { return id; }
    public void setId(Integer id) { this.id = id; }

    public Integer getUserId() { return userId; }
    public void setUserId(Integer userId) { this.userId = userId; }

    public LocalDate getPlanDate() { return planDate; }
    public void setPlanDate(LocalDate planDate) { this.planDate = planDate; }

    public String getTitle() { return title; }
    public void setTitle(String title) { this.title = title; }

    public Long getTotalBudget() { return totalBudget; }
    public void setTotalBudget(Long totalBudget) { this.totalBudget = totalBudget; }

    public Long getAllocatedAmount() { return allocatedAmount; }
    public void setAllocatedAmount(Long allocatedAmount) { this.allocatedAmount = allocatedAmount; }

    public String getStatus() { return status; }
    public void setStatus(String status) { this.status = status; }

    public LocalDateTime getCreatedAt() { return createdAt; }
    public LocalDateTime getUpdatedAt() { return updatedAt; }
}

