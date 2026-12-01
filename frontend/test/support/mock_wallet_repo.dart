import 'package:budget_buddy/domain/entities/wallet.dart';
import 'package:budget_buddy/domain/repos/wallet_repo.dart';

class MockWalletRepo implements WalletRepo {
  final List<Wallet> _wallets = [
    const Wallet(
      id: 1,
      userId: 1,
      name: 'Ví tiền mặt',
      walletType: 'CASH',
      provider: 'MANUAL',
      balance: 1500000,
      defaultWallet: true,
    ),
    Wallet(
      id: 2,
      userId: 1,
      name: 'Ví MoMo',
      walletType: 'E_WALLET',
      provider: 'MOMO',
      balance: 2300000,
      linked: true,
      maskedAccount: '**** 8842',
      lastSyncedAt: DateTime.now(),
    ),
    Wallet(
      id: 3,
      userId: 1,
      name: 'Techcombank',
      walletType: 'BANK',
      provider: 'TECHCOMBANK',
      balance: 8500000,
      linked: true,
      maskedAccount: '**** 8912',
      lastSyncedAt: DateTime.now(),
    ),
  ];
  int _nextId = 4;

  @override
  Future<List<Wallet>> getWallets(int userId) async {
    return List.unmodifiable(_wallets);
  }

  @override
  Future<Wallet> createWallet(Wallet wallet) async {
    final created = wallet.copyWith(
      id: _nextId++,
      lastSyncedAt: wallet.linked ? DateTime.now() : null,
    );
    if (created.defaultWallet) {
      for (int i = 0; i < _wallets.length; i++) {
        _wallets[i] = _wallets[i].copyWith(defaultWallet: false);
      }
    }
    _wallets.add(created);
    return created;
  }

  @override
  Future<Wallet> updateWallet(Wallet wallet) async {
    final idx = _wallets.indexWhere((w) => w.id == wallet.id);
    if (idx < 0) throw Exception('Wallet not found');
    if (wallet.defaultWallet) {
      for (int i = 0; i < _wallets.length; i++) {
        _wallets[i] = _wallets[i].copyWith(defaultWallet: false);
      }
    }
    _wallets[idx] = wallet;
    return wallet;
  }

  @override
  Future<Wallet> syncWallet(int userId, int walletId) async {
    final idx = _wallets.indexWhere((w) => w.id == walletId);
    if (idx < 0) throw Exception('Wallet not found');
    final synced = _wallets[idx].copyWith(
      linked: true,
      lastSyncedAt: DateTime.now(),
    );
    _wallets[idx] = synced;
    return synced;
  }

  @override
  Future<void> deleteWallet(int userId, int walletId) async {
    _wallets.removeWhere((w) => w.id == walletId);
  }

  @override
  Future<void> transfer({
    required int userId,
    required int fromWalletId,
    required int toWalletId,
    required int amount,
    String? idempotencyKey,
  }) async {
    final fromIdx = _wallets.indexWhere((w) => w.id == fromWalletId);
    final toIdx = _wallets.indexWhere((w) => w.id == toWalletId);
    if (fromIdx < 0 || toIdx < 0) throw Exception('Wallet not found');
    _wallets[fromIdx] = _wallets[fromIdx].copyWith(
      balance: _wallets[fromIdx].balance - amount,
    );
    _wallets[toIdx] = _wallets[toIdx].copyWith(
      balance: _wallets[toIdx].balance + amount,
    );
  }
}

