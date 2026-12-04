package com.budgetbuddy.group;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;

public interface FriendGroupMemberRepository extends JpaRepository<FriendGroupMemberEntity, FriendGroupMemberId> {
    List<FriendGroupMemberEntity> findByFriendGroupIdAndLeftAtIsNull(Integer friendGroupId);
    Optional<FriendGroupMemberEntity> findByFriendGroupIdAndUserId(Integer friendGroupId, Integer userId);
    Optional<FriendGroupMemberEntity> findByFriendGroupIdAndUserIdAndLeftAtIsNull(Integer friendGroupId, Integer userId);
}
