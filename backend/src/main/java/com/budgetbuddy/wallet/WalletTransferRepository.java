package com.budgetbuddy.wallet;

import org.springframework.data.jpa.repository.JpaRepository;
import java.util.Optional;

public interface WalletTransferRepository extends JpaRepository<WalletTransferEntity, Integer> {
    Optional<WalletTransferEntity> findByUserIdAndRequestKey(Integer userId, String requestKey);
}
