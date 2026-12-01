import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../core/utils/api_fields.dart';
import '../../../../data/local/member_payment_store.dart';
import '../../../../domain/entities/member_payment.dart';
import '../../../../domain/repos/payment_repo.dart';

/// What the user reviewed: the destination, source and amount exactly as they
/// will be sent. It is a frozen snapshot; any change of input must discard it
/// ([PaymentController.invalidatePreview]) and a new review is required.
class PaymentPreview {
  final int userId;
  final int? debtId; // null = direct member transfer
  final int? debtVersion;
  final int recipientUserId;
  final String recipientName;
  final int toWalletId;
  final String toWalletName;
  final String routingVersion;
  final int fromWalletId;
  final String fromWalletName;
  final int amount;

  const PaymentPreview({
    required this.userId,
    this.debtId,
    this.debtVersion,
    required this.recipientUserId,
    required this.recipientName,
    required this.toWalletId,
    required this.toWalletName,
    required this.routingVersion,
    required this.fromWalletId,
    required this.fromWalletName,
    required this.amount,
  });
}

/// Debts, receipts and member payments for the signed-in account. Small and
/// payment-specific: one submit at a time, the intent persisted before it is
/// sent, no automatic replay, no replacement key.
class PaymentController extends ChangeNotifier {
  final PaymentRepo _repo;
  final MemberPaymentStore _store;

  PaymentController(this._repo, {MemberPaymentStore? store})
    : _store = store ?? InMemoryMemberPaymentStore();

  /// Called (with the owner id) after a CONFIRMED payment so the app can refresh
  /// wallets and notifications. Reads only.
  void Function(int userId)? onConfirmed;

  // ----------------------------------------------------------------- state
  int? _currentUserId;
  bool _closed = false;
  int _epoch = 0;
  int _debtSeq = 0;
  int _receiptSeq = 0;
  int? _busyEpoch;

  List<DebtBalance> _debts = [];
  bool _debtsLoaded = false;
  bool _isLoadingDebts = false;
  String? _debtsError;

  List<PaymentReceipt> _receipts = [];
  bool _receiptsLoaded = false;
  String? _receiptsError;

  final Map<int, List<PaymentReceipt>> _history = {};
  String? _historyError;

  List<PaymentIntent> _pending = [];
  bool _restoreReady = false;
  bool _storageUnreadable = false;
  Future<void>? _restoreFuture;

  PaymentPreview? _preview;
  PaymentReceipt? _lastReceipt;
  String? _refreshError;
  String? _error;
  String? _notice;

  List<DebtBalance> get debts => List.unmodifiable(_debts);
  bool get debtsLoaded => _debtsLoaded;
  bool get isLoadingDebts => _isLoadingDebts;
  String? get debtsError => _debtsError;
  List<PaymentReceipt> get receipts => List.unmodifiable(_receipts);
  bool get receiptsLoaded => _receiptsLoaded;
  String? get receiptsError => _receiptsError;
  List<PaymentReceipt> historyOf(int debtId) =>
      List.unmodifiable(_history[debtId] ?? const []);
  String? get historyError => _historyError;
  List<PaymentIntent> get pending => List.unmodifiable(_pending);
  bool get restoreReady => _restoreReady;
  bool get storageUnreadable => _storageUnreadable;
  PaymentPreview? get preview => _preview;

  /// The last CONFIRMED payment. Kept even when a follow-up refresh fails.
  PaymentReceipt? get lastReceipt => _lastReceipt;

  /// Set when a confirmed payment's refresh (a GET) failed: the payment is
  /// still confirmed; only [refresh] (reads) is offered.
  String? get refreshError => _refreshError;
  String? get error => _error;
  String? get notice => _notice;
  int? get currentUserId => _currentUserId;
  bool get isClosed => _closed;
  bool get isBusy => _busyEpoch == _epoch;

  void activate() => _closed = false;

  /// Logout / account switch: visible data goes away and in-flight work is
  /// invalidated. Stored intents stay stored under their owner.
  void clear() {
    _closed = true;
    _epoch++;
    _debtSeq++;
    _receiptSeq++;
    _busyEpoch = null;
    _currentUserId = null;
    _debts = [];
    _debtsLoaded = false;
    _isLoadingDebts = false;
    _debtsError = null;
    _receipts = [];
    _receiptsLoaded = false;
    _receiptsError = null;
    _history.clear();
    _historyError = null;
    _pending = [];
    _restoreReady = false;
    _storageUnreadable = false;
    _restoreFuture = null;
    _preview = null;
    _lastReceipt = null;
    _refreshError = null;
    _error = null;
    _notice = null;
    notifyListeners();
  }

