import 'dart:math';

import '../../core/utils/api_fields.dart';
import '../../core/utils/exact_json.dart';
import '../../core/utils/vnd_amount.dart';

/// Strict non-negative integer (versions, counters) within the exact range.
int _count(Map<String, dynamic> j, String key) {
  final v = j[key];
  if (v is int && v >= 0 && v <= VndAmount.maxSafe) return v;
  throw ApiDataException('$key: not a valid non-negative integer');
}

/// A debt balance (backend `DebtBalance`): who owes whom, how much is left and
/// the version a payment must quote. Validated exactly; nothing is defaulted.
class DebtBalance {
  static const int maxInstallments = 3;

  final int id;
  final int transactionId;
  final int? eventId;
  final int debtorUserId;
  final int creditorUserId;
  final int originalAmount;
  final int paidAmount;
  final int offsetAmount;
  final int legacySettledAmount;
  final int remainingAmount;
  final int paymentCount;
  final int? receivingWalletId;
  final int version;
  final int groupBudgetId;
  final String status; // OPEN | PARTIALLY_SETTLED | SETTLED

  const DebtBalance({
    required this.id,
    required this.transactionId,
    this.eventId,
    required this.debtorUserId,
    required this.creditorUserId,
    required this.originalAmount,
    required this.paidAmount,
    required this.offsetAmount,
    required this.legacySettledAmount,
    required this.remainingAmount,
    required this.paymentCount,
    this.receivingWalletId,
    required this.version,
    required this.groupBudgetId,
    required this.status,
  });

  factory DebtBalance.fromJson(Map<String, dynamic> j) {
    final original = ApiFields.money(j, 'originalAmount');
    final paid = ApiFields.money(j, 'paidAmount');
    final offset = ApiFields.money(j, 'offsetAmount');
    final legacy = ApiFields.money(j, 'legacySettledAmount');
    final remaining = ApiFields.money(j, 'remainingAmount');
    final count = _count(j, 'paymentCount');
    if (original <= 0 ||
        count > maxInstallments ||
        paid + offset + legacy + remaining != original) {
      throw const ApiDataException('debt balance is inconsistent');
    }
    final status = j['status'];
    if (status is! String ||
        !const {'OPEN', 'PARTIALLY_SETTLED', 'SETTLED'}.contains(status)) {
      throw const ApiDataException('status: unknown debt status');
    }
    return DebtBalance(
      id: ApiFields.id(j, 'id'),
      transactionId: ApiFields.id(j, 'transactionId'),
      eventId: ApiFields.optionalId(j, 'eventId'),
      debtorUserId: ApiFields.id(j, 'debtorUserId'),
      creditorUserId: ApiFields.id(j, 'creditorUserId'),
      originalAmount: original,
      paidAmount: paid,
      offsetAmount: offset,
      legacySettledAmount: legacy,
      remainingAmount: remaining,
      paymentCount: count,
      receivingWalletId: ApiFields.optionalId(j, 'receivingWalletId'),
      version: _count(j, 'version'),
      groupBudgetId: ApiFields.id(j, 'groupBudgetId'),
      status: status,
    );
  }

  bool get isSettled => remainingAmount == 0;

  /// UX validation of a payment amount for this debt (the server is the
  /// authority). Null when acceptable.
  String? validatePayment(int amount) {
    if (isSettled) return 'Khoản nợ này đã được tất toán.';
    if (!VndAmount.isValidAmount(amount)) return 'Số tiền không hợp lệ.';
    if (amount > remainingAmount) {
      return 'Số tiền vượt quá số còn nợ.';
    }
    if (paymentCount >= maxInstallments) {
      return 'Khoản nợ đã đủ $maxInstallments lần trả.';
    }
    if (paymentCount == maxInstallments - 1 && amount != remainingAmount) {
      return 'Lần trả thứ $maxInstallments phải trả hết số còn nợ.';
    }
    return null;
  }
}

/// Where a payment will land (backend `Destination`). [routingVersion] must be
/// echoed back unchanged in the payment request.
class PaymentDestination {
  final int userId;
  final String name;
  final int walletId;
  final String walletName;
  final String routingVersion;

  const PaymentDestination({
    required this.userId,
    required this.name,
    required this.walletId,
    required this.walletName,
    required this.routingVersion,
  });

  factory PaymentDestination.fromJson(
    Map<String, dynamic> j, {
    bool write = false,
  }) {
    String text(String k) {
      final v = j[k];
      if (v is String && v.isNotEmpty) return v;
      throw ApiDataException('$k: missing text', writeOutcomeUnknown: write);
    }

    return PaymentDestination(
      userId: ApiFields.id(j, 'userId', write: write),
      name: text('name'),
      walletId: ApiFields.id(j, 'walletId', write: write),
      walletName: text('walletName'),
      routingVersion: text('routingVersion'),
    );
  }
}

/// A payment receipt (backend `Receipt`). Read-only.
class PaymentReceipt {
  static const String directTransfer = 'DIRECT_TRANSFER';
  static const String debtPayment = 'DEBT_PAYMENT';

