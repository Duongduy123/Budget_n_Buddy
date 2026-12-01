import 'dart:math';

import '../../core/utils/exact_json.dart';
import '../../core/utils/vnd_amount.dart';

/// Resolution state of a persisted own-wallet transfer intent.
enum TransferOpState {
  /// Possibly sent; the outcome is unknown. Recovery = resend the IDENTICAL
  /// request with the SAME key.
  unresolved,

  /// The server answered 409: the key was already used for a different
  /// payload. A client bug; never fixed by minting a new key.
  conflict,

  /// The transfer is CONFIRMED (the server returned both wallets) but the
  /// stored record could not be removed. Terminal: it is never sent again; only
  /// its storage cleanup is retried. It still blocks a NEW transfer so the
  /// record is never lost.
  confirmed,
}

/// One own-wallet transfer intent: an immutable payload bound to one
/// idempotency key, owned by one account. Small, transfer-specific (not a
/// general journal). The key is generated once per intent and never replaced.
class WalletTransferOperation {
  static const int maxKeyLength = 100; // backend limit (clarification B1)
  static final RegExp _keyShape = RegExp(r'^[A-Za-z0-9-]{1,100}$');

  final String key;
  final int userId;
  final int fromWalletId;
  final int toWalletId;
  final int amount;
  final int createdAtMs;
  final TransferOpState state;

  const WalletTransferOperation({
    required this.key,
    required this.userId,
    required this.fromWalletId,
    required this.toWalletId,
    required this.amount,
    required this.createdAtMs,
    this.state = TransferOpState.unresolved,
  });

  static bool validId(Object? v) => v is int && v > 0 && v <= VndAmount.maxSafe;

  /// A fresh intent with a new random key (128 bits as hex, 35 characters).
  /// Throws [ArgumentError] for an invalid owner, wallet pair or amount.
  factory WalletTransferOperation.create({
    required int userId,
    required int fromWalletId,
    required int toWalletId,
    required int amount,
    Random? random,
    DateTime? now,
  }) {
    VndAmount.requireValid(amount, name: 'amount');
    if (!validId(userId)) {
      throw ArgumentError.value(userId, 'userId', 'must be a positive id');
    }
    if (!validId(fromWalletId) || !validId(toWalletId)) {
      throw ArgumentError('wallet ids must be positive server ids');
    }
    if (fromWalletId == toWalletId) {
      throw ArgumentError('source and destination wallets must differ');
    }
    final rnd = random ?? Random.secure();
    final hex = List.generate(
      16,
      (_) => rnd.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    return WalletTransferOperation(
      key: 'wt-$hex',
      userId: userId,
      fromWalletId: fromWalletId,
      toWalletId: toWalletId,
      amount: amount,
      createdAtMs: (now ?? DateTime.now()).millisecondsSinceEpoch,
    );
  }

  WalletTransferOperation withState(TransferOpState s) =>
      WalletTransferOperation(
        key: key,
        userId: userId,
        fromWalletId: fromWalletId,
        toWalletId: toWalletId,
        amount: amount,
        createdAtMs: createdAtMs,
        state: s,
      );

  Map<String, dynamic> toJson() => {
    'v': 1,
    'key': key,
    'userId': userId,
    'fromWalletId': fromWalletId,
    'toWalletId': toWalletId,
    'amount': amount,
    'createdAtMs': createdAtMs,
    'state': state.name,
  };

  /// Decodes STORED text with the exact-number parser (a normal decoder turns
  /// `1e3` or `9007199254740990.5` into a valid-looking integer on Web) and
  /// validates the record. Null for anything malformed; never repaired.
  static WalletTransferOperation? fromRawJson(String raw) {
    try {
      return fromJson(ExactJson.decode(raw));
    } catch (_) {
      return null;
    }
  }

  /// Strict decoding of an already-decoded value: anything malformed (including
  /// an [InexactJsonNumber] marker or a non-integer) returns null.
  static WalletTransferOperation? fromJson(Object? raw) {
    if (raw is! Map<String, dynamic>) return null;
    final key = raw['key'];
    final amount = raw['amount'];
    final state = TransferOpState.values.where((s) => s.name == raw['state']);
    if (raw['v'] != 1 ||
        key is! String ||
        !_keyShape.hasMatch(key) ||
        !validId(raw['userId']) ||
        !validId(raw['fromWalletId']) ||
        !validId(raw['toWalletId']) ||
        raw['fromWalletId'] == raw['toWalletId'] ||
        amount is! int ||
        !VndAmount.isValidAmount(amount) ||
        raw['createdAtMs'] is! int ||
        state.isEmpty) {
      return null;
    }
    return WalletTransferOperation(
      key: key,
      userId: raw['userId'] as int,
      fromWalletId: raw['fromWalletId'] as int,
      toWalletId: raw['toWalletId'] as int,
      amount: amount,
      createdAtMs: raw['createdAtMs'] as int,
      state: state.first,
    );
  }
}
