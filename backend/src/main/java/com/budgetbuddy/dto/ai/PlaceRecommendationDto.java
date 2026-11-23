package com.budgetbuddy.dto.ai;

public class PlaceRecommendationDto {
    private String name;
    private String category;
    private String address;
    private Long estimatedCost;
    private Double rating;
    private String googleMapsUri;

    public PlaceRecommendationDto() {}

    public PlaceRecommendationDto(String name, String category, String address, Long estimatedCost, Double rating, String googleMapsUri) {
        this.name = name;
        this.category = category;
        this.address = address;
        this.estimatedCost = estimatedCost;
        this.rating = rating;
        this.googleMapsUri = googleMapsUri;
    }

    public String getName() { return name; }
    public void setName(String name) { this.name = name; }

    public String getCategory() { return category; }
    public void setCategory(String category) { this.category = category; }

    public String getAddress() { return address; }
    public void setAddress(String address) { this.address = address; }

    public Long getEstimatedCost() { return estimatedCost; }
    public void setEstimatedCost(Long estimatedCost) { this.estimatedCost = estimatedCost; }

    public Double getRating() { return rating; }
    public void setRating(Double rating) { this.rating = rating; }

    public String getGoogleMapsUri() { return googleMapsUri; }
    public void setGoogleMapsUri(String googleMapsUri) { this.googleMapsUri = googleMapsUri; }
}

