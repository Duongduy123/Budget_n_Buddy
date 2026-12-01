import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/utils/vnd_amount.dart';
import '../../data/models/buddy_chat_message.dart';
import '../../domain/repos/buddy_repo.dart';

class BuddyController extends ChangeNotifier {
  final BuddyRepo _repo;

  /// Authenticated actor, or null when nobody is signed in. Never defaulted.
  final int? Function() _getUserId;

  bool _isOpen = false;
  bool _isThinking = false;
  bool _isInitialized = false;

  /// Account whose conversation is in memory (null = nobody).
  int? _ownerId;

  /// Account generation: bumped whenever the owner changes. Work started under
  /// an older generation never touches memory or disk under a newer owner.
  int _epoch = 0;

  /// Per-storage-key operation queue: every save, compare-and-remove and
  /// read-modify-write for one account key runs in issue order, so an older
  /// operation can never complete after (and overwrite or erase) a newer one.
  final Map<String, Future<void>> _ioTail = {};

  /// Bumped for every snapshot issued; a load that started before a newer
  /// snapshot must not overwrite that newer memory.
  int _memRev = 0;

  /// Tracks the index of the pending "still processing" notice so we can
  /// replace it once the real reply arrives.
  int? _processingNoticeIndex;

  /// Timer for the 20-second progress-notification trigger.
  Timer? _thinkingTimer;

  /// The message the user is currently replying to (if any)
  BuddyChatMessage? _replyingToMessage;

  final List<BuddyChatMessage> _messages = [];
  String _currentStep = 'ASK_BUDGET';
  int? _dailyBudget;
  String? _selectedPlan;
  String? _selectedSubOption;

  BuddyController({required BuddyRepo repo, required int? Function() getUserId})
    : _repo = repo, // ignore: prefer_initializing_formals
      _getUserId = getUserId; // ignore: prefer_initializing_formals

  bool get isOpen => _isOpen;
  bool get isThinking => _isThinking;
  BuddyChatMessage? get replyingToMessage => _replyingToMessage;
  List<BuddyChatMessage> get messages => List.unmodifiable(_messages);
  String get currentStep => _currentStep;
  int? get dailyBudget => _dailyBudget;

  /// Account that owns the conversation currently in memory.
  int? get ownerId => _ownerId;

  static String _keyFor(int owner) => 'buddy_session_user_$owner';

  /// Re-reads the authenticated actor and switches state if it changed.
  /// Returns the actor for the work about to start (null = refuse the work).
  int? _syncOwner() {
    final actor = _getUserId();
    if (actor != _ownerId) onAccountChanged(actor);
    return _ownerId;
  }

  bool _isCurrent(int owner, int epoch) => epoch == _epoch && owner == _ownerId;

  /// Account transition (login, logout, switch). The previous account's
  /// conversation is saved under ITS key, then memory is reset immediately and
  /// every pending operation of the old account is invalidated.
  void onAccountChanged(int? actorId) {
    if (actorId == _ownerId) return;
    final previous = _ownerId;
    if (previous != null && _isInitialized && _messages.isNotEmpty) {
      _persist(previous); // payload is computed before any await
    }
    _epoch++;
    _ownerId = actorId;
    _thinkingTimer?.cancel();
    _thinkingTimer = null;
    _processingNoticeIndex = null;
    _replyingToMessage = null;
    _isThinking = false;
    _isInitialized = false;
    _isOpen = false;
    _messages.clear();
    _currentStep = 'ASK_BUDGET';
    _dailyBudget = null;
    _selectedPlan = null;
    _selectedSubOption = null;
    notifyListeners();
  }

  void setReplyingTo(BuddyChatMessage? msg) {
    _replyingToMessage = msg;
    notifyListeners();
  }

  void cancelReplying() {
    _replyingToMessage = null;
    notifyListeners();
  }

  Future<void> initSession() async {
    final owner = _syncOwner();
    if (owner == null) return; // nobody signed in: no load, no greeting
    if (_isInitialized) return;
    _isInitialized = true;
    final epoch = _epoch;
    await _loadFromLocalDisk(owner, epoch);
    if (!_isCurrent(owner, epoch)) return; // account changed while loading
    if (_messages.isEmpty) {
      _startFreshGreeting();
    }
  }