  final int id;
  final int senderUserId;
  final int recipientUserId;
  final int fromWalletId;
  final int toWalletId;
  final int amount;
  final String paymentType;
  final int? debtId;
  final int? installmentNumber;
  final DateTime createdAt;

  const PaymentReceipt({
    required this.id,
    required this.senderUserId,
    required this.recipientUserId,
    required this.fromWalletId,
    required this.toWalletId,
    required this.amount,
    required this.paymentType,
    this.debtId,
    this.installmentNumber,
    required this.createdAt,
  });

  bool get isDebtPayment => paymentType == debtPayment;

  factory PaymentReceipt.fromJson(
    Map<String, dynamic> j, {
    bool write = false,
  }) {
    final type = j['paymentType'];
    if (type != directTransfer && type != debtPayment) {
      throw ApiDataException(
        'paymentType: unknown',
        writeOutcomeUnknown: write,
      );
    }
    final debtId = ApiFields.optionalId(j, 'debtId', write: write);
    final inst = j['installmentNumber'];
    if (type == debtPayment &&
        (debtId == null ||
            inst is! int ||
            inst < 1 ||
            inst > DebtBalance.maxInstallments)) {
      throw ApiDataException(
        'debt payment receipt without a valid debt/installment',
        writeOutcomeUnknown: write,
      );
    }
    if (type == directTransfer && (debtId != null || inst != null)) {
      throw ApiDataException(
        'direct transfer receipt carries debt fields',
        writeOutcomeUnknown: write,
      );
    }
    final amount = ApiFields.money(j, 'amount', write: write);
    if (amount <= 0) {
      throw ApiDataException(
        'amount: must be positive',
        writeOutcomeUnknown: write,
      );
    }
    return PaymentReceipt(
      id: ApiFields.id(j, 'id', write: write),
      senderUserId: ApiFields.id(j, 'senderUserId', write: write),
      recipientUserId: ApiFields.id(j, 'recipientUserId', write: write),
      fromWalletId: ApiFields.id(j, 'fromWalletId', write: write),
      toWalletId: ApiFields.id(j, 'toWalletId', write: write),
      amount: amount,
      paymentType: type as String,
      debtId: debtId,
      installmentNumber: inst as int?,
      createdAt: ApiFields.localDateTime(j, 'createdAt', write: write),
    );
  }
}

enum PaymentOpState {
  /// Possibly sent; outcome unknown. Recovery = identical key and body.
  unresolved,

  /// The key was reported as used with different details. Never replaced.
  conflict,

  /// Receipt confirmed, but the stored record could not be removed yet.
  confirmed,
}

/// One payment intent: an IMMUTABLE request bound to one idempotency key and
/// one owner, persisted before it is sent. The labels (names) are for the
/// review/recovery display only and are never sent.
class PaymentIntent {
  static final RegExp _keyShape = RegExp(r'^[A-Za-z0-9-]{1,100}$');

  final String key;
  final int userId; // owner (the sender)
  final int? debtId; // null = direct member transfer
  final int recipientUserId;
  final int fromWalletId;
  final int toWalletId;
  final int amount;
  final String expectedRoutingVersion;
  final int? expectedDebtVersion;
  final String recipientName;
  final String fromWalletName;
  final String toWalletName;
  final int createdAtMs;
  final PaymentOpState state;

  const PaymentIntent({
    required this.key,
    required this.userId,
    this.debtId,
    required this.recipientUserId,
    required this.fromWalletId,
    required this.toWalletId,
    required this.amount,
    required this.expectedRoutingVersion,
    this.expectedDebtVersion,
    required this.recipientName,
    required this.fromWalletName,
    required this.toWalletName,
    required this.createdAtMs,
    this.state = PaymentOpState.unresolved,
  });

  bool get isDebtPayment => debtId != null;

  static bool validId(Object? v) => v is int && v > 0 && v <= VndAmount.maxSafe;

