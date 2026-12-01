import 'package:flutter/foundation.dart';

import '../../../../core/utils/api_fields.dart';
import '../../../../domain/entities/wallet.dart';
import '../../../../domain/repos/wallet_repo.dart';

class WalletController extends ChangeNotifier {
  final WalletRepo _repo;

  WalletController(this._repo);

  List<Wallet> _wallets = [];
  bool _isLoading = false;
  String? _error;

  /// Account the current list belongs to.
  int? _currentUserId;

  /// Logout barrier. [clear] closes the controller: no load and no mutation
  /// is started until the app re-opens it with [activate] for a signed-in
  /// account. (Epoch checks only discard results; this refuses new work.)
  bool _closed = false;
  bool get isClosed => _closed;

  /// Re-opens the controller for an authenticated account (no notification).
  void activate() => _closed = false;

  /// A create/transfer answered with an unusable 2xx: the server may have
  /// applied it. Repeating such a write is refused until a successful reload.
  bool _writeOutcomeUnknown = false;
  int _unknownBarrier = 0; // only a read started after this ticket may clear it

  /// Account generation: bumped by [clear]; work started under an older
  /// generation never touches state.
  int _epoch = 0;

  /// Latest-read-wins sequence for [loadWallets].
  int _readSeq = 0;

  List<Wallet> get wallets => List.unmodifiable(_wallets);
  bool get isLoading => _isLoading;
  String? get error => _error;
  int? get currentUserId => _currentUserId;
  int get totalBalance => _wallets.fold(0, (sum, w) => sum + w.balance);

  Wallet? findById(int? id) {
    if (id == null) return null;
    for (final w in _wallets) {
      if (w.id == id) return w;
    }
    return null;
  }

  /// Wipes everything on logout / account switch and invalidates all pending
  /// reads and writes started for the previous account.
  void clear() {
    _closed = true;
    _epoch++;
    _readSeq++;
    _currentUserId = null;
    _wallets = [];
    _isLoading = false;
    _error = null;
    _writeOutcomeUnknown = false;
    notifyListeners();
  }

  Future<void> loadWallets(int userId) async {
    if (_closed) return;
    if (_currentUserId != userId) {
      // Account switch: the previous account's wallets disappear immediately.
      _wallets = [];
    }
    _currentUserId = userId;
    final epoch = _epoch;
    final seq = ++_readSeq;
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final fetched = await _repo.getWallets(userId);
      if (epoch != _epoch || seq != _readSeq) return; // stale
      _wallets = fetched;
      if (seq > _unknownBarrier) _writeOutcomeUnknown = false;
    } catch (e) {
      if (epoch != _epoch || seq != _readSeq) return;
      _error = 'Không thể tải danh sách ví: $e';
    }
    _isLoading = false;
    notifyListeners();
  }

  /// Runs a write, then reloads. A write that completes after the account
  /// changed is reported to its caller but never reloads or edits state.
  Future<bool> _write(
    int userId,
    Future<void> Function() action, {
    bool repeatSensitive = false,
  }) async {
    if (_closed) return false; // no new writes during/after logout
    if (repeatSensitive && _writeOutcomeUnknown) {
      _error =
          'Kết quả thao tác trước chưa xác định. Số dư sau khi tải lại không chứng minh thao tác đã hay chưa được thực hiện; hãy kiểm tra kỹ trước khi thực hiện lại.';
      notifyListeners();
      return false;
    }
    final epoch = _epoch;
    try {
      await action();
      if (epoch != _epoch) return true;
      await loadWallets(userId);
      return true;
    } catch (e) {
      if (epoch != _epoch) return false;
      if (repeatSensitive && e is ApiDataException && e.writeOutcomeUnknown) {
        _writeOutcomeUnknown = true;
        _unknownBarrier = _readSeq;
      }
      _error = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<bool> createWallet(Wallet wallet) =>
      _write(wallet.userId, () => _repo.createWallet(wallet), repeatSensitive: true);

  Future<bool> updateWallet(Wallet wallet) =>
      _write(wallet.userId, () => _repo.updateWallet(wallet));

  Future<bool> syncWallet(int userId, int walletId) =>
      _write(userId, () => _repo.syncWallet(userId, walletId));

  Future<bool> deleteWallet(int userId, int walletId) =>
      _write(userId, () => _repo.deleteWallet(userId, walletId));

  Future<bool> transfer({
    required int userId,
    required int fromWalletId,
    required int toWalletId,
    required int amount,
  }) => _write(
    userId,
    () => _repo.transfer(
      userId: userId,
      fromWalletId: fromWalletId,
      toWalletId: toWalletId,
      amount: amount,
    ),
    repeatSensitive: true,
  );
}