  void openChat() {
    if (_syncOwner() == null) return;
    _isOpen = true;
    if (!_isInitialized) {
      initSession();
    }
    notifyListeners();
  }

  void closeChat() {
    _isOpen = false;
    notifyListeners();
  }

  void _startFreshGreeting() {
    _messages.clear();
    _currentStep = 'ASK_BUDGET';
    _dailyBudget = null;
    _selectedPlan = null;
    _selectedSubOption = null;

    _messages.add(
      BuddyChatMessage(
        sender: 'buddy',
        text: 'Chào bạn! Hôm nay hãy để Buddy cùng bạn lên kế hoạch chi tiêu thật hợp lý nhé. ✨\n\nBudget dự tính cho ngày hôm nay của bạn là bao nhiêu?',
        timestamp: DateTime.now(),
        quickOptions: const [
          '50.000đ',
          '100.000đ',
          '200.000đ',
          '500.000đ',
          '1.000.000đ',
        ],
      ),
    );
    _saveToLocalDisk();
    notifyListeners();
  }

  Future<void> resetSession() async {
    final owner = _syncOwner();
    if (owner == null) return;
    _thinkingTimer?.cancel();
    _thinkingTimer = null;
    _processingNoticeIndex = null;
    _replyingToMessage = null;
    // The fresh greeting is saved as one ordered snapshot that REPLACES the
    // owner's stored history (no separate, unordered removal).
    _startFreshGreeting();
    await _drain(_keyFor(owner));
  }

  Future<void> sendUserMessage(String text, {String? imageBase64}) async {
    final clean = text.trim();
    if (clean.isEmpty && (imageBase64 == null || imageBase64.isEmpty)) return;
    final owner = _syncOwner();
    if (owner == null) return; // no authenticated actor: nothing is sent
    final epoch = _epoch;

    // Capture reply context if active
    final replyContext = _replyingToMessage;
    _replyingToMessage = null; // reset active reply

    // 1. Add User message to RAM
    _messages.add(
      BuddyChatMessage(
        sender: 'user',
        text: clean.isNotEmpty
            ? clean
            : (imageBase64 != null ? '📷 Đã gửi một hình ảnh' : ''),
        timestamp: DateTime.now(),
        replyToText: replyContext?.text,
        replyToSender: replyContext?.isBuddy == true
            ? 'Buddy'
            : (replyContext != null ? 'Bạn' : null),
        imageBase64: imageBase64,
      ),
    );

    // Update state based on current step.
    var sendAsFreeChat = false;
    if (_currentStep == 'ASK_BUDGET') {
      final amount = parseBudgetText(clean);
      if (amount != null) {
        _dailyBudget = amount;
        _currentStep = 'ASK_PLAN';
      } else {
        // Not a clear amount: the local step is HELD with no budget set
        // (nothing is defaulted or guessed) and the text goes to the server as
        // ordinary chat (contract step FREE_CHAT), not as a budget answer that
        // would only repeat the greeting.
        sendAsFreeChat = true;
      }
    } else if (_currentStep == 'ASK_PLAN') {
      _selectedPlan = clean;
      _currentStep = 'ASK_DETAILS';
    } else if (_currentStep == 'ASK_DETAILS') {
      _selectedSubOption = clean;
      _currentStep = 'SUGGEST_ITINERARY';
    }

    _isThinking = true;
    _processingNoticeIndex = null;
    notifyListeners();

    // Start a 20-second timer: if Gemini hasn't replied yet, show a progress
    // notice — but do NOT cancel the in-flight HTTP request.
    _thinkingTimer?.cancel();
    _thinkingTimer = Timer(const Duration(seconds: 20), () {
      if (_isThinking && _isCurrent(owner, epoch)) {
        final notice = BuddyChatMessage(
          sender: 'buddy',
          text: '⏳ Buddy vẫn đang xử lý tin nhắn và sẽ thông báo ngay khi xử lý xong...',
          timestamp: DateTime.now(),
        );
        _messages.add(notice);
        _processingNoticeIndex = _messages.length - 1;
        notifyListeners();
      }
    });

    try {
      final buddyReply = await _repo.sendMessage(
        userId: owner,
        message: clean,
        // What the SERVER is told for THIS message: the (updated) step, or
        // FREE_CHAT for text that is not a budget answer.
        currentStep: sendAsFreeChat ? 'FREE_CHAT' : _currentStep,
        dailyBudget: _dailyBudget,
        selectedPlan: _selectedPlan,
        selectedSubOption: _selectedSubOption,
        history: List<BuddyChatMessage>.of(_messages),
        imageBase64: imageBase64,
        replyToText: replyContext?.text,
      );
      if (!_isCurrent(owner, epoch)) return; // account changed: drop the reply

      _thinkingTimer?.cancel();
      _thinkingTimer = null;

      // Replace the pending-notice message with the real reply (if shown).
      if (_processingNoticeIndex != null &&
          _processingNoticeIndex! < _messages.length) {
        _messages[_processingNoticeIndex!] = buddyReply;
        _processingNoticeIndex = null;
      } else {
        _messages.add(buddyReply);
      }

      if (buddyReply.itinerary != null) {
        _currentStep = 'COMPLETED';
      }
    } catch (e) {
      if (!_isCurrent(owner, epoch)) return;
      _thinkingTimer?.cancel();
      _thinkingTimer = null;

      final errorMsg = BuddyChatMessage(
        sender: 'buddy',
        text: '😔 Buddy gặp sự cố kết nối. Vui lòng thử lại nhé!',
        timestamp: DateTime.now(),
      );
      if (_processingNoticeIndex != null &&
          _processingNoticeIndex! < _messages.length) {
        _messages[_processingNoticeIndex!] = errorMsg;
        _processingNoticeIndex = null;
      } else {
        _messages.add(errorMsg);
      }
    } finally {
      if (_isCurrent(owner, epoch)) {
        _isThinking = false;
        _saveToLocalDisk();
        notifyListeners();
      }
    }
  }

