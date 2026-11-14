package com.budgetbuddy.service;

import com.budgetbuddy.dto.NotificationDto;
import com.budgetbuddy.entity.NotificationEntity;
import com.budgetbuddy.repository.NotificationRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.List;
import java.util.NoSuchElementException;

@Service
@Transactional(readOnly = true)
public class NotificationService {

    private final NotificationRepository notificationRepository;

    public NotificationService(NotificationRepository notificationRepository) {
        this.notificationRepository = notificationRepository;
    }

    /**
     * Retrieves all notifications for the given user, ordered deterministically by
     * createdAt DESC, id DESC.
     */
    public List<NotificationDto> listNotificationsForUser(Integer userId) {
        if (userId == null) {
            throw new IllegalArgumentException("User ID must not be null");
        }
        return notificationRepository.findByUserIdOrderByCreatedAtDescIdDesc(userId)
                .stream()
                .map(NotificationDto::fromEntity)
                .toList();
    }

    /**
     * Counts unread notifications (read_at IS NULL) for the given user.
     */
    public long getUnreadCount(Integer userId) {
        if (userId == null) {
            throw new IllegalArgumentException("User ID must not be null");
        }
        return notificationRepository.countByUserIdAndReadAtIsNull(userId);
    }

    /**
     * Retrieves a single notification by ID, validating that the requesting user owns it.
     */
    public NotificationDto getNotificationById(Integer notificationId, Integer userId) {
        if (notificationId == null) {
            throw new IllegalArgumentException("Notification ID must not be null");
        }
        if (userId == null) {
            throw new IllegalArgumentException("User ID must not be null");
        }

        NotificationEntity entity = notificationRepository.findById(notificationId)
                .orElseThrow(() -> new NoSuchElementException("Notification not found with id: " + notificationId));

        if (!entity.getUserId().equals(userId)) {
            throw new SecurityException("User " + userId + " is not authorized to access notification " + notificationId);
        }

        return NotificationDto.fromEntity(entity);
    }

    /**
     * Marks an individual notification as read.
     * Idempotent: If already marked as read, leaves the existing readAt timestamp intact.
     * Delivery status ('status') and alert evaluation state remain unmodified.
     */
    @Transactional
    public NotificationDto markAsRead(Integer notificationId, Integer userId) {
        if (notificationId == null) {
            throw new IllegalArgumentException("Notification ID must not be null");
        }
        if (userId == null) {
            throw new IllegalArgumentException("User ID must not be null");
        }

        NotificationEntity entity = notificationRepository.findById(notificationId)
                .orElseThrow(() -> new NoSuchElementException("Notification not found with id: " + notificationId));

        if (!entity.getUserId().equals(userId)) {
            throw new SecurityException("User " + userId + " is not authorized to modify notification " + notificationId);
        }

        if (entity.getReadAt() == null) {
            notificationRepository.markOneAsRead(notificationId, userId, LocalDateTime.now(ZoneOffset.UTC));
            entity = notificationRepository.findById(notificationId).orElseThrow();
        }

        return NotificationDto.fromEntity(entity);
    }

    /**
     * Marks all unread notifications for a user as read in a single batch update.
     */
    @Transactional
    public int markAllAsRead(Integer userId) {
        if (userId == null) {
            throw new IllegalArgumentException("User ID must not be null");
        }
        return notificationRepository.markAllAsRead(userId, LocalDateTime.now(ZoneOffset.UTC));
    }
}

