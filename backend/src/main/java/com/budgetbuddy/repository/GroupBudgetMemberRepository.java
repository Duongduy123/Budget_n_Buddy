package com.budgetbuddy.repository;

import com.budgetbuddy.entity.GroupBudgetMemberEntity;
import com.budgetbuddy.entity.GroupBudgetMemberId;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;

@Repository
public interface GroupBudgetMemberRepository extends JpaRepository<GroupBudgetMemberEntity, GroupBudgetMemberId> {

    List<GroupBudgetMemberEntity> findByGroupBudgetId(Integer groupBudgetId);

    List<GroupBudgetMemberEntity> findByUserId(Integer userId);

    Optional<GroupBudgetMemberEntity> findByGroupBudgetIdAndRole(Integer groupBudgetId, String role);

    Optional<GroupBudgetMemberEntity> findByGroupBudgetIdAndUserId(Integer groupBudgetId, Integer userId);

    boolean existsByGroupBudgetIdAndUserId(Integer groupBudgetId, Integer userId);

    List<GroupBudgetMemberEntity> findByGroupBudgetIdAndLeftAtIsNull(Integer groupBudgetId);

    Optional<GroupBudgetMemberEntity> findByGroupBudgetIdAndUserIdAndLeftAtIsNull(Integer groupBudgetId, Integer userId);

    boolean existsByGroupBudgetIdAndUserIdAndLeftAtIsNull(Integer groupBudgetId, Integer userId);

    long countByGroupBudgetIdAndRoleAndLeftAtIsNull(Integer groupBudgetId, String role);
}

