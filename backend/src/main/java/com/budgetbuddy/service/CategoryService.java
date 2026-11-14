package com.budgetbuddy.service;

import com.budgetbuddy.dto.CategoryDto;
import com.budgetbuddy.entity.CategoryEntity;
import com.budgetbuddy.repository.CategoryRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.stream.Collectors;

@Service
@Transactional(readOnly = true)
public class CategoryService {

    private final CategoryRepository categoryRepository;

    public CategoryService(CategoryRepository categoryRepository) {
        this.categoryRepository = categoryRepository;
    }

    public List<CategoryDto> getVisibleCategories(Integer userId) {
        List<CategoryEntity> entities;
        if (userId != null) {
            entities = categoryRepository.findVisibleToUser(userId);
        } else {
            entities = categoryRepository.findByUserIdIsNullAndIsActiveTrue();
        }
        return entities.stream()
                .map(CategoryDto::fromEntity)
                .collect(Collectors.toList());
    }
}

