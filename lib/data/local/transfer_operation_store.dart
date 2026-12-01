import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/wallet_transfer_operation.dart';

/// What a read of the owner's stored operation found.
enum TransferLoadStatus {
  /// Nothing is stored for this account.
  absent,

  /// A valid record owned by this account.
  found,

  /// Something is stored but cannot be trusted (malformed, inexact number,
  /// foreign owner) or the storage could not be read. It is NEVER treated as
  /// "no operation": an unknown intent must not be overwritten.
  unreadable,
}

class TransferLoad {
  final TransferLoadStatus status;
  final WalletTransferOperation? op;
  const TransferLoad._(this.status, this.op);
  const TransferLoad.absent() : this._(TransferLoadStatus.absent, null);
  const TransferLoad.unreadable() : this._(TransferLoadStatus.unreadable, null);
  TransferLoad.found(WalletTransferOperation op)
    : this._(TransferLoadStatus.found, op);
}

/// Outcome of creating a new record.
enum TransferCreate {
  /// Stored.
  created,

  /// A record (valid or not) is already stored: nothing was overwritten.
  exists,

  /// The write failed or the storage was unavailable: nothing was stored.
  failed,
}

/// Account-scoped persistence of the (at most one) unresolved own-wallet
/// transfer per user. A record survives logout, account switching and restart;
/// it is only ever read, written or removed under its owner's id. Every
/// operation is conditional on the record identity (the idempotency key).
abstract class TransferOperationStore {
  /// The owner's stored operation with an explicit absent/unreadable
  /// distinction.
  Future<TransferLoad> read(int userId);

  /// Convenience: the owner's valid record, or null (absent OR unreadable).
  Future<WalletTransferOperation?> load(int userId);

  /// Stores [op] ONLY if the account has no stored record at all.
  Future<TransferCreate> create(WalletTransferOperation op);

  /// Rewrites the record ONLY if the stored record still has [op]'s key (a
  /// delayed old state change can never replace newer same-account work).
  /// True only when the write is known to have succeeded.
  Future<bool> update(WalletTransferOperation op);

  /// Unconditional write (tests and legacy callers). True on success.
  Future<bool> save(WalletTransferOperation op);

  /// Removes the owner's record ONLY if it still holds [key]. True when the
  /// record is gone afterwards (removed, absent or someone else's newer key);
  /// false when a removal was needed and failed.
  Future<bool> clear(int userId, String key);
}

/// SharedPreferences-backed store. Operations run strictly in issue order (a
/// later save cannot be overtaken by an earlier removal, or vice versa).
class SharedPrefsTransferOperationStore implements TransferOperationStore {
  Future<void> _tail = Future<void>.value();

  static String keyFor(int userId) => 'wallet_transfer_pending_user_$userId';

  Future<T> _ordered<T>(Future<T> Function() op) {
    final result = _tail.then((_) => op());
    _tail = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  /// Reads and validates inside the ordered chain.
  Future<TransferLoad> _readNow(int userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final Object? stored = prefs.get(keyFor(userId));
      if (stored == null) return const TransferLoad.absent();
      if (stored is! String) return const TransferLoad.unreadable();
      final op = WalletTransferOperation.fromRawJson(stored);
      return (op != null && op.userId == userId)
          ? TransferLoad.found(op)
          : const TransferLoad.unreadable();
    } catch (_) {
      return const TransferLoad.unreadable();
    }
  }

  @override
  Future<TransferLoad> read(int userId) => _ordered(() => _readNow(userId));

  @override
  Future<WalletTransferOperation?> load(int userId) async =>
      (await read(userId)).op;

  Future<bool> _write(SharedPreferences prefs, WalletTransferOperation op) =>
      prefs.setString(keyFor(op.userId), jsonEncode(op.toJson()));

  @override
  Future<TransferCreate> create(WalletTransferOperation op) =>
      _ordered(() async {
        try {
          if ((await _readNow(op.userId)).status != TransferLoadStatus.absent) {
            return TransferCreate.exists;
          }
          final prefs = await SharedPreferences.getInstance();
          return await _write(prefs, op)
              ? TransferCreate.created
              : TransferCreate.failed;
        } catch (_) {
          return TransferCreate.failed;
        }
      });

  @override
  Future<bool> update(WalletTransferOperation op) => _ordered(() async {
    try {
      final cur = await _readNow(op.userId);
      if (cur.status != TransferLoadStatus.found || cur.op!.key != op.key) {
        return false;
      }
      final prefs = await SharedPreferences.getInstance();
      return await _write(prefs, op);
    } catch (_) {
      return false;
    }
  });

  @override
  Future<bool> save(WalletTransferOperation op) => _ordered(() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return await _write(prefs, op);
    } catch (_) {
      return false;
    }
  });

  @override
  Future<bool> clear(int userId, String key) => _ordered(() async {
    try {
      final cur = await _readNow(userId);
      if (cur.status != TransferLoadStatus.found || cur.op!.key != key) {
        return true; // nothing of ours is left to remove
      }
      final prefs = await SharedPreferences.getInstance();
      return await prefs.remove(keyFor(userId));
    } catch (_) {
      return false;
    }
  });
}

/// Non-durable store (tests and the default when none is supplied).
class InMemoryTransferOperationStore implements TransferOperationStore {
  final Map<int, WalletTransferOperation> _ops = {};

  /// Test hooks.
  bool failSaves = false;
  bool failClears = false;
  bool unreadable = false;

  @override
  Future<TransferLoad> read(int userId) async {
    if (unreadable) return const TransferLoad.unreadable();
    final op = _ops[userId];
    return op == null ? const TransferLoad.absent() : TransferLoad.found(op);
  }

  @override
  Future<WalletTransferOperation?> load(int userId) async => _ops[userId];

  @override
  Future<TransferCreate> create(WalletTransferOperation op) async {
    if (unreadable || _ops.containsKey(op.userId)) return TransferCreate.exists;
    if (failSaves) return TransferCreate.failed;
    _ops[op.userId] = op;
    return TransferCreate.created;
  }

  @override
  Future<bool> update(WalletTransferOperation op) async {
    if (failSaves || _ops[op.userId]?.key != op.key) return false;
    _ops[op.userId] = op;
    return true;
  }

  @override
  Future<bool> save(WalletTransferOperation op) async {
    if (failSaves) return false;
    _ops[op.userId] = op;
    return true;
  }

  @override
  Future<bool> clear(int userId, String key) async {
    if (_ops[userId]?.key != key) return true;
    if (failClears) return false;
    _ops.remove(userId);
    return true;
  }
}