  bool _actorOk(int userId, int epoch) =>
      !_closed && epoch == _epoch && _currentUserId == userId;

  /// A new payment/transfer form starts clean: the previous flow's receipt and
  /// notice ("recorded") must not appear to describe the new, unsent intent.
  /// Silent (no notify): called from initState, before the first build.
  void forgetPreviousOutcome() {
    _lastReceipt = null;
    _notice = null;
    _error = null;
  }

  void clearMessages() {
    _error = null;
    _notice = null;
    notifyListeners();
  }

  void _fail(String message) {
    _error = message;
    _notice = null;
    notifyListeners();
  }

  // ------------------------------------------------------------------ reads

  /// Loads the account's debts and receipts and restores its stored intents.
  /// Reads only. A failed read keeps the previous same-account data (stale).
  Future<void> loadAll(int userId) async {
    if (_closed) return;
    if (_currentUserId != userId) {
      _epoch++;
      _debtSeq++;
      _receiptSeq++;
      _debts = [];
      _debtsLoaded = false;
      _receipts = [];
      _receiptsLoaded = false;
      _history.clear();
      _pending = [];
      _restoreReady = false;
      _storageUnreadable = false;
      _restoreFuture = null;
      _preview = null;
      _lastReceipt = null;
      _busyEpoch = null;
    }
    _currentUserId = userId;
    final epoch = _epoch;
    await Future.wait([
      _restore(userId, epoch),
      _loadDebts(userId, epoch),
      _loadReceipts(userId, epoch),
    ]);
  }

  /// Re-reads debts and receipts (never writes).
  Future<void> refresh() async {
    final u = _currentUserId;
    if (u == null) return;
    _refreshError = null;
    await loadAll(u);
    if (_currentUserId == u && _debtsError == null && _receiptsError == null) {
      _refreshError = null;
    }
    notifyListeners();
  }

  Future<void> _loadDebts(int userId, int epoch) async {
    final seq = ++_debtSeq;
    _isLoadingDebts = true;
    _debtsError = null;
    notifyListeners();
    try {
      final list = await _repo.myDebts();
      if (!_actorOk(userId, epoch) || seq != _debtSeq) return;
      _debts = list;
      _debtsLoaded = true;
    } catch (e) {
      if (!_actorOk(userId, epoch) || seq != _debtSeq) return;
      _debtsError = 'Không thể tải danh sách công nợ.';
    }
    _isLoadingDebts = false;
    notifyListeners();
  }

  Future<void> _loadReceipts(int userId, int epoch) async {
    final seq = ++_receiptSeq;
    _receiptsError = null;
    try {
      final list = await _repo.recentReceipts();
      if (!_actorOk(userId, epoch) || seq != _receiptSeq) return;
      _receipts = list;
      _receiptsLoaded = true;
    } catch (e) {
      if (!_actorOk(userId, epoch) || seq != _receiptSeq) return;
      _receiptsError = 'Không thể tải lịch sử biên nhận.';
    }
    notifyListeners();
  }

  /// Installments of one debt (both parties). Null on failure.
  Future<List<PaymentReceipt>?> loadDebtPayments(int debtId) async {
    final userId = _currentUserId;
    if (_closed || userId == null) return null;
    final epoch = _epoch;
    try {
      final list = await _repo.debtPayments(debtId);
      if (!_actorOk(userId, epoch)) return null;
      _history[debtId] = list;
      _historyError = null;
      notifyListeners();
      return list;
    } catch (_) {
      if (_actorOk(userId, epoch)) {
        _historyError = 'Không thể tải lịch sử trả nợ.';
        notifyListeners();
      }
      return null;
    }
  }

  // ---------------------------------------------------------- restoration

  Future<void> _restore(int userId, int epoch) {
    if (_restoreReady && _currentUserId == userId) return Future.value();
    final running = _restoreFuture;
    if (running != null) return running;
    final f = () async {
      PaymentLoad r;
      try {
        r = await _store.read(userId);
      } catch (_) {
        r = const PaymentLoad([], unreadable: true);
      }
      _restoreFuture = null;
      if (!_actorOk(userId, epoch)) return;
      _pending = r.ops;
      _storageUnreadable = r.unreadable;
      _restoreReady = !r.unreadable;
      notifyListeners();
    }();
    _restoreFuture = f;
    return f;
  }

