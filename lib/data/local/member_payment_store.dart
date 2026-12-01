import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/member_payment.dart';

/// What reading the owner's stored payment intents found.
class PaymentLoad {
  /// Valid intents owned by this account.
  final List<PaymentIntent> ops;

  /// True when something stored under this account could not be trusted or the
  /// storage could not be read. Such data is never repaired or overwritten and
  /// blocks NEW payments (an unknown intent may exist).
  final bool unreadable;
  const PaymentLoad(this.ops, {this.unreadable = false});
}

enum PaymentCreate { created, exists, failed }

/// Account-scoped persistence of payment intents, one record per owner + key
/// (a payment is persisted BEFORE it is sent). Every change is conditional on
/// the record identity (the idempotency key).
abstract class MemberPaymentStore {
  Future<PaymentLoad> read(int userId);

  /// Stores [op] only if no record with its key exists.
  Future<PaymentCreate> create(PaymentIntent op);

  /// Rewrites ONLY an existing record with the same key. True on success.
  Future<bool> update(PaymentIntent op);

  /// Removes the record ONLY if it holds [key]. True when it is gone.
  Future<bool> clear(int userId, String key);
}

class SharedPrefsMemberPaymentStore implements MemberPaymentStore {
  Future<void> _tail = Future<void>.value();

  static String prefixFor(int userId) => 'member_payment_u${userId}_';
  static String keyFor(int userId, String key) => '${prefixFor(userId)}$key';

  Future<T> _ordered<T>(Future<T> Function() op) {
    final result = _tail.then((_) => op());
    _tail = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  Future<PaymentLoad> _readNow(int userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final prefix = prefixFor(userId);
      final ops = <PaymentIntent>[];
      var bad = false;
      for (final k in prefs.getKeys().where((k) => k.startsWith(prefix))) {
        final stored = prefs.get(k);
        final op = stored is String ? PaymentIntent.fromRawJson(stored) : null;
        if (op != null && op.userId == userId && keyFor(userId, op.key) == k) {
          ops.add(op);
        } else {
          bad = true;
        }
      }
      ops.sort((a, b) => a.createdAtMs.compareTo(b.createdAtMs));
      return PaymentLoad(ops, unreadable: bad);
    } catch (_) {
      return const PaymentLoad([], unreadable: true);
    }
  }

  @override
  Future<PaymentLoad> read(int userId) => _ordered(() => _readNow(userId));

  @override
  Future<PaymentCreate> create(PaymentIntent op) => _ordered(() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final k = keyFor(op.userId, op.key);
      if (prefs.containsKey(k)) return PaymentCreate.exists;
      return await prefs.setString(k, jsonEncode(op.toJson()))
          ? PaymentCreate.created
          : PaymentCreate.failed;
    } catch (_) {
      return PaymentCreate.failed;
    }
  });

  @override
  Future<bool> update(PaymentIntent op) => _ordered(() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final k = keyFor(op.userId, op.key);
      final stored = prefs.get(k);
      final cur = stored is String ? PaymentIntent.fromRawJson(stored) : null;
      if (cur == null || cur.key != op.key || cur.userId != op.userId) {
        return false;
      }
      return await prefs.setString(k, jsonEncode(op.toJson()));
    } catch (_) {
      return false;
    }
  });

  @override
  Future<bool> clear(int userId, String key) => _ordered(() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final k = keyFor(userId, key);
      if (!prefs.containsKey(k)) return true;
      final stored = prefs.get(k);
      final cur = stored is String ? PaymentIntent.fromRawJson(stored) : null;
      if (cur == null || cur.key != key || cur.userId != userId) {
        return true; // not our record: nothing of ours to remove
      }
      return await prefs.remove(k);
    } catch (_) {
      return false;
    }
  });
}

/// Non-durable store (tests and the default when none is supplied).
class InMemoryMemberPaymentStore implements MemberPaymentStore {
  final Map<String, PaymentIntent> _ops = {};
  bool failSaves = false;
  bool failClears = false;
  bool unreadable = false;

  String _k(int u, String key) => '$u/$key';

  @override
  Future<PaymentLoad> read(int userId) async {
    final ops = _ops.values.where((o) => o.userId == userId).toList()
      ..sort((a, b) => a.createdAtMs.compareTo(b.createdAtMs));
    return PaymentLoad(ops, unreadable: unreadable);
  }

  @override
  Future<PaymentCreate> create(PaymentIntent op) async {
    if (_ops.containsKey(_k(op.userId, op.key))) return PaymentCreate.exists;
    if (failSaves) return PaymentCreate.failed;
    _ops[_k(op.userId, op.key)] = op;
    return PaymentCreate.created;
  }

  @override
  Future<bool> update(PaymentIntent op) async {
    if (failSaves || !_ops.containsKey(_k(op.userId, op.key))) return false;
    _ops[_k(op.userId, op.key)] = op;
    return true;
  }

  @override
  Future<bool> clear(int userId, String key) async {
    if (!_ops.containsKey(_k(userId, key))) return true;
    if (failClears) return false;
    _ops.remove(_k(userId, key));
    return true;
  }
}
