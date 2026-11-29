import '../../core/utils/vnd_amount.dart';

class Wallet {
  final int? id;
  final int userId;
  final String name;
  final String walletType; // CASH, BANK, E_WALLET, CREDIT_CARD
  final String? provider;
  final int balance;
  final String currency;
  final bool linked;
  final String? maskedAccount;
  final bool defaultWallet;
  final DateTime? lastSyncedAt;

  const Wallet({
    this.id,
    required this.userId,
    required this.name,
    this.walletType = 'CASH',
    this.provider,
    this.balance = 0,
    this.currency = 'VND',
    this.linked = false,
    this.maskedAccount,
    this.defaultWallet = false,
    this.lastSyncedAt,
  });

  Wallet copyWith({
    int? id,
    int? userId,
    String? name,
    String? walletType,
    String? provider,
    int? balance,
    String? currency,
    bool? linked,
    String? maskedAccount,
    bool? defaultWallet,
    DateTime? lastSyncedAt,
  }) {
    return Wallet(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      name: name ?? this.name,
      walletType: walletType ?? this.walletType,
      provider: provider ?? this.provider,
      balance: balance ?? this.balance,
      currency: currency ?? this.currency,
      linked: linked ?? this.linked,
      maskedAccount: maskedAccount ?? this.maskedAccount,
      defaultWallet: defaultWallet ?? this.defaultWallet,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
    );
  }

  factory Wallet.fromJson(Map<String, dynamic> json) {
    return Wallet(
      id: (json['id'] as num?)?.toInt(),
      userId: json['userId'] as int,
      name: json['name']?.toString() ?? 'Ví',
      walletType: json['walletType']?.toString() ?? 'CASH',
      provider: json['provider']?.toString(),
      balance: (json['balance'] == null ? null : readVnd(json['balance'])) ?? 0,
      currency: json['currency']?.toString() ?? 'VND',
      linked: json['linked'] == true,
      maskedAccount: json['maskedAccount']?.toString(),
      defaultWallet: json['defaultWallet'] == true,
      lastSyncedAt: json['lastSyncedAt'] != null
          ? DateTime.tryParse(json['lastSyncedAt'].toString())
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      'userId': userId,
      'name': name,
      'walletType': walletType,
      if (provider != null) 'provider': provider,
      'balance': balance,
      'currency': currency,
      'linked': linked,
      if (maskedAccount != null) 'maskedAccount': maskedAccount,
      'defaultWallet': defaultWallet,
    };
  }
}
