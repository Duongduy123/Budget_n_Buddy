package com.budgetbuddy.service;

import com.budgetbuddy.dto.SplitSummaryDto;
import com.budgetbuddy.dto.TripDto;
import com.budgetbuddy.dto.TripExpenseDto;
import com.budgetbuddy.entity.TripEntity;
import com.budgetbuddy.entity.TripExpenseEntity;
import com.budgetbuddy.entity.TripMemberEntity;
import com.budgetbuddy.repository.TripExpenseRepository;
import com.budgetbuddy.repository.TripRepository;
import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.*;

@Service
public class TripService {

    private final TripRepository tripRepository;
    private final TripExpenseRepository tripExpenseRepository;
    private final ObjectMapper objectMapper;

    public TripService(TripRepository tripRepository, TripExpenseRepository tripExpenseRepository, ObjectMapper objectMapper) {
        this.tripRepository = tripRepository;
        this.tripExpenseRepository = tripExpenseRepository;
        this.objectMapper = objectMapper;
    }

    public List<TripDto> getTrips(String userId) {
        List<TripEntity> trips = tripRepository.findUserTrips(userId);
        List<TripDto> dtos = new ArrayList<>();
        for (TripEntity entity : trips) {
            dtos.add(toTripDto(entity));
        }
        return dtos;
    }

    public TripDto getTripById(String id) {
        TripEntity entity = tripRepository.findById(id).orElse(null);
        return entity != null ? toTripDto(entity) : null;
    }

    @Transactional
    public TripDto createOrUpdateTrip(TripDto dto) {
        TripEntity entity;
        if (dto.getId() != null && tripRepository.existsById(dto.getId())) {
            entity = tripRepository.findById(dto.getId()).get();
        } else {
            entity = new TripEntity();
            entity.setId(dto.getId() != null && !dto.getId().isEmpty() ? dto.getId() : UUID.randomUUID().toString());
            entity.setCreatedAt(LocalDateTime.now());
        }

        entity.setName(dto.getName());
        entity.setOwnerId(dto.getOwnerId());
        entity.setStartDate(dto.getStartDate() != null ? LocalDate.parse(dto.getStartDate().substring(0, 10)) : LocalDate.now());
        if (dto.getEndDate() != null && !dto.getEndDate().isEmpty()) {
            entity.setEndDate(LocalDate.parse(dto.getEndDate().substring(0, 10)));
        } else {
            entity.setEndDate(null);
        }
        entity.setBudgetLimit(dto.getBudgetLimit());
        entity.setDescription(dto.getDescription());

        // Update members
        entity.getMembers().clear();
        if (dto.getMembers() != null) {
            for (TripDto.MemberDto m : dto.getMembers()) {
                TripMemberEntity memberEntity = new TripMemberEntity(entity, m.getUserId(), m.getName(), m.getEmail(), m.isOwner());
                entity.getMembers().add(memberEntity);
            }
        }

        TripEntity saved = tripRepository.save(entity);
        return toTripDto(saved);
    }

    @Transactional
    public void deleteTrip(String id) {
        tripRepository.deleteById(id);
    }

    public List<TripExpenseDto> getTripExpenses(String tripId) {
        List<TripExpenseEntity> entities = tripExpenseRepository.findByTripIdOrderByDateDesc(tripId);
        List<TripExpenseDto> dtos = new ArrayList<>();
        for (TripExpenseEntity entity : entities) {
            dtos.add(toExpenseDto(entity));
        }
        return dtos;
    }

    @Transactional
    public TripExpenseDto addExpense(String tripId, TripExpenseDto dto) {
        TripEntity trip = tripRepository.findById(tripId).orElseThrow(() -> new RuntimeException("Trip not found"));
        TripExpenseEntity entity;
        if (dto.getId() != null && tripExpenseRepository.existsById(dto.getId())) {
            entity = tripExpenseRepository.findById(dto.getId()).get();
        } else {
            entity = new TripExpenseEntity();
            entity.setId(dto.getId() != null && !dto.getId().isEmpty() ? dto.getId() : UUID.randomUUID().toString());
        }

        entity.setTrip(trip);
        entity.setTitle(dto.getTitle());
        entity.setAmount(dto.getAmount());
        entity.setCategory(dto.getCategory() != null ? dto.getCategory() : "dining");
        entity.setPayerUserId(dto.getPayerUserId());
        entity.setPayerName(dto.getPayerName());
        entity.setReceiptImageBase64(dto.getReceiptImageBase64());
        try {
            entity.setSplitMembersJson(objectMapper.writeValueAsString(dto.getSplitMembers()));
        } catch (Exception e) {
            entity.setSplitMembersJson("[]");
        }
        entity.setDate(dto.getDate() != null ? LocalDateTime.parse(dto.getDate().substring(0, 19)) : LocalDateTime.now());

        TripExpenseEntity saved = tripExpenseRepository.save(entity);
        return toExpenseDto(saved);
    }

    @Transactional
    public TripExpenseDto updateExpense(String tripId, String expenseId, TripExpenseDto dto) {
        dto.setId(expenseId);
        return addExpense(tripId, dto);
    }

    @Transactional
    public void deleteExpense(String expenseId) {
        tripExpenseRepository.deleteById(expenseId);
    }

