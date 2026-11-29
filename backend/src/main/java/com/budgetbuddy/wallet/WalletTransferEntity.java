package com.budgetbuddy.wallet;

import jakarta.persistence.*;

@Entity
@Table(name = "wallet_transfers")
public class WalletTransferEntity {
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Integer id;
    @Column(name = "user_id", nullable = false) private Integer userId;
    @Column(name = "request_key", nullable = false) private String requestKey;
    @Column(name = "from_wallet_id", nullable = false) private Integer fromWalletId;
    @Column(name = "to_wallet_id", nullable = false) private Integer toWalletId;
    @Column(nullable = false) private Long amount;

    protected WalletTransferEntity() {}
    public WalletTransferEntity(Integer userId, String requestKey, Integer from, Integer to, Long amount) {
        this.userId = userId;
        this.requestKey = requestKey;
        this.fromWalletId = from;
        this.toWalletId = to;
        this.amount = amount;
    }
    public boolean matches(Integer from, Integer to, Long amount) {
        return fromWalletId.equals(from) && toWalletId.equals(to) && this.amount.equals(amount);
    }
}
