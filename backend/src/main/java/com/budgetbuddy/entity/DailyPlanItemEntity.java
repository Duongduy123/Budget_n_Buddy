package com.budgetbuddy.entity;

import jakarta.persistence.*;
import java.time.LocalDateTime;

@Entity
@Table(name = "daily_plan_items")
public class DailyPlanItemEntity {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Integer id;

    @Column(name = "plan_id", nullable = false)
    private Integer planId;

    @Column(name = "time_slot", nullable = false)
    private String timeSlot;

    @Column(name = "activity_title", nullable = false)
    private String activityTitle;

    @Column(name = "category_id", nullable = false)
    private Integer categoryId;

    @Column(name = "estimated_amount", nullable = false)
    private Long estimatedAmount;

    @Column(name = "venue_name")
    private String venueName;

    @Column(name = "venue_address")
    private String venueAddress;

    @Column(name = "google_maps_uri")
    private String googleMapsUri;

    @Column(name = "is_completed", nullable = false)
    private Boolean isCompleted = false;

    @Column(name = "transaction_id")
    private Integer transactionId;

    @Column(name = "created_at", insertable = false, updatable = false)
    private LocalDateTime createdAt;

    @Column(name = "updated_at", insertable = false, updatable = false)
    private LocalDateTime updatedAt;

    public DailyPlanItemEntity() {}

    public DailyPlanItemEntity(Integer planId, String timeSlot, String activityTitle, Integer categoryId,
                               Long estimatedAmount, String venueName, String venueAddress, String googleMapsUri) {
        this.planId = planId;
        this.timeSlot = timeSlot;
        this.activityTitle = activityTitle;
        this.categoryId = categoryId;
        this.estimatedAmount = estimatedAmount;
        this.venueName = venueName;
        this.venueAddress = venueAddress;
        this.googleMapsUri = googleMapsUri;
        this.isCompleted = false;
    }

    public Integer getId() { return id; }
    public void setId(Integer id) { this.id = id; }

    public Integer getPlanId() { return planId; }
    public void setPlanId(Integer planId) { this.planId = planId; }

    public String getTimeSlot() { return timeSlot; }
    public void setTimeSlot(String timeSlot) { this.timeSlot = timeSlot; }

    public String getActivityTitle() { return activityTitle; }
    public void setActivityTitle(String activityTitle) { this.activityTitle = activityTitle; }

    public Integer getCategoryId() { return categoryId; }
    public void setCategoryId(Integer categoryId) { this.categoryId = categoryId; }

    public Long getEstimatedAmount() { return estimatedAmount; }
    public void setEstimatedAmount(Long estimatedAmount) { this.estimatedAmount = estimatedAmount; }

    public String getVenueName() { return venueName; }
    public void setVenueName(String venueName) { this.venueName = venueName; }

    public String getVenueAddress() { return venueAddress; }
    public void setVenueAddress(String venueAddress) { this.venueAddress = venueAddress; }

    public String getGoogleMapsUri() { return googleMapsUri; }
    public void setGoogleMapsUri(String googleMapsUri) { this.googleMapsUri = googleMapsUri; }

    public Boolean getIsCompleted() { return isCompleted; }
    public void setIsCompleted(Boolean completed) { isCompleted = completed; }

    public Integer getTransactionId() { return transactionId; }
    public void setTransactionId(Integer transactionId) { this.transactionId = transactionId; }

    public LocalDateTime getCreatedAt() { return createdAt; }
    public LocalDateTime getUpdatedAt() { return updatedAt; }
}

