package com.budgetbuddy.notification.dto;

import com.budgetbuddy.notification.NotificationEntity;
import com.fasterxml.jackson.annotation.JsonProperty;

import java.time.LocalDateTime;

/**
 * Data Transfer Object exposing client-relevant notification data for authenticated users.
 */
public class NotificationDto {

    private Integer paymentId;
    private Integer offsetProposalId;
    public Integer getPaymentId() { return paymentId; }
    public Integer getOffsetProposalId() { return offsetProposalId; }

    private Integer id;
    private Integer userId;
    private Integer alertStateId;
    private Integer breachEpisode;
    private String notificationType;
    private String type; // Mapped for Flutter NotificationItem compatibility
    private String title;
    private String message;
    private String channel;
    private String status;
    private Integer budgetId;
    private Integer groupBudgetId;
    private Integer categoryId;
    private Integer sourceTransactionId;
    private Long observedAmount;
    private Long thresholdAmount;
    private Long forecastAmount;
    private LocalDateTime createdAt;
    private LocalDateTime readAt;

    @JsonProperty("isRead")
    private boolean isRead;

    public NotificationDto() {}

    public static NotificationDto fromEntity(NotificationEntity entity) {
        if (entity == null) {
            return null;
        }
        NotificationDto dto = new NotificationDto();
        dto.setId(entity.getId());
        dto.paymentId = entity.getPaymentId();
        dto.offsetProposalId = entity.getOffsetProposalId();
        dto.setUserId(entity.getUserId());
        dto.setAlertStateId(entity.getAlertStateId());
        dto.setBreachEpisode(entity.getBreachEpisode());
        dto.setNotificationType(entity.getNotificationType());
        dto.setType(mapToFlutterType(entity.getNotificationType()));
        dto.setTitle(entity.getTitle());
        dto.setMessage(entity.getMessage());
        dto.setChannel(entity.getChannel());
        dto.setStatus(entity.getStatus());
        dto.setBudgetId(entity.getBudgetId());
        dto.setGroupBudgetId(entity.getGroupBudgetId());
        dto.setCategoryId(entity.getCategoryId());
        dto.setSourceTransactionId(entity.getSourceTransactionId());
        dto.setObservedAmount(entity.getObservedAmount());
        dto.setThresholdAmount(entity.getThresholdAmount());
        dto.setForecastAmount(entity.getForecastAmount());
        dto.setCreatedAt(entity.getCreatedAt());
        dto.setReadAt(entity.getReadAt());
        dto.setRead(entity.getReadAt() != null);
        return dto;
    }

    private static String mapToFlutterType(String notificationType) {
        if (notificationType == null) {
            return "system";
        }
        String upper = notificationType.toUpperCase();
        if (upper.contains("OVERRUN") || upper.contains("BUDGET")) {
            return "budgetAlert";
        } else if (upper.contains("TRIP")) {
            return "tripUpdate";
        } else if (upper.contains("SUMMARY")) {
            return "monthlySummary";
        }
        return "system";
    }

    public Integer getId() {
        return id;
    }

    public void setId(Integer id) {
        this.id = id;
    }

    public Integer getUserId() {
        return userId;
    }

    public void setUserId(Integer userId) {
        this.userId = userId;
    }

    public Integer getAlertStateId() {
        return alertStateId;
    }

    public void setAlertStateId(Integer alertStateId) {
        this.alertStateId = alertStateId;
    }

    public Integer getBreachEpisode() {
        return breachEpisode;
    }

    public void setBreachEpisode(Integer breachEpisode) {
        this.breachEpisode = breachEpisode;
    }

    public String getNotificationType() {
        return notificationType;
    }

    public void setNotificationType(String notificationType) {
        this.notificationType = notificationType;
    }

    public String getType() {
        return type;
    }

    public void setType(String type) {
        this.type = type;
    }

    public String getTitle() {
        return title;
    }

    public void setTitle(String title) {
        this.title = title;
    }

    public String getMessage() {
        return message;
    }

    public void setMessage(String message) {
        this.message = message;
    }

    public String getChannel() {
        return channel;
    }

    public void setChannel(String channel) {
        this.channel = channel;
    }

    public String getStatus() {
        return status;
    }

    public void setStatus(String status) {
        this.status = status;
    }

    public Integer getBudgetId() {
        return budgetId;
    }

    public void setBudgetId(Integer budgetId) {
        this.budgetId = budgetId;
    }

    public Integer getGroupBudgetId() {
        return groupBudgetId;
    }

    public void setGroupBudgetId(Integer groupBudgetId) {
        this.groupBudgetId = groupBudgetId;
    }

    public Integer getCategoryId() {
        return categoryId;
    }

    public void setCategoryId(Integer categoryId) {
        this.categoryId = categoryId;
    }

    public Integer getSourceTransactionId() {
        return sourceTransactionId;
    }

    public void setSourceTransactionId(Integer sourceTransactionId) {
        this.sourceTransactionId = sourceTransactionId;
    }

    public Long getObservedAmount() {
        return observedAmount;
    }

    public void setObservedAmount(Long observedAmount) {
        this.observedAmount = observedAmount;
    }

    public Long getThresholdAmount() {
        return thresholdAmount;
    }

    public void setThresholdAmount(Long thresholdAmount) {
        this.thresholdAmount = thresholdAmount;
    }

    public Long getForecastAmount() {
        return forecastAmount;
    }

    public void setForecastAmount(Long forecastAmount) {
        this.forecastAmount = forecastAmount;
    }

    public LocalDateTime getCreatedAt() {
        return createdAt;
    }

    public void setCreatedAt(LocalDateTime createdAt) {
        this.createdAt = createdAt;
    }

    public LocalDateTime getReadAt() {
        return readAt;
    }

    public void setReadAt(LocalDateTime readAt) {
        this.readAt = readAt;
    }

    public boolean isRead() {
        return isRead;
    }

    public void setRead(boolean read) {
        isRead = read;
    }
}

