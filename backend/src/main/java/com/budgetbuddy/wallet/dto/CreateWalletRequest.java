package com.budgetbuddy.wallet.dto;

import jakarta.validation.constraints.NotBlank;

public class CreateWalletRequest {

    @NotBlank(message = "Wallet name is required")
    private String name;

    private String walletType = "CASH";
    private String provider;
    private Long balance = 0L;
    private String currency = "VND";
    private boolean linked = false;
    private String maskedAccount;
    private boolean defaultWallet = false;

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
}