  Future<void> recommendGroupActivities({
    required int budget,
    required int groupSize,
    required String setting,
    String? preferences,
  }) async {
    final owner = _syncOwner();
    if (owner == null) return;
    final epoch = _epoch;
    final settingLabel = setting == 'INDOOR'
        ? 'Trong nhà'
        : (setting == 'OUTDOOR' ? 'Ngoài trời' : 'Linh hoạt');
    _messages.add(
      BuddyChatMessage(
        sender: 'user',
        text:
            '🎯 Gợi ý chuỗi hoạt động nhóm $groupSize người ($settingLabel) trong ngân sách $budgetđ${preferences != null && preferences.trim().isNotEmpty ? ' • $preferences' : ''}',
        timestamp: DateTime.now(),
      ),
    );

    _isThinking = true;
    notifyListeners();

    try {
      final reply = await _repo.recommendActivities(
        userId: owner,
        budget: budget,
        groupSize: groupSize,
        setting: setting,
        preferences: preferences,
      );
      if (!_isCurrent(owner, epoch)) return;
      _messages.add(reply);
      _currentStep = 'COMPLETED';
    } catch (_) {
      if (!_isCurrent(owner, epoch)) return;
      _messages.add(
        BuddyChatMessage(
          sender: 'buddy',
          text: '😔 Buddy gặp sự cố khi gợi ý hoạt động nhóm. Vui lòng thử lại nhé!',
          timestamp: DateTime.now(),
        ),
      );
    } finally {
      if (_isCurrent(owner, epoch)) {
        _isThinking = false;
        _saveToLocalDisk();
        notifyListeners();
      }
    }
  }

  /// Called with the owner, the action and the validated result after a
  /// confirmed success (the app refreshes the authoritative data).
  void Function(int owner, BuddyActionData action, Map<String, dynamic> result)?
  onActionConfirmed;

