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
  int get totalBalance => _wallets
      .where((wallet) => wallet.currency == 'VND')
      .fold(0, (sum, w) => sum + w.balance);

  Wallet? findById(int? id) {
    if (id == null) return null;
    for (final w in _wallets) {
      if (w.id == id) return w;
    }
    return null;
  }

  int? _userId;
  int _generation = 0;
  void clear() {
    ++_generation;
    _userId = null;
    _wallets = [];
    _error = null;
    _isLoading = false;
    notifyListeners();
  }

  Future<void> loadWallets(int userId) async {
    if (_userId != userId) clear();
    _userId = userId;
    final generation = ++_generation;
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final wallets = await _repo.getWallets(userId);
      if (generation != _generation) return;
      _wallets = wallets;
    } catch (e) {
      if (generation != _generation) return;
      _error = 'Không thể tải danh sách ví';
    }
    if (generation != _generation) return;
    _isLoading = false;
    notifyListeners();
  }

  Future<bool> createWallet(Wallet wallet) async {
    final generation = _generation;
    try {
      await _repo.createWallet(wallet);
      if (generation != _generation) return false;
      await loadWallets(wallet.userId);
      if (_userId != wallet.userId) return false;
      return true;
    } catch (e) {
      if (generation != _generation) return false;
      _error = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateWallet(Wallet wallet) async {
    final generation = _generation;
    try {
      await _repo.updateWallet(wallet);
      if (generation != _generation) return false;
      await loadWallets(wallet.userId);
      if (_userId != wallet.userId) return false;
      return true;
    } catch (e) {
      if (generation != _generation) return false;
      _error = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<bool> syncWallet(int userId, int walletId) async {
    final generation = _generation;
    try {
      await _repo.syncWallet(userId, walletId);
      if (generation != _generation) return false;
      await loadWallets(userId);
      if (_userId != userId) return false;
      return true;
    } catch (e) {
      if (generation != _generation) return false;
      _error = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteWallet(int userId, int walletId) async {
    final generation = _generation;
    try {
      await _repo.deleteWallet(userId, walletId);
      if (generation != _generation) return false;
      await loadWallets(userId);
      if (_userId != userId) return false;
      return true;
    } catch (e) {
      if (generation != _generation) return false;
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
    final generation = _generation;
    try {
      await _repo.transfer(
        userId: userId,
        fromWalletId: fromWalletId,
        toWalletId: toWalletId,
        amount: amount,
      );
      if (generation != _generation) return false;
      await loadWallets(userId);
      if (_userId != userId) return false;
      return true;
    } catch (e) {
      if (generation != _generation) return false;
      _error = e.toString();
      notifyListeners();
      return false;
    }
  }
}