  static const String _pendingMsg =
      'Có một khoản thanh toán chưa xác định. Hãy xác nhận lại hoặc kiểm tra biên nhận của khoản đó trước khi thanh toán tiếp.';
  static const String _notReadyMsg =
      'Chưa đọc được dữ liệu thanh toán đã lưu trên thiết bị nên chưa thể tạo thanh toán mới. Hãy tải lại và thử lại.';
  static const String _unreadableMsg =
      'Dữ liệu thanh toán đã lưu bị hỏng hoặc không đọc được. Để tránh thanh toán trùng, ứng dụng không ghi đè dữ liệu đó; hãy liên hệ hỗ trợ.';

  /// Null when a NEW payment may start for [userId]; otherwise the reason.
  Future<String?> _newPaymentBlocker(int userId, int epoch) async {
    await _restore(userId, epoch);
    if (!_actorOk(userId, epoch)) return 'cancelled';
    if (_storageUnreadable) return _unreadableMsg;
    if (!_restoreReady) return _notReadyMsg;
    if (_pending.isNotEmpty) return _pendingMsg;
    return null;
  }

  // -------------------------------------------------------------- previews

  /// Discards the reviewed payment (call on ANY change of amount, wallet,
  /// recipient or route). The next confirmation needs a new review.
  void invalidatePreview() {
    if (_preview == null) return;
    _preview = null;
    notifyListeners();
  }

  /// Reviews a payment of [amount] on [debt] from the actor's wallet. Loads the
  /// debt's CURRENT destination and routing version; sends nothing.
  Future<PaymentPreview?> prepareDebtPayment({
    required DebtBalance debt,
    required int fromWalletId,
    required String fromWalletName,
    required int amount,
  }) async {
    final actor = _currentUserId;
    if (_closed || actor == null || isBusy) return null;
    if (debt.debtorUserId != actor) {
      _fail('Chỉ người nợ mới có thể thanh toán khoản nợ này.');
      return null;
    }
    final invalid = debt.validatePayment(amount);
    if (invalid != null) {
      _fail(invalid);
      return null;
    }
    if (!PaymentIntent.validId(fromWalletId)) {
      _fail('Hãy chọn ví nguồn.');
      return null;
    }
    final epoch = _epoch;
    final blocker = await _newPaymentBlocker(actor, epoch);
    if (blocker != null) {
      if (blocker != 'cancelled') _fail(blocker);
      return null;
    }
    try {
      final dest = await _repo.debtDestination(debt.id);
      if (!_actorOk(actor, epoch)) return null;
      if (dest.userId != debt.creditorUserId) {
        _fail('Thông tin người nhận không khớp với chủ nợ. Hãy tải lại.');
        return null;
      }
      return _setPreview(
        PaymentPreview(
          userId: actor,
          debtId: debt.id,
          debtVersion: debt.version,
          recipientUserId: dest.userId,
          recipientName: dest.name,
          toWalletId: dest.walletId,
          toWalletName: dest.walletName,
          routingVersion: dest.routingVersion,
          fromWalletId: fromWalletId,
          fromWalletName: fromWalletName,
          amount: amount,
        ),
      );
    } catch (e) {
      if (_actorOk(actor, epoch)) _fail(_readMessage(e));
      return null;
    }
  }

