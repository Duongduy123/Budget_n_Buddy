package com.budgetbuddy.repository;

import com.budgetbuddy.entity.PushSubscriptionEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;

@Repository
public interface PushSubscriptionRepository extends JpaRepository<PushSubscriptionEntity, Integer> {

    Optional<PushSubscriptionEntity> findByFcmToken(String fcmToken);

    List<PushSubscriptionEntity> findByUserId(Integer userId);

    List<PushSubscriptionEntity> findByUserIdAndDeviceType(Integer userId, String deviceType);

    Optional<PushSubscriptionEntity> findByIdAndUserId(Integer id, Integer userId);

    Optional<PushSubscriptionEntity> findByFcmTokenAndUserId(String fcmToken, Integer userId);

    @Modifying(clearAutomatically = true, flushAutomatically = true)
    void deleteByFcmToken(String fcmToken);

    @Modifying(clearAutomatically = true, flushAutomatically = true)
    void deleteByFcmTokenAndUserId(String fcmToken, Integer userId);

    // Compatibility aliases for existing callers
    @Query("SELECT s FROM PushSubscriptionEntity s WHERE s.fcmToken = :endpoint")
    Optional<PushSubscriptionEntity> findByEndpoint(@Param("endpoint") String endpoint);

    @Modifying(clearAutomatically = true, flushAutomatically = true)
    @Query("DELETE FROM PushSubscriptionEntity s WHERE s.fcmToken = :endpoint")
    void deleteByEndpoint(@Param("endpoint") String endpoint);

    @Modifying(clearAutomatically = true, flushAutomatically = true)
    @Query("DELETE FROM PushSubscriptionEntity s WHERE s.fcmToken = :endpoint AND s.userId = :userId")
    void deleteByEndpointAndUserId(@Param("endpoint") String endpoint, @Param("userId") Integer userId);
}
