import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../core/utils/exact_json.dart';
import '../../core/utils/vnd_amount.dart';

/// A manual savings goal. It lives only on this device, under one account's key:
/// it is neither wallet-backed money nor synchronized.
class SavingsGoal {
  final String title;
  final int target; // whole VND, > 0
  final int saved; // whole VND, >= 0
  const SavingsGoal({
    required this.title,
    required this.target,
    required this.saved,
  });
}

enum SavingsLoadStatus { absent, found, unreadable }

class SavingsLoad {
  final SavingsLoadStatus status;
  final SavingsGoal? goal;
  const SavingsLoad(this.status, [this.goal]);
}

/// Account-scoped local storage of the manual savings goal. Writes run strictly
/// in issue order; a failed write is reported (never swallowed); stored text is
/// decoded with the exact-number parser, so a token such as `1e3` is untrusted
/// and never rewritten into a different amount.
class SavingsGoalStore {
  Future<void> _tail = Future<void>.value();

  static String keyFor(int userId) => 'bb_savings_goal_$userId';

  Future<T> _ordered<T>(Future<T> Function() op) {
    final result = _tail.then((_) => op());
    _tail = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  Future<SavingsLoad> load(int userId) => _ordered(() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(keyFor(userId));
      if (raw == null) return const SavingsLoad(SavingsLoadStatus.absent);
      final d = ExactJson.decode(raw);
      if (d is! Map<String, dynamic>) {
        return const SavingsLoad(SavingsLoadStatus.unreadable);
      }
      final title = d['title'];
      final target = d['target'];
      final saved = d['saved'];
      if (title is! String ||
          target is! int ||
          !VndAmount.isValidAmount(target) ||
          saved is! int ||
          !VndAmount.isValidAmount(saved, allowZero: true)) {
        return const SavingsLoad(SavingsLoadStatus.unreadable);
      }
      return SavingsLoad(
        SavingsLoadStatus.found,
        SavingsGoal(title: title, target: target, saved: saved),
      );
    } catch (_) {
      return const SavingsLoad(SavingsLoadStatus.unreadable);
    }
  });

  /// True only when the device confirmed the write.
  Future<bool> save(int userId, SavingsGoal goal) {
    final payload = jsonEncode({
      'title': goal.title,
      'target': goal.target,
      'saved': goal.saved,
    });
    return _ordered(() async {
      try {
        final prefs = await SharedPreferences.getInstance();
        return await prefs.setString(keyFor(userId), payload);
      } catch (_) {
        return false;
      }
    });
  }
}
