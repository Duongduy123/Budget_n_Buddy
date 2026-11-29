package com.budgetbuddy.wallet;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import jakarta.persistence.LockModeType;

import java.util.List;
import java.util.Optional;

@Repository
public interface WalletRepository extends JpaRepository<WalletEntity, Integer> {
    List<WalletEntity> findByUserIdOrderByIsDefaultDescIdAsc(Integer userId);
    Optional<WalletEntity> findByIdAndUserId(Integer id, Integer userId);
    Optional<WalletEntity> findFirstByUserIdAndIsDefaultTrue(Integer userId);
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("SELECT w FROM WalletEntity w WHERE w.id = :id AND w.userId = :userId")
    Optional<WalletEntity> findLockedByIdAndUserId(@Param("id") Integer id, @Param("userId") Integer userId);

    long countByUserId(Integer userId);
}

