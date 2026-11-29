package com.budgetbuddy.wallet.dto;

public class UpdateWalletRequest {
    private String name;
    private String walletType;
    private String provider;
    private Long balance;
    private String currency;
    private Boolean linked;
    private String maskedAccount;
    private Boolean defaultWallet;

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

    public Boolean getLinked() { return linked; }
    public void setLinked(Boolean linked) { this.linked = linked; }

    public String getMaskedAccount() { return maskedAccount; }
    public void setMaskedAccount(String maskedAccount) { this.maskedAccount = maskedAccount; }

    public Boolean getDefaultWallet() { return defaultWallet; }
    public void setDefaultWallet(Boolean defaultWallet) { this.defaultWallet = defaultWallet; }
}