    public SplitSummaryDto calculateSplitSummary(String tripId) {
        TripEntity trip = tripRepository.findById(tripId).orElseThrow(() -> new RuntimeException("Trip not found"));
        List<TripExpenseEntity> expenses = tripExpenseRepository.findByTripIdOrderByDateDesc(tripId);

        Map<String, String> userNames = new HashMap<>();
        for (TripMemberEntity m : trip.getMembers()) {
            userNames.put(m.getUserId(), m.getName());
        }

        long totalSpent = 0;
        Map<String, Long> paidByUser = new HashMap<>();
        Map<String, Long> shareByUser = new HashMap<>();

        for (String uId : userNames.keySet()) {
            paidByUser.put(uId, 0L);
            shareByUser.put(uId, 0L);
        }

        for (TripExpenseEntity exp : expenses) {
            totalSpent += exp.getAmount();
            paidByUser.put(exp.getPayerUserId(), paidByUser.getOrDefault(exp.getPayerUserId(), 0L) + exp.getAmount());
            if (!userNames.containsKey(exp.getPayerUserId())) {
                userNames.put(exp.getPayerUserId(), exp.getPayerName());
            }

            List<String> splits = new ArrayList<>();
            try {
                splits = objectMapper.readValue(exp.getSplitMembersJson(), new TypeReference<List<String>>() {});
            } catch (Exception ignored) {}

            if (splits == null || splits.isEmpty()) {
                // If not explicitly set, split equally among all trip members
                splits = new ArrayList<>(userNames.keySet());
            }

            if (!splits.isEmpty()) {
                long perPerson = exp.getAmount() / splits.size();
                for (String uId : splits) {
                    shareByUser.put(uId, shareByUser.getOrDefault(uId, 0L) + perPerson);
                }
            }
        }

        // Net balance: positive = gets back, negative = owes
        Map<String, Long> netBalance = new HashMap<>();
        for (String uId : userNames.keySet()) {
            long net = paidByUser.getOrDefault(uId, 0L) - shareByUser.getOrDefault(uId, 0L);
            netBalance.put(uId, net);
        }

        // Simplify debts algorithm (greedy approach)
        List<SplitSummaryDto.DebtDto> debts = simplifyDebts(netBalance, userNames);

        SplitSummaryDto summary = new SplitSummaryDto();
        summary.setTotalSpent(totalSpent);
        summary.setPaidByUser(paidByUser);
        summary.setShareByUser(shareByUser);
        summary.setNetBalanceByUser(netBalance);
        summary.setSettlementDebts(debts);

        return summary;
    }

    private List<SplitSummaryDto.DebtDto> simplifyDebts(Map<String, Long> netBalance, Map<String, String> userNames) {
        List<SplitSummaryDto.DebtDto> result = new ArrayList<>();

        // Priority queues for debtors (negative balance) and creditors (positive balance)
        List<Map.Entry<String, Long>> debtors = new ArrayList<>();
        List<Map.Entry<String, Long>> creditors = new ArrayList<>();

        for (Map.Entry<String, Long> entry : netBalance.entrySet()) {
            if (entry.getValue() < 0) {
                debtors.add(new AbstractMap.SimpleEntry<>(entry.getKey(), -entry.getValue())); // store positive amount owed
            } else if (entry.getValue() > 0) {
                creditors.add(new AbstractMap.SimpleEntry<>(entry.getKey(), entry.getValue()));
            }
        }

        int dIdx = 0;
        int cIdx = 0;

        while (dIdx < debtors.size() && cIdx < creditors.size()) {
            Map.Entry<String, Long> debtor = debtors.get(dIdx);
            Map.Entry<String, Long> creditor = creditors.get(cIdx);

            long settleAmount = Math.min(debtor.getValue(), creditor.getValue());
            if (settleAmount > 0) {
                result.add(new SplitSummaryDto.DebtDto(
                        debtor.getKey(),
                        userNames.getOrDefault(debtor.getKey(), debtor.getKey()),
                        creditor.getKey(),
                        userNames.getOrDefault(creditor.getKey(), creditor.getKey()),
                        settleAmount
                ));
            }

            debtor.setValue(debtor.getValue() - settleAmount);
            creditor.setValue(creditor.getValue() - settleAmount);

            if (debtor.getValue() == 0) dIdx++;
            if (creditor.getValue() == 0) cIdx++;
        }

        return result;
    }

    private TripDto toTripDto(TripEntity entity) {
        TripDto dto = new TripDto();
        dto.setId(entity.getId());
        dto.setName(entity.getName());
        dto.setOwnerId(entity.getOwnerId());
        dto.setStartDate(entity.getStartDate().toString());
        dto.setEndDate(entity.getEndDate() != null ? entity.getEndDate().toString() : null);
        dto.setBudgetLimit(entity.getBudgetLimit());
        dto.setDescription(entity.getDescription());
        dto.setCreatedAt(entity.getCreatedAt().toString());

        List<TripDto.MemberDto> memberDtos = new ArrayList<>();
        for (TripMemberEntity m : entity.getMembers()) {
            memberDtos.add(new TripDto.MemberDto(m.getUserId(), m.getName(), m.getEmail(), m.isOwner()));
        }
        dto.setMembers(memberDtos);
        return dto;
    }

    private TripExpenseDto toExpenseDto(TripExpenseEntity entity) {
        TripExpenseDto dto = new TripExpenseDto();
        dto.setId(entity.getId());
        dto.setTripId(entity.getTrip().getId());
        dto.setTitle(entity.getTitle());
        dto.setAmount(entity.getAmount());
        dto.setCategory(entity.getCategory() != null ? entity.getCategory() : "dining");
        dto.setPayerUserId(entity.getPayerUserId());
        dto.setPayerName(entity.getPayerName());
        dto.setReceiptImageBase64(entity.getReceiptImageBase64());
        try {
            dto.setSplitMembers(objectMapper.readValue(entity.getSplitMembersJson(), new TypeReference<List<String>>() {}));
        } catch (Exception e) {
            dto.setSplitMembers(new ArrayList<>());
        }
        dto.setDate(entity.getDate().toString());
        return dto;
    }
}
