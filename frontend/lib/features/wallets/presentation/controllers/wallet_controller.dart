import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../core/utils/api_fields.dart';
import '../../../../core/utils/write_outcome.dart';
import '../../../../data/local/transfer_operation_store.dart';
import '../../../../domain/entities/wallet_transfer_operation.dart';
import '../../../../domain/entities/wallet.dart';
import '../../../../domain/repos/wallet_repo.dart';

class WalletController extends ChangeNotifier {
  final WalletRepo _repo;
  final TransferOperationStore _store;

  /// [store] persists the unresolved own-wallet transfer per account (the app
  /// supplies the durable store; tests may use the in-memory default).
  WalletController(this._repo, {TransferOperationStore? store})
    : _store = store ?? InMemoryTransferOperationStore();

  /// The current account's unresolved or conflicting transfer intent, if any.
  WalletTransferOperation? _pending;

  /// Epoch of a transfer dispatch in progress (single-flight per account).
  int? _busyEpoch;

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

  /// A wallet create whose outcome is unknown (timeout, 5xx, unusable 2xx): a
  /// NEW create is refused until the user acknowledges that they inspected the
  /// wallet list. A later GET never decides it.
  final WriteOutcomeGuard _unknownWrite = WriteOutcomeGuard();
  bool get writeOutcomeUnknown => _unknownWrite.isUnknown;

  void acknowledgeUnknownWrite() {
    _unknownWrite.acknowledge();
    _error = null;
    notifyListeners();
  }

  /// Account generation: bumped by [clear]; work started under an older
  /// generation never touches state.
  int _epoch = 0;

  /// Latest-read-wins sequence for [loadWallets].
  int _readSeq = 0;

