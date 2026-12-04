package com.budgetbuddy.group;

import jakarta.persistence.*;
import java.time.LocalDateTime;

/** Membership of a user in a friend group. Table: friend_group_members (PK: group + user). */
@Entity
@Table(name = "friend_group_members")
@IdClass(FriendGroupMemberId.class)
public class FriendGroupMemberEntity {
    @Id
    @Column(name = "friend_group_id", nullable = false)
    private Integer friendGroupId;

    @Id
    @Column(name = "user_id", nullable = false)
    private Integer userId;

    @Column(name = "role", nullable = false)
    private String role;

    @Column(name = "joined_at", nullable = false)
    private LocalDateTime joinedAt;

    @Column(name = "left_at")
    private LocalDateTime leftAt;

    @Column(name = "created_at", insertable = false, updatable = false)
    private LocalDateTime createdAt;

    @Column(name = "updated_at", insertable = false, updatable = false)
    private LocalDateTime updatedAt;

    public FriendGroupMemberEntity() {}

    public FriendGroupMemberEntity(Integer friendGroupId, Integer userId, String role, LocalDateTime joinedAt) {
        this.friendGroupId = friendGroupId;
        this.userId = userId;
        this.role = role;
        this.joinedAt = joinedAt;
    }

    public Integer getFriendGroupId() { return friendGroupId; }
    public Integer getUserId() { return userId; }
    public String getRole() { return role; }
    public void setRole(String role) { this.role = role; }
    public LocalDateTime getJoinedAt() { return joinedAt; }
    public void setJoinedAt(LocalDateTime joinedAt) { this.joinedAt = joinedAt; }
    public LocalDateTime getLeftAt() { return leftAt; }
    public void setLeftAt(LocalDateTime leftAt) { this.leftAt = leftAt; }
}
