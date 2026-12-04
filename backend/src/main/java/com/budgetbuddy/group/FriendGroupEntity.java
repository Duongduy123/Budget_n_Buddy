package com.budgetbuddy.group;

import jakarta.persistence.*;
import java.time.LocalDateTime;

/** A persistent group of people that contains many events (trips). Table: friend_groups. */
@Entity
@Table(name = "friend_groups")
public class FriendGroupEntity {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Integer id;

    @Column(name = "name", nullable = false)
    private String name;

    @Column(name = "created_by", nullable = false)
    private Integer createdBy;

    @Column(name = "created_at", insertable = false, updatable = false)
    private LocalDateTime createdAt;

    @Column(name = "updated_at", insertable = false, updatable = false)
    private LocalDateTime updatedAt;

    public FriendGroupEntity() {}

    public FriendGroupEntity(String name, Integer createdBy) {
        this.name = name;
        this.createdBy = createdBy;
    }

    public Integer getId() { return id; }
    public String getName() { return name; }
    public void setName(String name) { this.name = name; }
    public Integer getCreatedBy() { return createdBy; }
    public LocalDateTime getCreatedAt() { return createdAt; }
    public LocalDateTime getUpdatedAt() { return updatedAt; }
}
