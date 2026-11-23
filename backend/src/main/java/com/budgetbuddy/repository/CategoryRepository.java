package com.budgetbuddy.repository;

import com.budgetbuddy.entity.CategoryEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;

@Repository
public interface CategoryRepository extends JpaRepository<CategoryEntity, Integer> {

    /**
     * Find all system-default categories (shared across all users).
     */
    List<CategoryEntity> findByUserIdIsNullAndIsActiveTrue();

    /**
     * Find all categories visible to a given user:
     * System default categories (user_id IS NULL) + user-owned categories (user_id = :userId).
     * Strictly forbids access to other users' categories.
     */
    @Query("SELECT c FROM CategoryEntity c WHERE (c.userId IS NULL OR c.userId = :userId) AND c.isActive = true ORDER BY c.name ASC")
    List<CategoryEntity> findVisibleToUser(@Param("userId") Integer userId);

    /**
     * Find user-owned categories only.
     */
    List<CategoryEntity> findByUserIdAndIsActiveTrue(Integer userId);

    /**
     * Find category by user_id and exact name.
     */
    Optional<CategoryEntity> findByUserIdAndName(Integer userId, String name);

    /**
     * Find system default category by exact name.
     */
    Optional<CategoryEntity> findByUserIdIsNullAndName(String name);
}
