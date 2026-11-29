package com.budgetbuddy.ai;

import jakarta.persistence.*;
import java.time.LocalDateTime;

@Entity
@Table(name = "activity_catalog")
public class ActivityCatalogEntity {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Integer id;

    @Column(name = "title", nullable = false, length = 200)
    private String title;

    @Column(name = "description", nullable = false, columnDefinition = "TEXT")
    private String description;

    @Column(name = "setting", nullable = false, length = 16)
    private String setting; // INDOOR, OUTDOOR, HYBRID

    @Column(name = "category", nullable = false, length = 32)
    private String category; // GAME, FOOD, CAFE, SPORT, ENTERTAINMENT, BONDING

    @Column(name = "min_group_size", nullable = false)
    private Integer minGroupSize = 1;

    @Column(name = "max_group_size", nullable = false)
    private Integer maxGroupSize = 20;

    @Column(name = "estimated_cost_per_person", nullable = false)
    private Long estimatedCostPerPerson = 0L;

    @Column(name = "duration_minutes", nullable = false)
    private Integer durationMinutes = 60;

    @Column(name = "tags", nullable = false, columnDefinition = "TEXT")
    private String tags = "";

    @Column(name = "location_hint", length = 255)
    private String locationHint;

    @Column(name = "created_at", insertable = false, updatable = false)
    private LocalDateTime createdAt;

    @Column(name = "updated_at", insertable = false, updatable = false)
    private LocalDateTime updatedAt;

    public ActivityCatalogEntity() {}

    public ActivityCatalogEntity(String title, String description, String setting, String category,
                                 Integer minGroupSize, Integer maxGroupSize, Long estimatedCostPerPerson,
                                 Integer durationMinutes, String tags, String locationHint) {
        this.title = title;
        this.description = description;
        this.setting = setting;
        this.category = category;
        this.minGroupSize = minGroupSize;
        this.maxGroupSize = maxGroupSize;
        this.estimatedCostPerPerson = estimatedCostPerPerson;
        this.durationMinutes = durationMinutes;
        this.tags = tags;
        this.locationHint = locationHint;
    }

    public Integer getId() { return id; }
    public void setId(Integer id) { this.id = id; }

    public String getTitle() { return title; }
    public void setTitle(String title) { this.title = title; }

    public String getDescription() { return description; }
    public void setDescription(String description) { this.description = description; }

    public String getSetting() { return setting; }
    public void setSetting(String setting) { this.setting = setting; }

    public String getCategory() { return category; }
    public void setCategory(String category) { this.category = category; }

    public Integer getMinGroupSize() { return minGroupSize; }
    public void setMinGroupSize(Integer minGroupSize) { this.minGroupSize = minGroupSize; }

    public Integer getMaxGroupSize() { return maxGroupSize; }
    public void setMaxGroupSize(Integer maxGroupSize) { this.maxGroupSize = maxGroupSize; }

    public Long getEstimatedCostPerPerson() { return estimatedCostPerPerson; }
    public void setEstimatedCostPerPerson(Long estimatedCostPerPerson) { this.estimatedCostPerPerson = estimatedCostPerPerson; }

    public Integer getDurationMinutes() { return durationMinutes; }
    public void setDurationMinutes(Integer durationMinutes) { this.durationMinutes = durationMinutes; }

    public String getTags() { return tags; }
    public void setTags(String tags) { this.tags = tags; }

    public String getLocationHint() { return locationHint; }
    public void setLocationHint(String locationHint) { this.locationHint = locationHint; }
}

