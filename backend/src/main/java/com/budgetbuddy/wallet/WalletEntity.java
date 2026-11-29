package com.budgetbuddy.wallet;

import jakarta.persistence.*;
import java.time.LocalDateTime;

@Entity
@org.hibernate.annotations.SQLRestriction("archived_at IS NULL")
@Table(name = "wallets")
public class WalletEntity {
    @Column(name = "archived_at")
    private LocalDateTime archivedAt;
    public void archive() { archivedAt = LocalDateTime.now(java.time.ZoneOffset.UTC); }

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Integer id;

    @Column(name = "user_id", nullable = false)
    private Integer userId;

    @Column(name = "name", nullable = false, length = 100)
    private String name;

    @Column(name = "wallet_type", nullable = false, length = 32)
    private String walletType = "CASH";

    @Column(name = "provider", length = 64)
    private String provider;

    @Column(name = "balance", nullable = false)
    private Long balance = 0L;

    @Column(name = "currency", nullable = false, length = 16)
    private String currency = "VND";

    @Column(name = "is_linked", nullable = false)
    private boolean isLinked = false;

    @Column(name = "masked_account", length = 64)
    private String maskedAccount;

    @Column(name = "is_default", nullable = false)
    private boolean isDefault = false;

    @Column(name = "last_synced_at")
    private LocalDateTime lastSyncedAt;

    @Column(name = "created_at", insertable = false, updatable = false)
    private LocalDateTime createdAt;

    @Column(name = "updated_at", insertable = false, updatable = false)
    private LocalDateTime updatedAt;

    public WalletEntity() {}

    public WalletEntity(Integer userId, String name, String walletType, String provider,
                        Long balance, String currency, boolean isLinked, String maskedAccount, boolean isDefault) {
        this.userId = userId;
        this.name = name;
        this.walletType = walletType != null ? walletType : "CASH";
        this.provider = provider;
        this.balance = balance != null ? balance : 0L;
        this.currency = currency != null ? currency : "VND";
        this.isLinked = isLinked;
        this.maskedAccount = maskedAccount;
        this.isDefault = isDefault;
    }

    public Integer getId() { return id; }
    public void setId(Integer id) { this.id = id; }

    public Integer getUserId() { return userId; }
    public void setUserId(Integer userId) { this.userId = userId; }

    public String getName() { return name; }
    public void setName(String name) { this.name = name; }

    public String getWalletType() { return walletType; }
    public void setWalletType(String walletType) { this.walletType = walletType; }

    public String getProvider() { return provider; }
    public void setProvider(String provider) { this.provider = provider; }

    public Long getBalance() { return balance; }
    public void setBalance(Long balance) { this.balance = balance; }

    public String getCurrency() { return currency; }
    public void setCurrency(String currency) { this.currency = currency; }

    public boolean isLinked() { return isLinked; }
    public void setLinked(boolean linked) { isLinked = linked; }

    public String getMaskedAccount() { return maskedAccount; }
    public void setMaskedAccount(String maskedAccount) { this.maskedAccount = maskedAccount; }

    public boolean isDefault() { return isDefault; }
    public void setDefault(boolean aDefault) { isDefault = aDefault; }

    public LocalDateTime getLastSyncedAt() { return lastSyncedAt; }
    public void setLastSyncedAt(LocalDateTime lastSyncedAt) { this.lastSyncedAt = lastSyncedAt; }

    public LocalDateTime getCreatedAt() { return createdAt; }
    public void setCreatedAt(LocalDateTime createdAt) { this.createdAt = createdAt; }

    public LocalDateTime getUpdatedAt() { return updatedAt; }
    public void setUpdatedAt(LocalDateTime updatedAt) { this.updatedAt = updatedAt; }

    @Override
    public String toString() {
        return "WalletEntity{id=" + id + ", userId=" + userId + ", name='" + name + '\'' +
                ", walletType='" + walletType + "', provider='" + provider + "', balance=" + balance + '}';
    }
}

