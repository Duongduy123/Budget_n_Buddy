package com.budgetbuddy.group;

import java.io.Serializable;
import java.util.Objects;

public class FriendGroupMemberId implements Serializable {
    private Integer friendGroupId;
    private Integer userId;

    public FriendGroupMemberId() {}

    public FriendGroupMemberId(Integer friendGroupId, Integer userId) {
        this.friendGroupId = friendGroupId;
        this.userId = userId;
    }

    public Integer getFriendGroupId() { return friendGroupId; }
    public Integer getUserId() { return userId; }

    @Override
    public boolean equals(Object o) {
        if (this == o) return true;
        if (!(o instanceof FriendGroupMemberId that)) return false;
        return Objects.equals(friendGroupId, that.friendGroupId) && Objects.equals(userId, that.userId);
    }

    @Override
    public int hashCode() { return Objects.hash(friendGroupId, userId); }
}
