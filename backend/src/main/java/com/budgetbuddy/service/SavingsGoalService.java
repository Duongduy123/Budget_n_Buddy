package com.budgetbuddy.service;

import com.budgetbuddy.dto.SavingsGoalDto;
import com.budgetbuddy.entity.SavingsGoalEntity;
import com.budgetbuddy.repository.SavingsGoalRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

@Service
public class SavingsGoalService {

    private final SavingsGoalRepository savingsGoalRepository;

    public SavingsGoalService(SavingsGoalRepository savingsGoalRepository) {
        this.savingsGoalRepository = savingsGoalRepository;
    }

    public List<SavingsGoalDto> getGoals(String userId) {
        List<SavingsGoalEntity> entities = savingsGoalRepository.findByUserIdOrderByCreatedAtDesc(userId);
        List<SavingsGoalDto> dtos = new ArrayList<>();
        for (SavingsGoalEntity e : entities) {
            dtos.add(toDto(e));
        }
        return dtos;
    }

    public SavingsGoalDto getGoalById(String id) {
        SavingsGoalEntity e = savingsGoalRepository.findById(id).orElse(null);
        return e != null ? toDto(e) : null;
    }

    @Transactional
    public SavingsGoalDto createOrUpdateGoal(SavingsGoalDto dto) {
        SavingsGoalEntity entity;
        if (dto.getId() != null && savingsGoalRepository.existsById(dto.getId())) {
            entity = savingsGoalRepository.findById(dto.getId()).get();
        } else {
            entity = new SavingsGoalEntity();
            entity.setId(dto.getId() != null && !dto.getId().isEmpty() ? dto.getId() : UUID.randomUUID().toString());
            entity.setCreatedAt(LocalDateTime.now());
        }

        entity.setUserId(dto.getUserId());
        entity.setName(dto.getName());
        entity.setTargetAmount(dto.getTargetAmount());
        entity.setCurrentAmount(dto.getCurrentAmount() != null ? dto.getCurrentAmount() : 0L);
        if (dto.getTargetDate() != null && !dto.getTargetDate().isEmpty()) {
            entity.setTargetDate(LocalDate.parse(dto.getTargetDate().substring(0, 10)));
        } else {
            entity.setTargetDate(null);
        }
        entity.setCategory(dto.getCategory() != null ? dto.getCategory() : "General");
        entity.setIcon(dto.getIcon() != null ? dto.getIcon() : "savings");
        entity.setColor(dto.getColor() != null ? dto.getColor() : "#10B981");

        SavingsGoalEntity saved = savingsGoalRepository.save(entity);
        return toDto(saved);
    }

    @Transactional
    public SavingsGoalDto deposit(String id, Long amount) {
        SavingsGoalEntity entity = savingsGoalRepository.findById(id)
                .orElseThrow(() -> new RuntimeException("Savings goal not found: " + id));
        entity.setCurrentAmount(entity.getCurrentAmount() + amount);
        return toDto(savingsGoalRepository.save(entity));
    }

    @Transactional
    public SavingsGoalDto withdraw(String id, Long amount) {
        SavingsGoalEntity entity = savingsGoalRepository.findById(id)
                .orElseThrow(() -> new RuntimeException("Savings goal not found: " + id));
        long newAmount = Math.max(0, entity.getCurrentAmount() - amount);
        entity.setCurrentAmount(newAmount);
        return toDto(savingsGoalRepository.save(entity));
    }

    @Transactional
    public void deleteGoal(String id) {
        savingsGoalRepository.deleteById(id);
    }

    private SavingsGoalDto toDto(SavingsGoalEntity entity) {
        SavingsGoalDto dto = new SavingsGoalDto();
        dto.setId(entity.getId());
        dto.setUserId(entity.getUserId());
        dto.setName(entity.getName());
        dto.setTargetAmount(entity.getTargetAmount());
        dto.setCurrentAmount(entity.getCurrentAmount());
        dto.setTargetDate(entity.getTargetDate() != null ? entity.getTargetDate().toString() : null);
        dto.setCategory(entity.getCategory());
        dto.setIcon(entity.getIcon());
        dto.setColor(entity.getColor());
        dto.setCreatedAt(entity.getCreatedAt().toString());
        return dto;
    }
}
