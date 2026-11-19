package com.budgetbuddy.entity;

import jakarta.persistence.*;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;

@Entity
@Table(name = "trips")
public class TripEntity {

    @Id
    private String id;

    @Column(nullable = false)
    private String name;

    @Column(nullable = false)
    private String ownerId;

    @Column(nullable = false)
    private LocalDate startDate;

    private LocalDate endDate;

    private Long budgetLimit;

    @Column(length = 1000)
    private String description;

    @Column(nullable = false)
    private LocalDateTime createdAt;

    @OneToMany(mappedBy = "trip", cascade = CascadeType.ALL, orphanRemoval = true, fetch = FetchType.EAGER)
    private List<TripMemberEntity> members = new ArrayList<>();

    @OneToMany(mappedBy = "trip", cascade = CascadeType.ALL, orphanRemoval = true, fetch = FetchType.LAZY)
    private List<TripExpenseEntity> expenses = new ArrayList<>();

    public TripEntity() {}

    public TripEntity(String id, String name, String ownerId, LocalDate startDate, LocalDate endDate, Long budgetLimit, String description, LocalDateTime createdAt) {
        this.id = id;
        this.name = name;
        this.ownerId = ownerId;
        this.startDate = startDate;
        this.endDate = endDate;
        this.budgetLimit = budgetLimit;
        this.description = description;
        this.createdAt = createdAt;
    }

    public String getId() { return id; }
    public void setId(String id) { this.id = id; }

    public String getName() { return name; }
    public void setName(String name) { this.name = name; }

    public String getOwnerId() { return ownerId; }
    public void setOwnerId(String ownerId) { this.ownerId = ownerId; }

    public LocalDate getStartDate() { return startDate; }
    public void setStartDate(LocalDate startDate) { this.startDate = startDate; }

    public LocalDate getEndDate() { return endDate; }
    public void setEndDate(LocalDate endDate) { this.endDate = endDate; }

    public Long getBudgetLimit() { return budgetLimit; }
    public void setBudgetLimit(Long budgetLimit) { this.budgetLimit = budgetLimit; }

    public String getDescription() { return description; }
    public void setDescription(String description) { this.description = description; }

    public LocalDateTime getCreatedAt() { return createdAt; }
    public void setCreatedAt(LocalDateTime createdAt) { this.createdAt = createdAt; }

    public List<TripMemberEntity> getMembers() { return members; }
    public void setMembers(List<TripMemberEntity> members) { this.members = members; }

    public List<TripExpenseEntity> getExpenses() { return expenses; }
    public void setExpenses(List<TripExpenseEntity> expenses) { this.expenses = expenses; }
}
