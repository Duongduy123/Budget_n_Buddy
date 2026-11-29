package com.budgetbuddy.push.dto;

import com.fasterxml.jackson.annotation.JsonAlias;

public class RegisterPushSubscriptionRequest {

    @JsonAlias({"fcmToken", "endpoint", "deviceToken"})
    private String token;

    private String deviceType = "WEB";

    private String userAgent;

    // Optional legacy fields (ignored in FCM, preserved to avoid JSON parse errors)
    private String p256dh;
    private String authKey;

    public RegisterPushSubscriptionRequest() {}

    public RegisterPushSubscriptionRequest(String token, String deviceType, String userAgent) {
        this.token = token;
        this.deviceType = (deviceType != null && !deviceType.isBlank()) ? deviceType.trim().toUpperCase() : "WEB";
        this.userAgent = userAgent;
    }

    public RegisterPushSubscriptionRequest(String endpoint, String p256dh, String authKey, String userAgent) {
        this.token = endpoint;
        this.p256dh = p256dh;
        this.authKey = authKey;
        this.userAgent = userAgent;
        this.deviceType = "WEB";
    }

    public String getToken() {
        return token;
    }

    public void setToken(String token) {
        this.token = token;
    }

    public String getEndpoint() {
        return token;
    }

    public void setEndpoint(String endpoint) {
        this.token = endpoint;
    }

    public String getFcmToken() {
        return token;
    }

    public void setFcmToken(String fcmToken) {
        this.token = fcmToken;
    }

    public String getDeviceType() {
        return deviceType;
    }

    public void setDeviceType(String deviceType) {
        this.deviceType = (deviceType != null && !deviceType.isBlank()) ? deviceType.trim().toUpperCase() : "WEB";
    }

    public String getUserAgent() {
        return userAgent;
    }

    public void setUserAgent(String userAgent) {
        this.userAgent = userAgent;
    }

    public String getP256dh() {
        return p256dh;
    }

    public void setP256dh(String p256dh) {
        this.p256dh = p256dh;
    }

    public String getAuthKey() {
        return authKey;
    }

    public void setAuthKey(String authKey) {
        this.authKey = authKey;
    }

    public String resolveToken() {
        if (token != null && !token.isBlank()) {
            return token.trim();
        }
        return null;
    }
}
