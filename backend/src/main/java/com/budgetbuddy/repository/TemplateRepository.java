package com.budgetbuddy.repository;

import com.budgetbuddy.entity.TemplateEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.util.List;

@Repository
public interface TemplateRepository extends JpaRepository<TemplateEntity, Integer> {

    @Query("SELECT t FROM TemplateEntity t WHERE t.userId IS NULL OR t.userId = :userId ORDER BY t.isCustom ASC, t.id ASC")
    List<TemplateEntity> findVisibleTemplates(@Param("userId") Integer userId);

    List<TemplateEntity> findByUserIdIsNullOrderByIdAsc();
}