  /// Reviews a direct transfer to the member with exactly this [email].
  /// A direct transfer never reduces any debt.
  Future<PaymentPreview?> prepareDirectTransfer({
    required String email,
    required int fromWalletId,
    required String fromWalletName,
    required int amount,
  }) async {
    final actor = _currentUserId;
    if (_closed || actor == null || isBusy) return null;
    if (amount < 1 || amount > 9007199254740991) {
      _fail('Số tiền không hợp lệ.');
      return null;
    }
    if (!PaymentIntent.validId(fromWalletId)) {
      _fail('Hãy chọn ví nguồn.');
      return null;
    }
    final epoch = _epoch;
    final blocker = await _newPaymentBlocker(actor, epoch);
    if (blocker != null) {
      if (blocker != 'cancelled') _fail(blocker);
      return null;
    }
    try {
      final dest = await _repo.findRecipient(email);
      if (!_actorOk(actor, epoch)) return null;
      if (dest.userId == actor) {
        _fail('Hãy chọn người nhận khác.');
        return null;
      }
      return _setPreview(
        PaymentPreview(
          userId: actor,
          recipientUserId: dest.userId,
          recipientName: dest.name,
          toWalletId: dest.walletId,
          toWalletName: dest.walletName,
          routingVersion: dest.routingVersion,
          fromWalletId: fromWalletId,
          fromWalletName: fromWalletName,
          amount: amount,
        ),
      );
    } catch (e) {
      if (_actorOk(actor, epoch)) {
        _fail(e is ArgumentError ? 'Email không hợp lệ.' : _readMessage(e));
      }
      return null;
    }
  }

  PaymentPreview _setPreview(PaymentPreview p) {
    _preview = p;
    _error = null;
    _notice = null;
    notifyListeners();
    return p;
  }

  // ---------------------------------------------------------- confirmation

  /// Confirms the REVIEWED payment: freezes it into one intent with a new key,
  /// persists it, then sends it once. True only for a confirmed receipt.
  Future<bool> confirmPayment() async {
    final p = _preview;
    final actor = _currentUserId;
    if (_closed || isBusy || p == null || actor == null || p.userId != actor) {
      return false;
    }
    final PaymentIntent op;
    try {
      op = PaymentIntent.create(
        userId: p.userId,
        debtId: p.debtId,
        recipientUserId: p.recipientUserId,
        fromWalletId: p.fromWalletId,
        toWalletId: p.toWalletId,
        amount: p.amount,
        expectedRoutingVersion: p.routingVersion,
        expectedDebtVersion: p.debtVersion,
        recipientName: p.recipientName,
        fromWalletName: p.fromWalletName,
        toWalletName: p.toWalletName,
      );
    } on ArgumentError {
      _preview = null;
      _fail('Thông tin thanh toán không hợp lệ.');
      return false;
    }
    final epoch = _epoch;
    _busyEpoch = epoch;
    try {
      final blocker = await _newPaymentBlocker(actor, epoch);
      if (blocker != null) {
        if (blocker != 'cancelled') _fail(blocker);
        return false;
      }
      final created = await _store.create(op); // persisted before any request
      if (!_actorOk(actor, epoch)) {
        if (created == PaymentCreate.created) {
          await _store.clear(actor, op.key); // never sent
        }
        return false;
      }
      if (created != PaymentCreate.created) {
        _fail(
          created == PaymentCreate.exists
              ? _pendingMsg
              : 'Không thể lưu thao tác thanh toán nên chưa gửi yêu cầu nào.',
        );
        return false;
      }
      _preview = null; // frozen into the intent
      _pending = [..._pending, op];
      _error = null;
      _notice = null;
      notifyListeners();
      return await _dispatch(op, epoch, recovery: false);
    } finally {
      if (_busyEpoch == epoch) _busyEpoch = null;
    }
  }

  /// Explicit recovery: the IDENTICAL request with the SAME key.
  Future<bool> recoverPayment(String key) async {
    final op = _find(key);
    if (_closed ||
        isBusy ||
        op == null ||
        op.userId != _currentUserId ||
        op.state != PaymentOpState.unresolved) {
      return false;
    }
    final epoch = _epoch;
    _busyEpoch = epoch;
    try {
      return await _dispatch(op, epoch, recovery: true);
    } finally {
      if (_busyEpoch == epoch) _busyEpoch = null;
    }
  }

  /// Looks the receipt up by the intent's key. A matching receipt confirms the
  /// payment; "not found" proves nothing and keeps the intent.
  Future<bool> lookupPayment(String key) async {
    final op = _find(key);
    if (_closed ||
        isBusy ||
        op == null ||
        op.userId != _currentUserId ||
        op.state != PaymentOpState.unresolved) {
      return false;
    }
    final epoch = _epoch;
    _busyEpoch = epoch;
    try {
      final PaymentReceipt? receipt;
      try {
        receipt = await _repo.receiptByKey(op);
      } catch (e) {
        if (_actorOk(op.userId, epoch)) {
          _fail(
            e is ApiDataException ? e.toString() : 'Chưa kiểm tra được biên nhận. Khoản thanh toán vẫn chưa xác định.',
          );
        }
        return false;
      }
      if (receipt == null) {
        if (_actorOk(op.userId, epoch)) {
          _fail(
            'Chưa tìm thấy biên nhận. Điều này chưa chứng minh yêu cầu chưa được xử lý; hãy dùng "Xác nhận lại".',
          );
        }
        return false;
      }
      await _confirmed(op, receipt, epoch);
      return true;
    } finally {
      if (_busyEpoch == epoch) _busyEpoch = null;
    }
  }