  /// Adds a Buddy note to the conversation of [owner] (only while that account
  /// and generation are still current) and persists it.
  void _note(int owner, int epoch, String text) {
    if (!_isCurrent(owner, epoch)) return;
    _messages.add(
      BuddyChatMessage(sender: 'buddy', text: text, timestamp: DateTime.now()),
    );
    _saveToLocalDisk();
    notifyListeners();
  }

  // ------------------------------------------------ reviewed expense proposals
  /// A CREATE_TRANSACTION proposal is reviewed in the ordinary expense form. The
  /// submitted marker is persisted BEFORE the form's single transaction POST;
  /// false (not stored / already used) means nothing may be sent.
  Future<bool> beginReviewedSubmit(BuddyActionData action) async {
    final owner = _syncOwner();
    if (owner == null || !action.needsReview) return false;
    if (action.isExecuted || action.isSubmitted) return false;
    final epoch = _epoch;
    action.isSubmitted = true;
    notifyListeners();
    final stored = await _persist(owner);
    if (!stored || !_isCurrent(owner, epoch)) {
      action.isSubmitted = false;
      if (_isCurrent(owner, epoch)) notifyListeners();
      return false;
    }
    return true;
  }

  /// Result of the form's POST: [transactionId] = confirmed (recorded);
  /// [rejected] = the server definitely refused (not applied: usable again);
  /// neither = unknown outcome (the action stays submitted and blocked).
  Future<void> finishReviewedSubmit(
    BuddyActionData action, {
    int? transactionId,
    bool rejected = false,
  }) async {
    final owner = _ownerId;
    if (owner == null) return;
    if (transactionId != null) {
      action.isExecuted = true;
      action.resourceId = transactionId;
      _note(owner, _epoch, '🎉 Đã lưu chi tiêu sau khi bạn xem lại.');
    } else if (rejected) {
      action.isSubmitted = false;
    }
    await _saveToLocalDisk();
    notifyListeners();
  }

  Future<bool> executeAction(BuddyActionData action) async {
    final owner = _syncOwner();
    if (owner == null) return false;
    // Entry barrier against duplicate confirmation: an action that is already
    // submitted (outcome known or not) is never dispatched again.
    if (action.isExecuted || action.isSubmitted) return false;
    // Unsupported / review-only types are never sent to the execute endpoint.
    if (!action.canExecuteDirectly) return false;
    // An Event-budget proposal must be complete and valid (no server defaults).
    if (action.actionType == 'CREATE_EVENT_BUDGET' &&
        BuddyEventBudgetPreview.tryParse(action.payload) == null) {
      return false;
    }
    final epoch = _epoch;

    // 1. Record "submitted" and persist it BEFORE dispatching.
    action.isSubmitted = true;
    notifyListeners();
    final stored = await _persist(owner);
    if (!stored || !_isCurrent(owner, epoch)) {
      // Not persisted (or the account left first): nothing was dispatched, so
      // the proposal is still a fresh one. Roll the marker back everywhere.
      action.isSubmitted = false;
      if (_isCurrent(owner, epoch)) {
        notifyListeners();
      } else {
        await _mutateStoredAction(
          owner,
          action.id,
          (j) => j['isSubmitted'] = false,
        );
      }
      return false;
    }

    // 2. Dispatch exactly once. An exception or a non-success answer is NOT
    // proof that nothing happened (timeouts, logout and account switches are
    // not failures): the action stays submitted and non-executable.
    Map<String, dynamic> res;
    try {
      res = await _repo.executeAction(
        userId: owner,
        actionType: action.actionType,
        payload: action.payload,
      );
    } catch (_) {
      // Unknown outcome: stays submitted and non-executable.
      _note(
        owner,
        epoch,
        'Chưa xác định hành động đã được thực hiện hay chưa. Hãy kiểm tra danh sách sự kiện; Buddy sẽ không tự gửi lại.',
      );
      return false;
    }
    if (res['success'] != true) {
      // A definite "not done" answer is shown, never reported as success. The
      // submitted marker stays (nothing is retried automatically).
      _note(
        owner,
        epoch,
        'Hành động không được thực hiện: ${res['message']?.toString() ?? 'máy chủ từ chối'}',
      );
      return false;
    }

    // 3. Known success: record it under the ORIGINAL owner.
    action.isExecuted = true;
    final rid = res['eventId'];
    if (rid is int) action.resourceId = rid;
    onActionConfirmed?.call(owner, action, res);
    final text =
        '🎉 Đã thực hiện thành công: ${res['message']?.toString() ?? action.description}';
    // Memory holds this account's conversation either because it never left
    // (same epoch) or because it came back and its history was restored: in
    // both cases update the in-memory copy (a stale unresolved copy would
    // otherwise overwrite the stored completion on the next snapshot).
    final inMemory =
        _ownerId == owner && _messages.any((m) => m.action?.id == action.id);
    if (_isCurrent(owner, epoch) || inMemory) {
      for (final m in _messages) {
        final a = m.action;
        if (a != null && a.id == action.id) {
          a.isExecuted = true;
          a.isSubmitted = true;
        }
      }
      _messages.add(
        BuddyChatMessage(
          sender: 'buddy',
          text: text,
          timestamp: DateTime.now(),
        ),
      );
      _saveToLocalDisk();
      notifyListeners();
    } else {
      await _mutateStoredAction(owner, action.id, (j) {
        j['isExecuted'] = true;
        j['isSubmitted'] = true;
      }, appendBuddyText: text);
    }
    return true;
  }

