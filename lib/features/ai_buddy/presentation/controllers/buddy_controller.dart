import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../data/models/buddy_chat_message.dart';
import '../../domain/repos/buddy_repo.dart';

class BuddyController extends ChangeNotifier {
  final BuddyRepo _repo;
  final int? Function() _getUserId;

  bool _isOpen = false;
  bool _isThinking = false;
  bool _isInitialized = false;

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

  BuddyController({
    required BuddyRepo repo,
    required int? Function() getUserId,
  })  : _repo = repo, // ignore: prefer_initializing_formals
        _getUserId = getUserId; // ignore: prefer_initializing_formals

  bool get isOpen => _isOpen;
  bool get isThinking => _isThinking;
  BuddyChatMessage? get replyingToMessage => _replyingToMessage;
  List<BuddyChatMessage> get messages => List.unmodifiable(_messages);
  String get currentStep => _currentStep;
  int? get dailyBudget => _dailyBudget;

  int get _userId => _getUserId() ?? 1;

  void setReplyingTo(BuddyChatMessage? msg) {
    _replyingToMessage = msg;
    notifyListeners();
  }

  void cancelReplying() {
    _replyingToMessage = null;
    notifyListeners();
  }

  Future<void> initSession() async {
    if (_isInitialized) return;
    _isInitialized = true;
    await _loadFromLocalDisk();
    if (_messages.isEmpty) {
      _startFreshGreeting();
    }
  }

  void openChat() {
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

    _messages.add(BuddyChatMessage(
      sender: 'buddy',
      text: 'Chào bạn! Hôm nay hãy để Buddy cùng bạn lên kế hoạch chi tiêu thật hợp lý nhé. ✨\n\nBudget dự tính cho ngày hôm nay của bạn là bao nhiêu?',
      timestamp: DateTime.now(),
      quickOptions: const ['50.000đ', '100.000đ', '200.000đ', '500.000đ', '1.000.000đ'],
    ));
    _saveToLocalDisk();
    notifyListeners();
  }

  Future<void> resetSession() async {
    _thinkingTimer?.cancel();
    _thinkingTimer = null;
    _processingNoticeIndex = null;
    _replyingToMessage = null;
    _startFreshGreeting();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('buddy_session_user_$_userId');
  }

  Future<void> sendUserMessage(String text, {String? imageBase64}) async {
    final clean = text.trim();
    if (clean.isEmpty && (imageBase64 == null || imageBase64.isEmpty)) return;

    // Capture reply context if active
    final replyContext = _replyingToMessage;
    _replyingToMessage = null; // reset active reply

    // 1. Add User message to RAM
    _messages.add(BuddyChatMessage(
      sender: 'user',
      text: clean.isNotEmpty ? clean : (imageBase64 != null ? '📷 Đã gửi một hình ảnh' : ''),
      timestamp: DateTime.now(),
      replyToText: replyContext?.text,
      replyToSender: replyContext?.isBuddy == true ? 'Buddy' : (replyContext != null ? 'Bạn' : null),
      imageBase64: imageBase64,
    ));

    // Update state based on current step
    if (_currentStep == 'ASK_BUDGET') {
      _dailyBudget = _parseAmount(clean);
      _currentStep = 'ASK_PLAN';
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
      if (_isThinking) {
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
        userId: _userId,
        message: clean,
        currentStep: _currentStep,
        dailyBudget: _dailyBudget,
        selectedPlan: _selectedPlan,
        selectedSubOption: _selectedSubOption,
        history: _messages,
        imageBase64: imageBase64,
        replyToText: replyContext?.text,
      );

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
      _isThinking = false;
      _saveToLocalDisk();
      notifyListeners();
    }
  }