  /// Dismisses a key-conflict record. NOT proof that no money moved.
  Future<void> acknowledgeConflict(String key) async {
    final op = _find(key);
    if (op == null ||
        op.state != PaymentOpState.conflict ||
        op.userId != _currentUserId) {
      return;
    }
    final removed = await _store.clear(op.userId, op.key);
    if (_find(key) == null) return;
    if (removed) {
      _pending = _pending.where((o) => o.key != key).toList();
    } else {
      _error = 'Không thể xóa bản ghi trên thiết bị. Hãy thử lại.';
    }
    notifyListeners();
  }

  /// Retries ONLY the storage cleanup of an already-confirmed payment.
  Future<void> retryCleanup(String key) async {
    final op = _find(key);
    if (op == null ||
        op.state != PaymentOpState.confirmed ||
        op.userId != _currentUserId) {
      return;
    }
    final removed = await _store.clear(op.userId, op.key);
    if (_find(key) == null) return;
    if (removed) {
      _pending = _pending.where((o) => o.key != key).toList();
      _error = null;
    } else {
      _error = 'Chưa dọn được bản ghi thanh toán đã hoàn tất. Hãy thử lại.';
    }
    notifyListeners();
  }

  PaymentIntent? _find(String key) {
    for (final o in _pending) {
      if (o.key == key) return o;
    }
    return null;
  }

  void _replace(PaymentIntent next) {
    _pending = [for (final o in _pending) o.key == next.key ? next : o];
  }

  static int? _status(Object e) {
    final m = RegExp(r'API Error \[(\d{3})\]').firstMatch(e.toString());
    return m == null ? null : int.parse(m.group(1)!);
  }

  static bool _isKeyConflict(Object e) =>
      _status(e) == 409 && e.toString().contains('already used');

  Future<bool> _dispatch(
    PaymentIntent op,
    int epoch, {
    required bool recovery,
  }) async {
    if (!_actorOk(op.userId, epoch)) return false;
    final PaymentReceipt receipt;
    try {
      receipt = await _repo.submit(op);
    } catch (e) {
      final status = _status(e);
      if (_isKeyConflict(e)) {
        final conflict = op.withState(PaymentOpState.conflict);
        await _store.update(conflict);
        if (_actorOk(op.userId, epoch) && _find(op.key) != null) {
          _replace(conflict);
          _fail(
            'Khóa thanh toán đã được dùng cho một yêu cầu khác. Ứng dụng không tự tạo khóa mới và không tự gửi lại.',
          );
        }
        return false;
      }
      final rejected =
          e is ArgumentError ||
          status == 400 ||
          status == 403 ||
          status == 404 ||
          status == 409;
      if (!recovery && rejected) {
        // FIRST send rejected: nothing was applied. The intent is over and a
        // changed situation needs a fresh review and a new key.
        final removed = await _store.clear(op.userId, op.key);
        if (_actorOk(op.userId, epoch)) {
          if (removed) {
            _pending = _pending.where((o) => o.key != op.key).toList();
            _fail(_rejectionMessage(e, status));
          } else {
            _fail(
              'Máy chủ từ chối yêu cầu nhưng chưa xóa được bản ghi trên thiết bị. Hãy thử "Xác nhận lại".',
            );
          }
        }
        return false;
      }
      if (_actorOk(op.userId, epoch)) {
        if (recovery && rejected) {
          _fail(
            'Máy chủ từ chối lần xác nhận lại, nên ứng dụng chưa xác định được khoản trước đã được ghi nhận hay chưa. '
            'Hãy dùng "Kiểm tra biên nhận". Bản ghi được giữ nguyên.',
          );
        } else {
          _fail(
            e is ApiDataException
                ? e.toString()
                : 'Chưa xác định kết quả thanh toán (mất kết nối, quá thời gian hoặc phản hồi không hợp lệ). '
                      'Hãy dùng "Xác nhận lại" hoặc "Kiểm tra biên nhận"; không tạo thanh toán mới.',
          );
        }
      }
      return false;
    }
    await _confirmed(op, receipt, epoch);
    return true;
  }

