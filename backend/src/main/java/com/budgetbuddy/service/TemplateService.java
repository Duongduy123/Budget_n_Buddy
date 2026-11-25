package com.budgetbuddy.service;

import com.budgetbuddy.dto.TemplateDto;
import com.budgetbuddy.entity.TemplateEntity;
import com.budgetbuddy.repository.CategoryRepository;
import com.budgetbuddy.repository.TemplateRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.NoSuchElementException;

@Service
@Transactional
public class TemplateService {

    private final TemplateRepository templateRepository;
    private final CategoryRepository categoryRepository;

    public TemplateService(TemplateRepository templateRepository, CategoryRepository categoryRepository) {
        this.templateRepository = templateRepository;
        this.categoryRepository = categoryRepository;
    }

    @Transactional(readOnly = true)
    public List<TemplateDto> getVisibleTemplates(Integer userId) {
        List<TemplateEntity> list = (userId != null)
                ? templateRepository.findVisibleTemplates(userId)
                : templateRepository.findByUserIdIsNullOrderByIdAsc();
        return list.stream().map(TemplateDto::fromEntity).toList();
    }

    public TemplateDto createTemplate(Integer userId, TemplateDto dto) {
        if (dto.getName() == null || dto.getName().trim().isEmpty()) {
            throw new IllegalArgumentException("Template name cannot be empty");
        }
        if (dto.getCategoryId() == null || !categoryRepository.existsById(dto.getCategoryId())) {
            throw new IllegalArgumentException("Invalid category ID: " + dto.getCategoryId());
        }
        if (dto.getSuggestedAmount() != null && dto.getSuggestedAmount() <= 0) {
            throw new IllegalArgumentException("Suggested amount must be positive");
        }

        TemplateEntity entity = new TemplateEntity(
                userId,
                dto.getName().trim(),
                dto.getCategoryId(),
                dto.getSuggestedAmount(),
                dto.getDescription(),
                dto.getEmoji(),
                true
        );
        TemplateEntity saved = templateRepository.save(entity);
        return TemplateDto.fromEntity(saved);
    }

    public TemplateDto updateTemplate(Integer userId, Integer id, TemplateDto dto) {
        TemplateEntity entity = templateRepository.findById(id)
                .orElseThrow(() -> new NoSuchElementException("Template not found: " + id));

        if (!entity.isCustom() || entity.getUserId() == null) {
            throw new IllegalStateException("Cannot edit system default template");
        }
        if (!entity.getUserId().equals(userId)) {
            throw new IllegalArgumentException("You are not allowed to edit this template");
        }

        if (dto.getName() != null && !dto.getName().trim().isEmpty()) {
            entity.setName(dto.getName().trim());
        }
        if (dto.getCategoryId() != null) {
            if (!categoryRepository.existsById(dto.getCategoryId())) {
                throw new IllegalArgumentException("Invalid category ID: " + dto.getCategoryId());
            }
            entity.setCategoryId(dto.getCategoryId());
        }
        if (dto.getSuggestedAmount() != null) {
            if (dto.getSuggestedAmount() <= 0) {
                throw new IllegalArgumentException("Suggested amount must be positive");
            }
            entity.setSuggestedAmount(dto.getSuggestedAmount());
        }
        if (dto.getDescription() != null) {
            entity.setDescription(dto.getDescription());
        }
        if (dto.getEmoji() != null && !dto.getEmoji().isBlank()) {
            entity.setEmoji(dto.getEmoji());
        }

        TemplateEntity updated = templateRepository.save(entity);
        return TemplateDto.fromEntity(updated);
    }

    public void deleteTemplate(Integer userId, Integer id) {
        TemplateEntity entity = templateRepository.findById(id)
                .orElseThrow(() -> new NoSuchElementException("Template not found: " + id));

        if (!entity.isCustom() || entity.getUserId() == null) {
            throw new IllegalStateException("Cannot delete system default template");
        }
        if (!entity.getUserId().equals(userId)) {
            throw new IllegalArgumentException("You are not allowed to delete this template");
        }

        templateRepository.delete(entity);
    }
}
