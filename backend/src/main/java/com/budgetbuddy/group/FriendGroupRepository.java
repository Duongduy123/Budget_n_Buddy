package com.budgetbuddy.group;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.List;

public interface FriendGroupRepository extends JpaRepository<FriendGroupEntity, Integer> {
    @Query("SELECT g FROM FriendGroupEntity g, FriendGroupMemberEntity m "
            + "WHERE m.friendGroupId = g.id AND m.userId = :userId AND m.leftAt IS NULL ORDER BY g.id DESC")
    List<FriendGroupEntity> findVisibleByUserId(@Param("userId") Integer userId);
}
