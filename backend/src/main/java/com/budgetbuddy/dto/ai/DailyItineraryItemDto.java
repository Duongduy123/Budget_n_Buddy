package com.budgetbuddy.dto.ai;

public class DailyItineraryItemDto {
    private String timeSlot;
    private String activityTitle;
    private String categoryName;
    private Integer categoryId;
    private Long estimatedAmount;
    private String venueName;
    private String venueAddress;
    private String googleMapsUri;

    public DailyItineraryItemDto() {}

    public DailyItineraryItemDto(String timeSlot, String activityTitle, String categoryName, Integer categoryId,
                                 Long estimatedAmount, String venueName, String venueAddress, String googleMapsUri) {
        this.timeSlot = timeSlot;
        this.activityTitle = activityTitle;
        this.categoryName = categoryName;
        this.categoryId = categoryId;
        this.estimatedAmount = estimatedAmount;
        this.venueName = venueName;
        this.venueAddress = venueAddress;
        this.googleMapsUri = googleMapsUri;
    }

    public String getTimeSlot() { return timeSlot; }
    public void setTimeSlot(String timeSlot) { this.timeSlot = timeSlot; }

    public String getActivityTitle() { return activityTitle; }
    public void setActivityTitle(String activityTitle) { this.activityTitle = activityTitle; }

    public String getCategoryName() { return categoryName; }
    public void setCategoryName(String categoryName) { this.categoryName = categoryName; }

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
}