  /// A matching receipt exists: the payment is CONFIRMED. Failures of the
  /// cleanup or of the follow-up reads never change that.
  Future<void> _confirmed(
    PaymentIntent op,
    PaymentReceipt receipt,
    int epoch,
  ) async {
    final removed = await _store.clear(op.userId, op.key);
    PaymentIntent? terminal;
    if (!removed) {
      terminal = op.withState(PaymentOpState.confirmed);
      await _store.update(terminal);
    }
    if (!_actorOk(op.userId, epoch)) return;
    _lastReceipt = receipt;
    _pending = [
      for (final o in _pending)
        if (o.key != op.key) o else ?terminal,
    ];
    _preview = null;
    _error = null;
    _notice = 'Thanh toán đã được ghi nhận.';
    notifyListeners();
    final userId = op.userId;
    await Future.wait([
      _loadDebts(userId, epoch),
      _loadReceipts(userId, epoch),
    ]);
    if (!_actorOk(userId, epoch)) return;
    _refreshError = (_debtsError != null || _receiptsError != null)
        ? 'Thanh toán đã thành công nhưng chưa tải lại được số liệu. Chỉ cần tải lại; không gửi thanh toán lại.'
        : null;
    if (terminal != null) {
      _error = 'Thanh toán đã thành công nhưng chưa dọn được bản ghi trên thiết bị. Hãy thử dọn lại.';
    }
    notifyListeners();
    onConfirmed?.call(userId);
  }

  // ------------------------------------------------------ receiving route

  /// Creditor chooses the receiving wallet of [debt] ([walletId] null = the
  /// default). Discards any reviewed payment (the route changed, even X→Y→X).
  Future<bool> setReceivingWallet(DebtBalance debt, int? walletId) async {
    final actor = _currentUserId;
    if (_closed || actor == null || isBusy) return false;
    if (debt.creditorUserId != actor || debt.isSettled) {
      _fail('Chỉ chủ nợ mới chọn được ví nhận cho khoản nợ chưa tất toán.');
      return false;
    }
    final epoch = _epoch;
    _busyEpoch = epoch;
    try {
      await _repo.setReceivingWallet(
        debt.id,
        walletId: walletId,
        expectedVersion: debt.version,
      );
    } catch (e) {
      if (_actorOk(actor, epoch)) {
        _fail(
          _status(e) == 409
              ? 'Khoản nợ đã thay đổi. Hãy tải lại rồi chọn ví nhận.'
              : e is ApiDataException
              ? 'Chưa xác định kết quả đổi ví nhận. Hãy tải lại để kiểm tra.'
              : 'Không thể đổi ví nhận.',
        );
      }
      return false;
    } finally {
      if (_busyEpoch == epoch) _busyEpoch = null;
    }
    if (!_actorOk(actor, epoch)) return true;
    _preview = null;
    _notice = 'Đã cập nhật ví nhận.';
    _error = null;
    notifyListeners();
    await _loadDebts(actor, epoch);
    return true;
  }

  // -------------------------------------------------------------- messages

  static String _readMessage(Object e) {
    final s = _status(e);
    if (s == 404) return 'Không tìm thấy người nhận hoặc ví nhận phù hợp.';
    if (s == 403) return 'Bạn không có quyền thực hiện thao tác này.';
    if (s == 409) {
      return 'Người nhận chưa cấu hình ví VND để nhận tiền.';
    }
    return 'Không thể tải thông tin người nhận. Hãy thử lại.';
  }

  static String _rejectionMessage(Object e, int? status) {
    if (status == 409) {
      return 'Thông tin đã thay đổi (ví nhận, số nợ hoặc số dư). Thanh toán chưa được thực hiện; hãy xem lại và xác nhận lại.';
    }
    if (status == 403) return 'Bạn không có quyền thực hiện thanh toán này.';
    if (status == 404) {
      return 'Không tìm thấy ví hoặc khoản nợ. Thanh toán chưa được thực hiện.';
    }
    return 'Máy chủ từ chối thanh toán. Thanh toán chưa được thực hiện.';
  }
}
