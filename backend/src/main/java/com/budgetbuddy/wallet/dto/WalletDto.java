package com.budgetbuddy.wallet.dto;

import com.budgetbuddy.wallet.WalletEntity;
import java.time.LocalDateTime;

public class WalletDto {
    private Integer id;
    private Integer userId;
    private String name;
    private String walletType;
    private String provider;
    private Long balance;
    private String currency;
    private boolean linked;
    private String maskedAccount;
    private boolean defaultWallet;
    private LocalDateTime lastSyncedAt;

    public WalletDto() {}

    public WalletDto(Integer id, Integer userId, String name, String walletType, String provider,
                     Long balance, String currency, boolean linked, String maskedAccount,
                     boolean defaultWallet, LocalDateTime lastSyncedAt) {
        this.id = id;
        this.userId = userId;
        this.name = name;
        this.walletType = walletType;
        this.provider = provider;
        this.balance = balance;
        this.currency = currency;
        this.linked = linked;
        this.maskedAccount = maskedAccount;
        this.defaultWallet = defaultWallet;
        this.lastSyncedAt = lastSyncedAt;
    }

    public static WalletDto fromEntity(WalletEntity e) {
        return new WalletDto(
                e.getId(),
                e.getUserId(),
                e.getName(),
                e.getWalletType(),
                e.getProvider(),
                e.getBalance(),
                e.getCurrency(),
                e.isLinked(),
                e.getMaskedAccount(),
                e.isDefault(),
                e.getLastSyncedAt()
        );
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

    public boolean isLinked() { return linked; }
    public void setLinked(boolean linked) { this.linked = linked; }

    public String getMaskedAccount() { return maskedAccount; }
    public void setMaskedAccount(String maskedAccount) { this.maskedAccount = maskedAccount; }

    public boolean isDefaultWallet() { return defaultWallet; }
    public void setDefaultWallet(boolean defaultWallet) { this.defaultWallet = defaultWallet; }

    public LocalDateTime getLastSyncedAt() { return lastSyncedAt; }
    public void setLastSyncedAt(LocalDateTime lastSyncedAt) { this.lastSyncedAt = lastSyncedAt; }
}