  // --- Tier 2 Persistence: Local Disk Cache via SharedPreferences ---

  /// Runs [op] for [key] strictly after every earlier operation for [key].
  Future<T> _ordered<T>(String key, Future<T> Function() op) {
    final previous = _ioTail[key] ?? Future<void>.value();
    final result = previous.then((_) => op());
    final tail = result.then<void>((_) {}, onError: (_) {});
    _ioTail[key] = tail;
    tail.whenComplete(() {
      if (identical(_ioTail[key], tail)) _ioTail.remove(key);
    });
    return result;
  }

  Future<void> _drain(String key) => _ioTail[key] ?? Future<void>.value();

  /// Saves the in-memory conversation under its OWNER's key. The key and the
  /// payload are computed synchronously, before any await, so a later account
  /// change cannot redirect the write.
  Future<bool> _saveToLocalDisk() async {
    final owner = _ownerId;
    if (owner == null) return false; // never persist under a fallback identity
    return _persist(owner);
  }

  /// Issues an ordered snapshot of the current memory for [owner]. Completes
  /// with true only when the storage write reported success.
  Future<bool> _persist(int owner) {
    _memRev++;
    final key = _keyFor(owner);
    final todayStr = DateTime.now().toIso8601String().substring(0, 10);
    final payload = jsonEncode({
      'ownerId': owner, // history is only ever restored for this account
      'sessionDate': todayStr,
      'currentStep': _currentStep,
      'dailyBudget': _dailyBudget,
      'selectedPlan': _selectedPlan,
      'selectedSubOption': _selectedSubOption,
      'messages': _messages.map((m) => m.toJson()).toList(),
    });
    return _ordered<bool>(key, () async {
      try {
        final prefs = await SharedPreferences.getInstance();
        return await prefs.setString(key, payload);
      } catch (_) {
        return false;
      }
    });
  }

  /// Read-modify-write of one stored action under its original owner (used to
  /// record a late result for an account that has since left memory). Ordered
  /// with every other operation for that key. Returns true when applied.
  Future<bool> _mutateStoredAction(
    int owner,
    String actionId,
    void Function(Map<String, dynamic> action) mutate, {
    String? appendBuddyText,
  }) {
    final key = _keyFor(owner);
    return _ordered<bool>(key, () async {
      try {
        final prefs = await SharedPreferences.getInstance();
        final raw = prefs.getString(key);
        if (raw == null) return false;
        final map = jsonDecode(raw) as Map<String, dynamic>;
        if ((map['ownerId'] as num?)?.toInt() != owner) return false;
        final msgs = (map['messages'] as List<dynamic>?) ?? const [];
        var found = false;
        for (final m in msgs) {
          final a = (m as Map<String, dynamic>)['action'];
          if (a is Map<String, dynamic> && a['id'] == actionId) {
            mutate(a);
            found = true;
          }
        }
        if (!found) return false;
        if (appendBuddyText != null) {
          msgs.add(
            BuddyChatMessage(
              sender: 'buddy',
              text: appendBuddyText,
              timestamp: DateTime.now(),
            ).toJson(),
          );
        }
        return await prefs.setString(key, jsonEncode(map));
      } catch (_) {
        return false;
      }
    });
  }

