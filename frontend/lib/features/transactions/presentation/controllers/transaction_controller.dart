import 'package:flutter/foundation.dart';
import '../../../../core/utils/api_fields.dart';
import '../../../../core/utils/write_outcome.dart';
import '../../../../domain/entities/expense_allocation.dart';
import '../../../../domain/entities/transaction.dart';
import '../../../../domain/usecases/transaction_usecases.dart';

enum TransactionLoadState { initial, loading, loaded, error }

class TransactionController extends ChangeNotifier {
  final GetTransactions _getTransactions;
  final AddTransaction _addTransaction;
  final UpdateTransaction _updateTransaction;
  final DeleteTransaction _deleteTransaction;
  final SearchAndFilterTransactions _searchFilter;

  // ignore: prefer_initializing_formals
  final GetTransactionById? _getById;

  TransactionController(
    this._getTransactions,
    this._addTransaction,
    this._updateTransaction,
    this._deleteTransaction,
    this._searchFilter, {
    GetTransactionById? getById,
  }) : _getById = getById; // ignore: prefer_initializing_formals

  /// The CURRENT server record of one expense (edit review starts from it, not
  /// from a cached list row). Throws when it cannot be read; null = not found.
  Future<Transaction?> fetchCurrent(int id) async {
    if (_closed) return null;
    final byId = _getById;
    if (byId != null) return byId(id);
    for (final t in await _getTransactions(_currentUserId ?? 0)) {
      if (t.id == id) return t;
    }
    return null;
  }

  TransactionLoadState _state = TransactionLoadState.initial;
  List<Transaction> _allTransactions = [];
  List<Transaction> _filteredTransactions = [];
  String? _errorMessage;
  String _searchQuery = '';
  int? _filterCategory;
  DateTime? _filterStartDate;
  DateTime? _filterEndDate;
  String _sortBy = 'date_desc';
  bool _isSubmitting = false;

  /// A create whose outcome is unknown (timeout, dropped connection, 5xx or an
  /// unusable 2xx): the server may have committed it. A NEW create is refused
  /// until the user acknowledges that they inspected the list; a later GET
  /// never decides it (a similar-looking row proves nothing either way).
  final WriteOutcomeGuard _unknownWrite = WriteOutcomeGuard();
  bool get writeOutcomeUnknown => _unknownWrite.isUnknown;

  /// Id of the expense created by the latest CONFIRMED [addTransaction].
  int? _lastCreatedId;
  int? get lastCreatedId => _lastCreatedId;

  /// The user inspected the list after an uncertain create and allows a NEW,
  /// separately reviewed submission. It is not a retry of the unknown one.
  void acknowledgeUnknownWrite() {
    _unknownWrite.acknowledge();
    _errorMessage = null;
    notifyListeners();
  }

  TransactionLoadState get state => _state;
  List<Transaction> get transactions => _filteredTransactions;
  List<Transaction> get allTransactions => _allTransactions;
  String? get errorMessage => _errorMessage;
  String get searchQuery => _searchQuery;
  int? get filterCategory => _filterCategory;
  DateTime? get filterStartDate => _filterStartDate;
  DateTime? get filterEndDate => _filterEndDate;
  String get sortBy => _sortBy;
  bool get isSubmitting => _isSubmitting;
  bool get hasActiveFilters =>
      _searchQuery.isNotEmpty ||
      _filterCategory != null ||
      _filterStartDate != null ||
      _filterEndDate != null;

  /// Account the current list belongs to.
  int? _currentUserId;

  /// Logout barrier. [clear] closes the controller: no load and no mutation
  /// is started until the app re-opens it with [activate] for a signed-in
  /// account. (Epoch checks only discard results; this refuses new work.)
  bool _closed = false;
  bool get isClosed => _closed;

  /// Re-opens the controller for an authenticated account (no notification).
  void activate() => _closed = false;

  /// Account generation (bumped by [clear]), latest-read-wins sequence and a
  /// counter of locally applied writes.
  int _epoch = 0;
  int _readSeq = 0;
  int _writeSeq = 0;

  int? get currentUserId => _currentUserId;

  /// Wipes all account data and UI filters (logout / account switch) and
  /// invalidates pending reads and writes started for the previous account.
  void clear() {
    _closed = true;
    _epoch++;
    _readSeq++;
    _currentUserId = null;
    _state = TransactionLoadState.initial;
    _allTransactions = [];
    _filteredTransactions = [];
    _errorMessage = null;
    _searchQuery = '';
    _filterCategory = null;
    _filterStartDate = null;
    _filterEndDate = null;
    _sortBy = 'date_desc';
    _isSubmitting = false;
    _unknownWrite.reset();
    notifyListeners();
  }

  Future<void> loadTransactions(int userId) async {
    if (_closed) return;
    if (_currentUserId != userId) {
      _allTransactions = [];
      _filteredTransactions = [];
    }
    _currentUserId = userId;
    final epoch = _epoch;
    final seq = ++_readSeq;
    _state = TransactionLoadState.loading;
    notifyListeners();
    // A read that started before a local write is re-read (a GET) rather than
    // allowed to overwrite the newer list; bounded to two re-reads.
    for (var attempt = 0;; attempt++) {
      final writes = _writeSeq;
      try {
        final fetched = await _getTransactions(userId);
        if (epoch != _epoch || seq != _readSeq) return; // stale
        if (writes != _writeSeq) {
          if (attempt < 2) continue;
          _state = TransactionLoadState.loaded; // keep the newer local list
          break;
        }
        _allTransactions = fetched;
        _applyFilters();
        _state = TransactionLoadState.loaded;
      } catch (e) {
        if (epoch != _epoch || seq != _readSeq) return;
        _errorMessage = 'Không thể tải giao dịch. Vui lòng thử lại.';
        _state = TransactionLoadState.error;
      }
      break;
    }
    notifyListeners();
  }

