package com.budgetbuddy.notification.dto;

/**
 * Data Transfer Object representing the unread notification count for an authenticated user.
 */
public class UnreadCountDto {

    private long unreadCount;

    public UnreadCountDto() {}

    public UnreadCountDto(long unreadCount) {
        this.unreadCount = unreadCount;
    }

    public long getUnreadCount() {
        return unreadCount;
    }

    public void setUnreadCount(long unreadCount) {
        this.unreadCount = unreadCount;
    }
}

