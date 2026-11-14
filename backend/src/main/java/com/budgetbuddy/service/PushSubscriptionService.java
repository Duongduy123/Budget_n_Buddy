package com.budgetbuddy.service;

import com.budgetbuddy.dto.PushSubscriptionDto;
import com.budgetbuddy.dto.RegisterPushSubscriptionRequest;
import com.budgetbuddy.entity.PushSubscriptionEntity;
import com.budgetbuddy.repository.PushSubscriptionRepository;
import jakarta.persistence.EntityManager;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.NoSuchElementException;
import java.util.Optional;
import java.util.Set;

@Service
@Transactional
public class PushSubscriptionService {

    private static final Set<String> ALLOWED_DEVICE_TYPES = Set.of("WEB", "ANDROID", "IOS");

    private final PushSubscriptionRepository pushSubscriptionRepository;
    private final EntityManager entityManager;

    public PushSubscriptionService(PushSubscriptionRepository pushSubscriptionRepository) {
        this(pushSubscriptionRepository, null);
    }

    @Autowired
    public PushSubscriptionService(
            PushSubscriptionRepository pushSubscriptionRepository,
            @Autowired(required = false) EntityManager entityManager) {
        this.pushSubscriptionRepository = pushSubscriptionRepository;
        this.entityManager = entityManager;
    }

    /**
     * Registers or updates an FCM device subscription for the given user.
     * Rejects cross-user duplicate registration with 409 Conflict.
     * Allows same-user re-registration to update metadata idempotently.
     */
    public PushSubscriptionDto registerSubscription(Integer userId, RegisterPushSubscriptionRequest request) {
        if (userId == null) {
            throw new IllegalArgumentException("User ID must not be null");
        }
        if (request == null) {
            throw new IllegalArgumentException("Registration request must not be null");
        }

        String token = request.resolveToken();
        if (token == null || token.isBlank()) {
            throw new IllegalArgumentException("Device token must not be blank");
        }

        String deviceType = "WEB";
        if (request.getDeviceType() != null && !request.getDeviceType().isBlank()) {
            deviceType = request.getDeviceType().trim().toUpperCase();
            if (!ALLOWED_DEVICE_TYPES.contains(deviceType)) {
                throw new IllegalArgumentException("Invalid device type: " + deviceType + ". Allowed: " + ALLOWED_DEVICE_TYPES);
            }
        }

        Optional<PushSubscriptionEntity> existingOpt = pushSubscriptionRepository.findByFcmToken(token);

        PushSubscriptionEntity entity;
        if (existingOpt.isPresent()) {
            entity = existingOpt.get();
            // Ownership protection: reject cross-user takeover
            if (!entity.getUserId().equals(userId)) {
                throw new IllegalStateException("Device token is already registered by another user");
            }
            // Same-user update: update deviceType and userAgent
            entity.setDeviceType(deviceType);
            entity.setUserAgent(request.getUserAgent());
        } else {
            entity = new PushSubscriptionEntity(
                    userId,
                    token,
                    deviceType,
                    request.getUserAgent()
            );
        }

        PushSubscriptionEntity saved = pushSubscriptionRepository.saveAndFlush(entity);
        if (entityManager != null) {
            entityManager.refresh(saved);
        }
        return PushSubscriptionDto.fromEntity(saved);
    }

    @Transactional(readOnly = true)
    public List<PushSubscriptionDto> listSubscriptionsForUser(Integer userId) {
        if (userId == null) {
            throw new IllegalArgumentException("User ID must not be null");
        }
        return pushSubscriptionRepository.findByUserId(userId)
                .stream()
                .map(PushSubscriptionDto::fromEntity)
                .toList();
    }

    public void deleteSubscriptionByToken(Integer userId, String token) {
        if (userId == null) {
            throw new IllegalArgumentException("User ID must not be null");
        }
        if (token == null || token.isBlank()) {
            throw new IllegalArgumentException("Token must not be blank");
        }

        PushSubscriptionEntity entity = pushSubscriptionRepository.findByFcmToken(token.trim())
                .orElseThrow(() -> new NoSuchElementException("Subscription not found for device token"));

        if (!entity.getUserId().equals(userId)) {
            throw new SecurityException("User " + userId + " is not authorized to delete subscription owned by user " + entity.getUserId());
        }

        pushSubscriptionRepository.delete(entity);
    }

    @Transactional
    public boolean revokeSubscriptionByToken(Integer userId, String token) {
        if (userId == null || token == null || token.isBlank()) {
            return false;
        }
        Optional<PushSubscriptionEntity> opt = pushSubscriptionRepository.findByFcmToken(token.trim());
        if (opt.isPresent()) {
            PushSubscriptionEntity entity = opt.get();
            if (entity.getUserId().equals(userId)) {
                pushSubscriptionRepository.delete(entity);
                return true;
            }
        }
        return false;
    }

    public void deleteSubscriptionByEndpoint(Integer userId, String endpoint) {
        deleteSubscriptionByToken(userId, endpoint);
    }

    public void deleteSubscriptionById(Integer userId, Integer subscriptionId) {
        if (userId == null) {
            throw new IllegalArgumentException("User ID must not be null");
        }
        if (subscriptionId == null) {
            throw new IllegalArgumentException("Subscription ID must not be null");
        }

        PushSubscriptionEntity entity = pushSubscriptionRepository.findById(subscriptionId)
                .orElseThrow(() -> new NoSuchElementException("Subscription not found with ID: " + subscriptionId));

        if (!entity.getUserId().equals(userId)) {
            throw new SecurityException("User " + userId + " is not authorized to delete subscription owned by user " + entity.getUserId());
        }

        pushSubscriptionRepository.delete(entity);
    }
}
