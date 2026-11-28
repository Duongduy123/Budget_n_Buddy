import 'package:flutter/foundation.dart';

import '../../../../domain/entities/wallet.dart';
import '../../../../domain/repos/wallet_repo.dart';

class WalletController extends ChangeNotifier {
  final WalletRepo _repo;

  WalletController(this._repo);

  List<Wallet> _wallets = [];
  bool _isLoading = false;
  String? _error;

  List<Wallet> get wallets => List.unmodifiable(_wallets);
  bool get isLoading => _isLoading;
  String? get error => _error;
  int get totalBalance => _wallets.fold(0, (sum, w) => sum + w.balance);

  Wallet? findById(int? id) {
    if (id == null) return null;
    for (final w in _wallets) {
      if (w.id == id) return w;
    }
    return null;
  }

  Future<void> loadWallets(int userId) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      _wallets = await _repo.getWallets(userId);
    } catch (e) {
      _error = 'Không thể tải danh sách ví: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> createWallet(Wallet wallet) async {
    try {
      await _repo.createWallet(wallet);
      await loadWallets(wallet.userId);
      return true;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateWallet(Wallet wallet) async {
    try {
      await _repo.updateWallet(wallet);
      await loadWallets(wallet.userId);
      return true;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<bool> syncWallet(int userId, int walletId) async {
    try {
      await _repo.syncWallet(userId, walletId);
      await loadWallets(userId);
      return true;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteWallet(int userId, int walletId) async {
    try {
      await _repo.deleteWallet(userId, walletId);
      await loadWallets(userId);
      return true;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<bool> transfer({
    required int userId,
    required int fromWalletId,
    required int toWalletId,
    required int amount,
  }) async {
    try {
      await _repo.transfer(
        userId: userId,
        fromWalletId: fromWalletId,
        toWalletId: toWalletId,
        amount: amount,
      );
      await loadWallets(userId);
      return true;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return false;
    }
  }
}
