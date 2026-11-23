package com.budgetbuddy.service;

import com.budgetbuddy.dto.SavingsGoalRequest;
import com.budgetbuddy.entity.SavingsGoalEntity;
import com.budgetbuddy.repository.SavingsGoalRepository;
import com.budgetbuddy.repository.UserRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.time.format.DateTimeParseException;
import java.util.List;
import java.util.NoSuchElementException;

/**
 * Business rules for savings goals. Every operation is scoped to the authenticated owner.
 */
@Service
public class SavingsGoalService {

    private final SavingsGoalRepository savingsGoalRepository;
    private final UserRepository userRepository;

    public SavingsGoalService(SavingsGoalRepository savingsGoalRepository, UserRepository userRepository) {
        this.savingsGoalRepository = savingsGoalRepository;
        this.userRepository = userRepository;
    }

    @Transactional(readOnly = true)
    public List<SavingsGoalEntity> list(Integer userId) {
        return savingsGoalRepository.findByUserIdOrderByIdDesc(userId);
    }

    @Transactional(readOnly = true)
    public SavingsGoalEntity get(Integer id, Integer userId) {
        return loadOwned(id, userId);
    }

    @Transactional
    public SavingsGoalEntity create(Integer userId, SavingsGoalRequest req) {
        if (userId == null || !userRepository.existsById(userId)) {
            throw new IllegalArgumentException("User not found or invalid ID: " + userId);
        }
        SavingsGoalEntity entity = new SavingsGoalEntity();
        entity.setUserId(userId);
        entity.setCurrentAmount(0L);
        apply(entity, req);
        return savingsGoalRepository.save(entity);
    }

    @Transactional
    public SavingsGoalEntity update(Integer id, Integer userId, SavingsGoalRequest req) {
        SavingsGoalEntity entity = loadOwned(id, userId);
        apply(entity, req);
        return savingsGoalRepository.save(entity);
    }

    @Transactional
    public SavingsGoalEntity deposit(Integer id, Integer userId, Long amount) {
        requirePositive(amount);
        SavingsGoalEntity entity = loadOwned(id, userId);
        try {
            entity.setCurrentAmount(Math.addExact(entity.getCurrentAmount(), amount));
        } catch (ArithmeticException ex) {
            throw new IllegalArgumentException("Amount is too large");
        }
        return savingsGoalRepository.save(entity);
    }

    @Transactional
    public SavingsGoalEntity withdraw(Integer id, Integer userId, Long amount) {
        requirePositive(amount);
        SavingsGoalEntity entity = loadOwned(id, userId);
        if (amount > entity.getCurrentAmount()) {
            throw new IllegalArgumentException("Cannot withdraw more than the current savings balance");
        }
        entity.setCurrentAmount(entity.getCurrentAmount() - amount);
        return savingsGoalRepository.save(entity);
    }

    @Transactional
    public void delete(Integer id, Integer userId) {
        savingsGoalRepository.delete(loadOwned(id, userId));
    }

    // ── helpers ───────────────────────────────────────────────────────────────

    private SavingsGoalEntity loadOwned(Integer id, Integer userId) {
        SavingsGoalEntity entity = savingsGoalRepository.findById(id)
                .orElseThrow(() -> new NoSuchElementException("Savings goal not found: " + id));
        if (userId == null || !userId.equals(entity.getUserId())) {
            throw new SecurityException("Savings goal does not belong to the authenticated user");
        }
        return entity;
    }

    private static void requirePositive(Long amount) {
        if (amount == null || amount <= 0) {
            throw new IllegalArgumentException("Amount must be a positive whole VND value");
        }
    }

    private static void apply(SavingsGoalEntity entity, SavingsGoalRequest req) {
        if (req.getName() == null || req.getName().trim().isEmpty()) {
            throw new IllegalArgumentException("Goal name cannot be blank");
        }
        if (req.getTargetAmount() == null || req.getTargetAmount() <= 0) {
            throw new IllegalArgumentException("Target amount must be positive");
        }
        entity.setName(req.getName().trim());
        entity.setTargetAmount(req.getTargetAmount());
        entity.setTargetDate(parseDate(req.getTargetDate()));
        entity.setCategory(blankToDefault(req.getCategory(), "General"));
        entity.setIcon(blankToDefault(req.getIcon(), "savings"));
        entity.setColor(blankToDefault(req.getColor(), "#10B981"));
    }

    private static LocalDate parseDate(String raw) {
        if (raw == null || raw.isBlank()) return null;
        try {
            return LocalDate.parse(raw.trim().substring(0, Math.min(10, raw.trim().length())));
        } catch (DateTimeParseException ex) {
            throw new IllegalArgumentException("Invalid target date, expected yyyy-MM-dd: " + raw);
        }
    }

    private static String blankToDefault(String value, String fallback) {
        return value == null || value.isBlank() ? fallback : value.trim();
    }
}
