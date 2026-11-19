package com.budgetbuddy.entity;

import jakarta.persistence.*;

@Entity
@Table(name = "trip_members")
public class TripMemberEntity {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "trip_id", nullable = false)
    private TripEntity trip;

    @Column(nullable = false)
    private String userId;

    @Column(nullable = false)
    private String name;

    private String email;

    @Column(nullable = false)
    private boolean isOwner;

    public TripMemberEntity() {}

    public TripMemberEntity(TripEntity trip, String userId, String name, String email, boolean isOwner) {
        this.trip = trip;
        this.userId = userId;
        this.name = name;
        this.email = email;
        this.isOwner = isOwner;
    }

    public Long getId() { return id; }
    public void setId(Long id) { this.id = id; }

    public TripEntity getTrip() { return trip; }
    public void setTrip(TripEntity trip) { this.trip = trip; }

    public String getUserId() { return userId; }
    public void setUserId(String userId) { this.userId = userId; }

    public String getName() { return name; }
    public void setName(String name) { this.name = name; }

    public String getEmail() { return email; }
    public void setEmail(String email) { this.email = email; }

    public boolean isOwner() { return isOwner; }
    public void setOwner(boolean owner) { isOwner = owner; }
}