  Future<void> _loadFromLocalDisk(int owner, int epoch) async {
    try {
      final key = _keyFor(owner);
      final startRev = _memRev;
      final raw = await _ordered<String?>(key, () async {
        final prefs = await SharedPreferences.getInstance();
        return prefs.getString(key);
      });
      if (raw == null) return;

      final map = jsonDecode(raw) as Map<String, dynamic>;
      // Legacy entries (written by the old fallback-to-user-1 code) carry no
      // owner and cannot be attributed to any account: never import them.
      if ((map['ownerId'] as num?)?.toInt() != owner) return;
      final sessionDate = map['sessionDate']?.toString();
      final todayStr = DateTime.now().toIso8601String().substring(0, 10);

      // Same-day recovery
      if (sessionDate == todayStr) {
        // Never apply to another owner, nor over memory that is newer than
        // this read (a snapshot was issued while the read was pending).
        if (!_isCurrent(owner, epoch) || _memRev != startRev) return;
        _currentStep = map['currentStep']?.toString() ?? 'ASK_BUDGET';
        _dailyBudget = (map['dailyBudget'] as num?)?.toInt();
        _selectedPlan = map['selectedPlan']?.toString();
        _selectedSubOption = map['selectedSubOption']?.toString();

        final rawMsgs = map['messages'] as List<dynamic>?;
        if (rawMsgs != null && rawMsgs.isNotEmpty) {
          _messages.clear();
          for (final item in rawMsgs) {
            _messages.add(
              BuddyChatMessage.fromJson(item as Map<String, dynamic>),
            );
          }
          notifyListeners();
        }
      } else {
        // Sang ngày mới -> Xóa cache cũ (this owner's, and only if it is still
        // exactly the expired entry that was read: a newer save is never erased).
        await _ordered<void>(key, () async {
          final prefs = await SharedPreferences.getInstance();
          if (prefs.getString(key) == raw) await prefs.remove(key);
        });
      }
    } catch (_) {}
  }

  /// Exact amount grammar for the conversational budget: a plain whole number
  /// (200000), or a number with ONE unit: k / nghìn / ngàn (x1,000) or tr /
  /// triệu / m (x1,000,000), optionally with a decimal part (40.5k, 1.5 triệu).
  /// Anything else (grouping dots, signs, exponents, words, a result that is not
  /// a whole number of dong) is not an amount (null): characters are never
  /// stripped and nothing is defaulted.
  static int? parseBudgetText(String text) {
    final s = text.trim().toLowerCase();
    final m = RegExp(r'^(\d+)(?:\.(\d+))?\s*(k|nghìn|ngàn|tr|triệu|m)?$')
        .firstMatch(s);
    if (m == null) return null;
    final whole = m.group(1)!;
    final frac = m.group(2);
    final unit = m.group(3);
    if (unit == null) {
      if (frac != null) return null; // 200.5 without a unit is ambiguous
      final r = VndAmount.parse(whole);
      return r.isValid ? r.value : null;
    }
    final mult = (unit == 'k' || unit == 'nghìn' || unit == 'ngàn')
        ? 1000
        : 1000000;
    // Exact: whole*mult + frac*mult/10^len(frac), which must be an integer.
    final fracDigits = frac ?? '';
    final scale = BigInt.from(10).pow(fracDigits.length);
    final numerator = BigInt.parse(whole + fracDigits) * BigInt.from(mult);
    if (numerator % scale != BigInt.zero) return null;
    final value = numerator ~/ scale;
    if (value <= BigInt.zero || value > BigInt.from(VndAmount.maxSafe)) {
      return null;
    }
    return value.toInt();
  }

  @override
  void dispose() {
    _thinkingTimer?.cancel();
    super.dispose();
  }
}
