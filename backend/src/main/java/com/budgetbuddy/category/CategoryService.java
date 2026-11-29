package com.budgetbuddy.category;

import com.budgetbuddy.category.dto.CategoryDto;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.NoSuchElementException;
import java.util.stream.Collectors;

@Service
@Transactional(readOnly = true)
public class CategoryService {

    private final CategoryRepository categoryRepository;

    public CategoryService(CategoryRepository categoryRepository) {
        this.categoryRepository = categoryRepository;
    }

    public List<CategoryDto> getVisibleCategories(Integer userId) {
        List<CategoryEntity> entities = (userId != null)
                ? categoryRepository.findVisibleToUser(userId)
                : categoryRepository.findByUserIdIsNullAndIsActiveTrue();
        return entities.stream()
                .map(CategoryDto::fromEntity)
                .collect(Collectors.toList());
    }

    @Transactional
    public CategoryDto createCategory(Integer userId, CategoryDto request) {
        if (userId == null) {
            throw new IllegalArgumentException("User ID is required");
        }
        String name = request.getName() != null ? request.getName().trim() : "";
        if (name.isEmpty()) {
            throw new IllegalArgumentException("Category name cannot be blank");
        }
        categoryRepository.findByUserIdAndName(userId, name).ifPresent(existing -> {
            throw new IllegalStateException("Category already exists: " + name);
        });
        CategoryEntity entity = new CategoryEntity(userId, name, true);
        return CategoryDto.fromEntity(categoryRepository.save(entity));
    }

    @Transactional
    public CategoryDto updateCategory(Integer userId, Integer categoryId, CategoryDto request) {
        CategoryEntity entity = categoryRepository.findById(categoryId)
                .orElseThrow(() -> new NoSuchElementException("Category not found: " + categoryId));
        if (entity.getUserId() == null || !entity.getUserId().equals(userId)) {
            throw new SecurityException("Cannot modify system or another user's category");
        }
        if (request.getName() != null && !request.getName().trim().isEmpty()) {
            entity.setName(request.getName().trim());
        }
        entity.setActive(request.isActive());
        return CategoryDto.fromEntity(categoryRepository.save(entity));
    }

    @Transactional
    public void deleteCategory(Integer userId, Integer categoryId) {
        CategoryEntity entity = categoryRepository.findById(categoryId)
                .orElseThrow(() -> new NoSuchElementException("Category not found: " + categoryId));
        if (entity.getUserId() == null || !entity.getUserId().equals(userId)) {
            throw new SecurityException("Cannot delete system or another user's category");
        }
        categoryRepository.delete(entity);
    }
}