  factory PaymentIntent.create({
    required int userId,
    int? debtId,
    required int recipientUserId,
    required int fromWalletId,
    required int toWalletId,
    required int amount,
    required String expectedRoutingVersion,
    int? expectedDebtVersion,
    String recipientName = '',
    String fromWalletName = '',
    String toWalletName = '',
    Random? random,
    DateTime? now,
  }) {
    VndAmount.requireValid(amount, name: 'amount');
    if (!validId(userId) ||
        !validId(recipientUserId) ||
        !validId(fromWalletId) ||
        !validId(toWalletId) ||
        (debtId != null && !validId(debtId)) ||
        recipientUserId == userId) {
      throw ArgumentError('payment identities are invalid');
    }
    if (expectedRoutingVersion.isEmpty) {
      throw ArgumentError('routing version is required');
    }
    if (debtId != null) {
      if (expectedDebtVersion == null ||
          expectedDebtVersion < 0 ||
          expectedDebtVersion > VndAmount.maxSafe) {
        throw ArgumentError('a debt payment needs the debt version');
      }
    } else if (expectedDebtVersion != null) {
      throw ArgumentError('a direct transfer has no debt version');
    }
    final rnd = random ?? Random.secure();
    final hex = List.generate(
      16,
      (_) => rnd.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    return PaymentIntent(
      key: 'mp-$hex',
      userId: userId,
      debtId: debtId,
      recipientUserId: recipientUserId,
      fromWalletId: fromWalletId,
      toWalletId: toWalletId,
      amount: amount,
      expectedRoutingVersion: expectedRoutingVersion,
      expectedDebtVersion: expectedDebtVersion,
      recipientName: recipientName,
      fromWalletName: fromWalletName,
      toWalletName: toWalletName,
      createdAtMs: (now ?? DateTime.now()).millisecondsSinceEpoch,
    );
  }

  PaymentIntent withState(PaymentOpState s) => PaymentIntent(
    key: key,
    userId: userId,
    debtId: debtId,
    recipientUserId: recipientUserId,
    fromWalletId: fromWalletId,
    toWalletId: toWalletId,
    amount: amount,
    expectedRoutingVersion: expectedRoutingVersion,
    expectedDebtVersion: expectedDebtVersion,
    recipientName: recipientName,
    fromWalletName: fromWalletName,
    toWalletName: toWalletName,
    createdAtMs: createdAtMs,
    state: s,
  );

  /// The exact request body (identical on every send of this intent).
  Map<String, dynamic> toRequestBody() => {
    'recipientUserId': recipientUserId,
    'fromWalletId': fromWalletId,
    'toWalletId': toWalletId,
    'amount': amount,
    'idempotencyKey': key,
    'expectedRoutingVersion': expectedRoutingVersion,
    'expectedDebtVersion': ?expectedDebtVersion,
  };

  Map<String, dynamic> toJson() => {
    'v': 1,
    'key': key,
    'userId': userId,
    'debtId': debtId,
    'recipientUserId': recipientUserId,
    'fromWalletId': fromWalletId,
    'toWalletId': toWalletId,
    'amount': amount,
    'expectedRoutingVersion': expectedRoutingVersion,
    'expectedDebtVersion': expectedDebtVersion,
    'recipientName': recipientName,
    'fromWalletName': fromWalletName,
    'toWalletName': toWalletName,
    'createdAtMs': createdAtMs,
    'state': state.name,
  };

  /// Decodes STORED text with the exact-number parser, then validates.
  static PaymentIntent? fromRawJson(String raw) {
    try {
      return fromJson(ExactJson.decode(raw));
    } catch (_) {
      return null;
    }
  }

  static PaymentIntent? fromJson(Object? raw) {
    if (raw is! Map<String, dynamic>) return null;
    final key = raw['key'];
    final amount = raw['amount'];
    final states = PaymentOpState.values.where((s) => s.name == raw['state']);
    final debtId = raw['debtId'];
    final debtVersion = raw['expectedDebtVersion'];
    String? text(String k) {
      final v = raw[k];
      return v is String ? v : null;
    }

    if (raw['v'] != 1 ||
        key is! String ||
        !_keyShape.hasMatch(key) ||
        !validId(raw['userId']) ||
        !validId(raw['recipientUserId']) ||
        raw['recipientUserId'] == raw['userId'] ||
        !validId(raw['fromWalletId']) ||
        !validId(raw['toWalletId']) ||
        amount is! int ||
        !VndAmount.isValidAmount(amount) ||
        (debtId != null && !validId(debtId)) ||
        (debtId == null) != (debtVersion == null) ||
        (debtVersion != null &&
            (debtVersion is! int ||
                debtVersion < 0 ||
                debtVersion > VndAmount.maxSafe)) ||
        text('expectedRoutingVersion') == null ||
        text('expectedRoutingVersion')!.isEmpty ||
        text('recipientName') == null ||
        text('fromWalletName') == null ||
        text('toWalletName') == null ||
        raw['createdAtMs'] is! int ||
        states.isEmpty) {
      return null;
    }
    return PaymentIntent(
      key: key,
      userId: raw['userId'] as int,
      debtId: debtId as int?,
      recipientUserId: raw['recipientUserId'] as int,
      fromWalletId: raw['fromWalletId'] as int,
      toWalletId: raw['toWalletId'] as int,
      amount: amount,
      expectedRoutingVersion: text('expectedRoutingVersion')!,
      expectedDebtVersion: debtVersion as int?,
      recipientName: text('recipientName')!,
      fromWalletName: text('fromWalletName')!,
      toWalletName: text('toWalletName')!,
      createdAtMs: raw['createdAtMs'] as int,
      state: states.first,
    );
  }

  /// True when [r] is exactly the payment this intent describes.
  bool matches(PaymentReceipt r) =>
      r.senderUserId == userId &&
      r.recipientUserId == recipientUserId &&
      r.fromWalletId == fromWalletId &&
      r.toWalletId == toWalletId &&
      r.amount == amount &&
      r.debtId == debtId &&
      r.paymentType ==
          (isDebtPayment
              ? PaymentReceipt.debtPayment
              : PaymentReceipt.directTransfer);
}
