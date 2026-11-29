package com.budgetbuddy.push.dto;

import com.budgetbuddy.push.PushSubscriptionEntity;
import com.fasterxml.jackson.annotation.JsonProperty;

import java.time.LocalDateTime;

public class PushSubscriptionDto {

    private Integer id;
    private Integer userId;
    private String token;
    private String deviceType;
    private String userAgent;
    private LocalDateTime lastSuccessAt;
    private LocalDateTime createdAt;

    public PushSubscriptionDto() {}

    public static PushSubscriptionDto fromEntity(PushSubscriptionEntity entity) {
        if (entity == null) {
            return null;
        }
        PushSubscriptionDto dto = new PushSubscriptionDto();
        dto.setId(entity.getId());
        dto.setUserId(entity.getUserId());
        dto.setToken(entity.getFcmToken());
        dto.setDeviceType(entity.getDeviceType());
        dto.setUserAgent(entity.getUserAgent());
        dto.setLastSuccessAt(entity.getLastSuccessAt());
        dto.setCreatedAt(entity.getCreatedAt());
        return dto;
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

    public String getToken() {
        return token;
    }

    public void setToken(String token) {
        this.token = token;
    }

    @JsonProperty("fcmToken")
    public String getFcmToken() {
        return token;
    }

    @JsonProperty("endpoint")
    public String getEndpoint() {
        return token;
    }

    public String getDeviceType() {
        return deviceType;
    }

    public void setDeviceType(String deviceType) {
        this.deviceType = deviceType;
    }

    public String getUserAgent() {
        return userAgent;
    }

    public void setUserAgent(String userAgent) {
        this.userAgent = userAgent;
    }

    public LocalDateTime getLastSuccessAt() {
        return lastSuccessAt;
    }

    public void setLastSuccessAt(LocalDateTime lastSuccessAt) {
        this.lastSuccessAt = lastSuccessAt;
    }

    public LocalDateTime getCreatedAt() {
        return createdAt;
    }

    public void setCreatedAt(LocalDateTime createdAt) {
        this.createdAt = createdAt;
    }
}