  List<Wallet> get wallets => List.unmodifiable(_wallets);
  bool get isLoading => _isLoading;
  String? get error => _error;
  int? get currentUserId => _currentUserId;
  WalletTransferOperation? get pendingTransfer => _pending;
  bool get isTransferBusy => _busyEpoch == _epoch;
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
    _unknownWrite.reset();
    _pending = null; // the record stays in the store under its owner
    _busyEpoch = null;
    _restore = _Restore.idle;
    _restoreFuture = null;
    _storageUnreadable = false;
    notifyListeners();
  }

  /// Completes when the wallet read in flight finishes (any outcome).
  Completer<void>? _readDone;

  /// Reads the wallets from the server. The default is ALWAYS a fresh read (it
  /// is also the authoritative reload after writes). Only start-up callers that
  /// merely need the data to exist pass [coalesce]: they join a read already in
  /// flight for the same account instead of sending a duplicate request.
  Future<void> loadWallets(int userId, {bool coalesce = false}) {
    if (coalesce && !_closed && _currentUserId == userId && _isLoading) {
      final running = _readDone;
      if (running != null) return running.future;
    }
    final done = Completer<void>();
    _readDone = done;
    return _loadWallets(userId).whenComplete(() {
      if (!done.isCompleted) done.complete();
    });
  }

  Future<void> _loadWallets(int userId) async {
    if (_closed) return;
    if (_currentUserId != userId) {
      // Account switch: the previous account's wallets, pending transfer and
      // in-flight work disappear immediately (its stored record stays stored).
      _epoch++;
      _wallets = [];
      _pending = null;
      _busyEpoch = null;
      _restore = _Restore.idle;
      _restoreFuture = null;
      _storageUnreadable = false;
    }
    _currentUserId = userId;
    final epoch = _epoch;
    final seq = ++_readSeq;
    _isLoading = true;
    _error = null;
    notifyListeners();
    final restored = _restorePending(userId, epoch);
    try {
      final fetched = await _repo.getWallets(userId);
      if (epoch != _epoch || seq != _readSeq) return; // stale
      _wallets = fetched;
    } catch (e) {
      if (epoch != _epoch || seq != _readSeq) return;
      _error = 'Không thể tải danh sách ví: $e';
    }
    _isLoading = false;
    notifyListeners();
    await restored;
  }

  /// Runs a write, then reloads. A write that completes after the account
  /// changed is reported to its caller but never reloads or edits state.
  Future<bool> _write(
    int userId,
    Future<void> Function() action, {
    bool repeatSensitive = false,
  }) async {
    if (_closed) return false; // no new writes during/after logout
    if (repeatSensitive && _unknownWrite.isUnknown) {
      _error = 'Kết quả thao tác trước chưa xác định. Số dư sau khi tải lại không chứng minh thao tác đã hay chưa được thực hiện; hãy kiểm tra danh sách ví rồi xác nhận trước khi tạo ví mới.';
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
      if (repeatSensitive && !WriteOutcome.isDefinitiveRejection(e)) {
        _unknownWrite.markUnknown();
      }
      _error = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<bool> createWallet(Wallet wallet) => _write(
    wallet.userId,
    () => _repo.createWallet(wallet),
    repeatSensitive: true,
  );

  Future<bool> updateWallet(Wallet wallet) {
    // Balances are backend-owned: a metadata update can never change one, so a
    // changed balance is refused (not sent and not shown as saved).
    final current = findById(wallet.id);
    if (current != null && current.balance != wallet.balance) {
      _error =
          'Không thể chỉnh sửa số dư trực tiếp; số dư do hệ thống quản lý.';
      notifyListeners();
      return Future.value(false);
    }
    return _write(wallet.userId, () => _repo.updateWallet(wallet));
  }

  Future<bool> syncWallet(int userId, int walletId) =>
      _write(userId, () => _repo.syncWallet(userId, walletId));

  Future<bool> deleteWallet(int userId, int walletId) =>
      _write(userId, () => _repo.deleteWallet(userId, walletId));

  // ---------------------------------------------------------------- transfers

  static const String _pendingMsg =
      'Có một lần chuyển tiền chưa xác định. Hãy xác nhận lại lần đó (không tạo lần chuyển mới) trước khi chuyển tiếp.';
  static const String _unknownMsg =
      'Chưa xác định kết quả chuyển tiền (mất kết nối, quá thời gian hoặc phản hồi không hợp lệ). '
      'Hãy dùng "Xác nhận lại"; số dư tải lại không chứng minh lần chuyển đã hay chưa được thực hiện.';
  static const String _restoreMsg =
      'Chưa đọc được dữ liệu chuyển tiền đã lưu trên thiết bị nên chưa thể tạo lần chuyển mới. Hãy tải lại ví và thử lại.';
  static const String _unreadableMsg =
      'Dữ liệu một lần chuyển tiền đã lưu bị hỏng hoặc không đọc được. Để tránh chuyển trùng, ứng dụng không ghi đè dữ liệu đó; hãy liên hệ hỗ trợ.';

  /// Restoration of the account's stored transfer record: a new transfer may
  /// start only when this is ready for the CURRENT account.
  _Restore _restore = _Restore.idle;
  Future<void>? _restoreFuture;
  bool _storageUnreadable = false;

  /// True when the account's stored record is unreadable/untrusted: it is never
  /// overwritten, and no new transfer can start until it is resolved.
  bool get transferStorageUnreadable => _storageUnreadable;
  bool get transferRestoreReady => _restore == _Restore.ready;

  bool _actorOk(int userId, int epoch) =>
      !_closed && epoch == _epoch && _currentUserId == userId;

  /// Loads the account's persisted transfer (survives restart, logout and
  /// account switching). Fenced: a stale or foreign result is dropped. A read
  /// failure or untrusted record is NOT "no operation".
  Future<void> _restorePending(int userId, int epoch) {
    if (_restore == _Restore.ready && _currentUserId == userId) {
      return Future.value();
    }
    final running = _restoreFuture;
    if (_restore == _Restore.loading && running != null) return running;
    _restore = _Restore.loading;
    final f = () async {
      TransferLoad r;
      try {
        r = await _store.read(userId);
      } catch (_) {
        r = const TransferLoad.unreadable();
      }
      if (!_actorOk(userId, epoch)) return;
      switch (r.status) {
        case TransferLoadStatus.absent:
          _storageUnreadable = false;
          _restore = _Restore.ready;
        case TransferLoadStatus.found:
          _storageUnreadable = false;
          _restore = _Restore.ready;
          _pending ??= r.op;
        case TransferLoadStatus.unreadable:
          _storageUnreadable = true;
          _restore = _Restore.failed;
      }
      notifyListeners();
    }();
    _restoreFuture = f;
    return f;
  }

  /// Starts ONE new own-wallet transfer intent: a fresh idempotency key, an
  /// immutable payload, persisted BEFORE the single dispatch. Returns true only
  /// for a confirmed success. A concurrent confirmation, an unresolved intent,
  /// an unrestored/unreadable stored record or a caller that is not the active
  /// account sends nothing.
  Future<bool> transfer({
    required int userId,
    required int fromWalletId,
    required int toWalletId,
    required int amount,
  }) async {
    if (_closed || _busyEpoch == _epoch) return false;
    final actor = _currentUserId;
    if (actor == null || actor != userId) {
      _fail(
        'Không xác định được tài khoản đang đăng nhập; chưa gửi yêu cầu nào.',
      );
      return false;
    }
    if (!WalletTransferOperation.validId(fromWalletId) ||
        !WalletTransferOperation.validId(toWalletId) ||
        fromWalletId == toWalletId ||
        findById(fromWalletId) == null ||
        findById(toWalletId) == null) {
      _fail('Ví nguồn hoặc ví đích không hợp lệ.');
      return false;
    }
    if (_pending != null) {
      _fail(_pendingMsg);
      return false;
    }
    final WalletTransferOperation op;
    try {
      op = WalletTransferOperation.create(
        userId: actor,
        fromWalletId: fromWalletId,
        toWalletId: toWalletId,
        amount: amount,
      );
    } on ArgumentError {
      _fail('Số tiền chuyển không hợp lệ.');
      return false;
    }
    final epoch = _epoch;
    _busyEpoch = epoch;
    try {
      await _restorePending(actor, epoch);
      if (!_actorOk(actor, epoch)) return false;
      if (_storageUnreadable) {
        _fail(_unreadableMsg);
        return false;
      }
      if (_restore != _Restore.ready) {
        _fail(_restoreMsg);
        return false;
      }
      if (_pending != null) {
        _fail(_pendingMsg);
        return false;
      }
      final created = await _store.create(op); // persisted before any request
      if (!_actorOk(actor, epoch)) {
        if (created == TransferCreate.created) {
          await _store.clear(actor, op.key); // never sent
        }
        return false;
      }
      switch (created) {
        case TransferCreate.created:
          break;
        case TransferCreate.exists:
          // A stored record we did not know about: adopt it, never overwrite.
          _restore = _Restore.idle;
          await _restorePending(actor, epoch);
          if (_actorOk(actor, epoch)) {
            _fail(_storageUnreadable ? _unreadableMsg : _pendingMsg);
          }
          return false;
        case TransferCreate.failed:
          _fail('Không thể lưu thao tác chuyển tiền nên chưa gửi yêu cầu nào.');
          return false;
      }
      _pending = op;
      _error = null;
      notifyListeners();
      return await _dispatchTransfer(op, epoch, recovery: false);
    } finally {
      if (_busyEpoch == epoch) _busyEpoch = null;
    }
  }

  void _fail(String message) {
    _error = message;
    notifyListeners();
  }

  /// Explicit recovery: resends the ORIGINAL payload with its ORIGINAL key (the
  /// only supported recovery). Never starts a new intent, never mints a key.
  Future<bool> recoverTransfer() async {
    final op = _pending;
    if (_closed ||
        _busyEpoch == _epoch ||
        op == null ||
        op.userId != _currentUserId ||
        op.state != TransferOpState.unresolved) {
      return false;
    }
    final epoch = _epoch;
    _busyEpoch = epoch;
    try {
      return await _dispatchTransfer(op, epoch, recovery: true);
    } finally {
      if (_busyEpoch == epoch) _busyEpoch = null;
    }
  }

  /// The user acknowledges a key-conflict record (it is never auto-replaced).
  /// This only dismisses the warning; it is NOT proof that no money moved.
  Future<void> acknowledgeTransferConflict() async {
    final op = _pending;
    if (op == null ||
        op.state != TransferOpState.conflict ||
        op.userId != _currentUserId) {
      return;
    }
    final removed = await _store.clear(op.userId, op.key);
    if (!identical(_pending, op)) return;
    if (removed) {
      _pending = null;
    } else {
      _error = 'Không thể xóa bản ghi trên thiết bị. Hãy thử lại.';
    }
    notifyListeners();
  }

  /// Retries ONLY the storage cleanup of a transfer that is already confirmed.
  /// Never dispatches anything.
  Future<void> retryTransferCleanup() async {
    final op = _pending;
    if (op == null ||
        op.state != TransferOpState.confirmed ||
        op.userId != _currentUserId) {
      return;
    }
    final removed = await _store.clear(op.userId, op.key);
    if (!identical(_pending, op)) return;
    if (removed) {
      _pending = null;
      _error = null;
    } else {
      _error = 'Chưa dọn được bản ghi chuyển tiền đã hoàn tất. Hãy thử lại.';
    }
    notifyListeners();
  }

  static int? _status(Object e) {
    final m = RegExp(r'API Error \[(\d{3})\]').firstMatch(e.toString());
    return m == null ? null : int.parse(m.group(1)!);
  }

  Future<bool> _dispatchTransfer(
    WalletTransferOperation op,
    int epoch, {
    required bool recovery,
  }) async {
    if (!_actorOk(op.userId, epoch)) return false;
    try {
      await _repo.transfer(
        userId: op.userId,
        fromWalletId: op.fromWalletId,
        toWalletId: op.toWalletId,
        amount: op.amount,
        idempotencyKey: op.key,
      );
    } catch (e) {
      final status = _status(e);
      final rejected = e is ArgumentError || status == 400 || status == 404;
      if (!recovery && rejected) {
        // FIRST send rejected before anything could have been applied: the
        // intent is over. (A recovery rejection never gets here.)
        final removed = await _store.clear(op.userId, op.key);
        if (_actorOk(op.userId, epoch)) {
          if (removed) {
            _pending = null;
            _error =
                'Chuyển tiền không được thực hiện. ${e is ArgumentError ? '' : 'Máy chủ từ chối yêu cầu.'}'
                    .trim();
          } else {
            _error = 'Máy chủ từ chối yêu cầu nhưng chưa xóa được bản ghi trên thiết bị. Hãy thử "Xác nhận lại" hoặc tải lại.';
          }
          notifyListeners();
        }
      } else if (status == 409) {
        // The key was used with a different payload: keep the record visible
        // (conditionally, so an old completion cannot replace newer work).
        final conflict = op.withState(TransferOpState.conflict);
        await _store.update(conflict);
        if (_actorOk(op.userId, epoch) && identical(_pending, op)) {
          _pending = conflict;
          _error =
              'Khóa chuyển tiền đã được dùng cho một yêu cầu khác. Ứng dụng không tự tạo khóa mới và không tự gửi lại. '
              'Số dư không chứng minh lần chuyển đã hay chưa được thực hiện.';
          notifyListeners();
        }
      } else if (_actorOk(op.userId, epoch)) {
        if (recovery && rejected) {
          // A rejected RECOVERY says nothing about the earlier send (ownership /
          // currency checks run before the key lookup): keep the record.
          _error =
              'Máy chủ từ chối lần xác nhận lại, nên chưa thể biết lần chuyển trước đã được thực hiện hay chưa. '
              'Bản ghi được giữ nguyên; chưa thể tạo lần chuyển mới.';
        } else {
          _error = e is ApiDataException ? e.toString() : _unknownMsg;
        }
        notifyListeners();
      }
      return false;
    }
    // Confirmed (a valid WalletDto list, including an idempotent replay).
    final removed = await _store.clear(op.userId, op.key);
    if (!removed) {
      // The money outcome is confirmed; only its record could not be removed.
      final terminal = op.withState(TransferOpState.confirmed);
      await _store.update(terminal);
      if (_actorOk(op.userId, epoch)) {
        _pending = terminal;
        notifyListeners();
        await loadWallets(op.userId);
        if (_actorOk(op.userId, epoch)) {
          _error = 'Chuyển tiền đã thành công nhưng chưa dọn được bản ghi trên thiết bị. Hãy thử dọn lại; không cần chuyển lại.';
          notifyListeners();
        }
      }
      return true;
    }
    if (_actorOk(op.userId, epoch)) {
      _pending = null;
      _error = null;
      notifyListeners();
      await loadWallets(op.userId);
    }
    return true;
  }
}

enum _Restore { idle, loading, ready, failed }