  Future<void> recommendGroupActivities({
    required int budget,
    required int groupSize,
    required String setting,
    String? preferences,
  }) async {
    final settingLabel = setting == 'INDOOR'
        ? 'Trong nhà'
        : (setting == 'OUTDOOR' ? 'Ngoài trời' : 'Linh hoạt');
    _messages.add(BuddyChatMessage(
      sender: 'user',
      text: '🎯 Gợi ý chuỗi hoạt động nhóm $groupSize người ($settingLabel) trong ngân sách $budgetđ${preferences != null && preferences.trim().isNotEmpty ? ' • $preferences' : ''}',
      timestamp: DateTime.now(),
    ));

    _isThinking = true;
    notifyListeners();

    try {
      final reply = await _repo.recommendActivities(
        userId: _userId,
        budget: budget,
        groupSize: groupSize,
        setting: setting,
        preferences: preferences,
      );
      _messages.add(reply);
      _currentStep = 'COMPLETED';
    } catch (_) {
      _messages.add(BuddyChatMessage(
        sender: 'buddy',
        text: '😔 Buddy gặp sự cố khi gợi ý hoạt động nhóm. Vui lòng thử lại nhé!',
        timestamp: DateTime.now(),
      ));
    } finally {
      _isThinking = false;
      _saveToLocalDisk();
      notifyListeners();
    }
  }

  Future<bool> executeAction(BuddyActionData action) async {
    try {
      final res = await _repo.executeAction(
        userId: _userId,
        actionType: action.actionType,
        payload: action.payload,
      );

      if (res['success'] == true) {
        action.isExecuted = true;
        _messages.add(BuddyChatMessage(
          sender: 'buddy',
          text: '🎉 Đã thực hiện thành công: ${res['message']?.toString() ?? action.description}',
          timestamp: DateTime.now(),
        ));
        _saveToLocalDisk();
        notifyListeners();
        return true;
      }
    } catch (_) {}
    return false;
  }

  // --- Tier 2 Persistence: Local Disk Cache via SharedPreferences ---
  Future<void> _saveToLocalDisk() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final todayStr = DateTime.now().toIso8601String().substring(0, 10);
      final data = {
        'sessionDate': todayStr,
        'currentStep': _currentStep,
        'dailyBudget': _dailyBudget,
        'selectedPlan': _selectedPlan,
        'selectedSubOption': _selectedSubOption,
        'messages': _messages.map((m) => m.toJson()).toList(),
      };
      await prefs.setString('buddy_session_user_$_userId', jsonEncode(data));
    } catch (_) {}
  }

  Future<void> _loadFromLocalDisk() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('buddy_session_user_$_userId');
      if (raw == null) return;

      final map = jsonDecode(raw) as Map<String, dynamic>;
      final sessionDate = map['sessionDate']?.toString();
      final todayStr = DateTime.now().toIso8601String().substring(0, 10);

      // Same-day recovery
      if (sessionDate == todayStr) {
        _currentStep = map['currentStep']?.toString() ?? 'ASK_BUDGET';
        _dailyBudget = (map['dailyBudget'] as num?)?.toInt();
        _selectedPlan = map['selectedPlan']?.toString();
        _selectedSubOption = map['selectedSubOption']?.toString();

        final rawMsgs = map['messages'] as List<dynamic>?;
        if (rawMsgs != null && rawMsgs.isNotEmpty) {
          _messages.clear();
          for (final item in rawMsgs) {
            _messages.add(BuddyChatMessage.fromJson(item as Map<String, dynamic>));
          }
          notifyListeners();
        }
      } else {
        // Sang ngày mới -> Xóa cache cũ
        await prefs.remove('buddy_session_user_$_userId');
      }
    } catch (_) {}
  }

  int _parseAmount(String text) {
    final s = text.toLowerCase().replaceAll(RegExp(r'[^0-9km.]'), '');
    try {
      if (s.contains('tr') || s.contains('m')) {
        final val = double.parse(s.replaceAll(RegExp(r'[^0-9.]'), ''));
        return (val * 1000000).toInt();
      }
      if (s.contains('k')) {
        final val = double.parse(s.replaceAll(RegExp(r'[^0-9.]'), ''));
        return (val * 1000).toInt();
      }
      return int.parse(s.replaceAll(RegExp(r'[^0-9]'), ''));
    } catch (_) {
      return 200000;
    }
  }

  @override
  void dispose() {
    _thinkingTimer?.cancel();
    super.dispose();
  }
}

