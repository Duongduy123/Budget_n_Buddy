package com.budgetbuddy.service;

import com.budgetbuddy.dto.SpendingSummaryDto;
import com.budgetbuddy.entity.TransactionEntity;
import com.budgetbuddy.repository.TransactionRepository;
import org.springframework.stereotype.Service;

import java.time.LocalDateTime;
import java.util.*;

@Service
public class TransactionService {

    private final TransactionRepository transactionRepository;

    public TransactionService(TransactionRepository transactionRepository) {
        this.transactionRepository = transactionRepository;
    }

    public List<TransactionEntity> getTransactions(String userId, Integer year, Integer month) {
        if (year != null && month != null) {
            return transactionRepository.findByUserIdAndYearAndMonth(userId, year, month);
        }
        return transactionRepository.findByUserIdOrderByDateDesc(userId);
    }

    public Optional<TransactionEntity> getTransactionById(String id) {
        return transactionRepository.findById(id);
    }

    public TransactionEntity createTransaction(TransactionEntity transaction) {
        if (transaction.getId() == null || transaction.getId().trim().isEmpty()) {
            transaction.setId(UUID.randomUUID().toString());
        }
        if (transaction.getCreatedAt() == null) {
            transaction.setCreatedAt(LocalDateTime.now());
        }
        return transactionRepository.save(transaction);
    }

    public TransactionEntity updateTransaction(String id, TransactionEntity updated) {
        TransactionEntity existing = transactionRepository.findById(id)
                .orElseThrow(() -> new NoSuchElementException("Transaction not found: " + id));

        existing.setCategoryId(updated.getCategoryId());
        existing.setAmount(updated.getAmount());
        existing.setDate(updated.getDate());
        existing.setTitle(updated.getTitle());
        existing.setNote(updated.getNote());
        existing.setPaymentMethod(updated.getPaymentMethod());
        existing.setUpdatedAt(LocalDateTime.now());

        return transactionRepository.save(existing);
    }

    public void deleteTransaction(String id) {
        transactionRepository.deleteById(id);
    }

    public SpendingSummaryDto getSpendingSummary(String userId, int year, int month) {
        List<TransactionEntity> list = transactionRepository.findByUserIdAndYearAndMonth(userId, year, month);
        long total = 0;
        Map<String, Long> categoryMap = new HashMap<>();

        for (TransactionEntity tx : list) {
            total += tx.getAmount();
            categoryMap.merge(tx.getCategoryId(), tx.getAmount(), Long::sum);
        }

        return new SpendingSummaryDto(total, list.size(), categoryMap);
    }
}