  Future<bool> addTransaction({
    required int userId,
    required int categoryId,
    required int amount,
    required DateTime date,
    required String title,
    String? note,
    String? paymentMethod,
    int? walletId,
    int? tripId,
    int? groupBudgetId,
    int? paidByUserId,
    String? inputSource,
    ExpenseAllocation? allocation,
  }) async {
    if (_closed || _isSubmitting) return false;
    if (_unknownWrite.isUnknown) {
      _errorMessage =
          'Kết quả lần lưu trước chưa xác định. Hãy kiểm tra danh sách giao dịch rồi xác nhận trước khi lưu một khoản mới.';
      notifyListeners();
      return false;
    }
    _isSubmitting = true;
    final epoch = _epoch;
    notifyListeners();
    try {
      final tx = Transaction(
        id: null,
        userId: userId,
        categoryId: categoryId,
        amount: amount,
        date: date,
        title: title,
        note: note,
        paymentMethod: paymentMethod,
        walletId: walletId,
        tripId: tripId,
        groupBudgetId: groupBudgetId,
        paidByUserId: paidByUserId,
        inputSource: inputSource,
        allocation: allocation,
        createdAt: DateTime.now(),
      );
      final added = await _addTransaction(tx);
      if (epoch != _epoch) return true; // account changed: caller only
      _writeSeq++;
      _lastCreatedId = added.id;
      _allTransactions.insert(0, added);
      _applyFilters();
      _isSubmitting = false;
      notifyListeners();
      return true;
    } catch (e) {
      if (epoch != _epoch) return false;
      if (WriteOutcome.isDefinitiveRejection(e)) {
        _errorMessage = 'Không thể thêm giao dịch. Vui lòng thử lại.';
      } else {
        _unknownWrite.markUnknown();
        _errorMessage = e is ApiDataException
            ? e.toString()
            : 'Chưa xác định giao dịch đã được lưu hay chưa (mất kết nối hoặc quá thời gian). '
                  'Hãy kiểm tra danh sách giao dịch trước khi lưu lại.';
      }
      _isSubmitting = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateTransaction(Transaction transaction) async {
    if (_closed || _isSubmitting) return false;
    _isSubmitting = true;
    final epoch = _epoch;
    notifyListeners();
    try {
      final updated = await _updateTransaction(transaction);
      if (epoch != _epoch) return true;
      _writeSeq++;
      final idx = _allTransactions.indexWhere((t) => t.id == updated.id);
      if (idx != -1) _allTransactions[idx] = updated;
      _applyFilters();
      _isSubmitting = false;
      notifyListeners();
      return true;
    } catch (e) {
      if (epoch != _epoch) return false;
      _errorMessage = WriteOutcome.isDefinitiveRejection(e)
          ? _rejectionText(e, 'Không thể cập nhật giao dịch. Vui lòng thử lại.')
          : (e is ApiDataException
                ? e.toString()
                : 'Chưa xác định bản chỉnh sửa đã được lưu hay chưa. Hãy tải lại giao dịch để kiểm tra rồi mở lại để sửa tiếp.');
      _isSubmitting = false;
      notifyListeners();
      return false;
    }
  }

  /// The server's own refusal (settled, forbidden, not found ...), shown as-is.
  static String _rejectionText(Object e, String fallback) {
    final m = RegExp(r'API Error \[\d{3}\]:\s*(.*)$', dotAll: true)
        .firstMatch(e.toString());
    final body = m?.group(1)?.trim() ?? '';
    final msg = RegExp(r'"message"\s*:\s*"([^"]+)"').firstMatch(body)?.group(1);
    return msg == null || msg.isEmpty ? fallback : '$fallback ($msg)';
  }

  Future<bool> deleteTransaction(int id) async {
    if (_closed) return false;
    final epoch = _epoch;
    try {
      await _deleteTransaction(id);
      if (epoch != _epoch) return true;
      _writeSeq++;
      _allTransactions.removeWhere((t) => t.id == id);
      _applyFilters();
      notifyListeners();
      return true;
    } catch (e) {
      if (epoch != _epoch) return false;
      _errorMessage = WriteOutcome.isDefinitiveRejection(e)
          ? _rejectionText(e, 'Không thể xóa giao dịch.')
          : 'Chưa xác định giao dịch đã được xóa hay chưa. Hãy tải lại danh sách để kiểm tra.';
      notifyListeners();
      return false;
    }
  }

  void updateSearch(String query) {
    _searchQuery = query;
    _applyFilters();
    notifyListeners();
  }

  void updateCategoryFilter(int? categoryId) {
    _filterCategory = categoryId;
    _applyFilters();
    notifyListeners();
  }

  void updateDateRange(DateTime? start, DateTime? end) {
    _filterStartDate = start;
    _filterEndDate = end;
    _applyFilters();
    notifyListeners();
  }

  void updateSort(String sortBy) {
    _sortBy = sortBy;
    _applyFilters();
    notifyListeners();
  }

  void clearFilters() {
    _searchQuery = '';
    _filterCategory = null;
    _filterStartDate = null;
    _filterEndDate = null;
    _sortBy = 'date_desc';
    _applyFilters();
    notifyListeners();
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  void _applyFilters() {
    _filteredTransactions = _searchFilter(
      transactions: _allTransactions,
      query: _searchQuery,
      categoryId: _filterCategory,
      startDate: _filterStartDate,
      endDate: _filterEndDate,
      sortBy: _sortBy,
    );
  }
}
