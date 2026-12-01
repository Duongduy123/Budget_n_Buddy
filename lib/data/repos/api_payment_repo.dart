import '../../core/constants/api_constants.dart';
import '../../core/services/api_client.dart';
import '../../core/services/financial_api.dart';
import '../../core/utils/api_fields.dart';
import '../../domain/entities/member_payment.dart';
import '../../domain/repos/payment_repo.dart';

/// API-backed [PaymentRepo]. Every response goes through the strict financial
/// boundary ([FinancialApi]); nothing is defaulted, skipped or normalized.
class ApiPaymentRepo implements PaymentRepo {
  final FinancialApi _client;

  ApiPaymentRepo({ApiClient? client})
    : _client = FinancialApi(client ?? ApiClient());

  @override
  Future<List<DebtBalance>> myDebts() async {
    final data = await _client.get(ApiConstants.debtsMine);
    return ApiFields.mapList(data, 'debts').map(DebtBalance.fromJson).toList();
  }

  @override
  Future<List<PaymentReceipt>> recentReceipts() async {
    final data = await _client.get(ApiConstants.walletTransfers);
    return ApiFields.mapList(
      data,
      'receipts',
    ).map((j) => PaymentReceipt.fromJson(j)).toList();
  }

  @override
  Future<List<PaymentReceipt>> debtPayments(int debtId) async {
    final data = await _client.get(ApiConstants.debtPayments(debtId));
    return ApiFields.mapList(
      data,
      'payments',
    ).map((j) => PaymentReceipt.fromJson(j)).toList();
  }

  @override
  Future<PaymentDestination> findRecipient(String email) async {
    final trimmed = email.trim();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(trimmed)) {
      throw ArgumentError.value(email, 'email', 'not a valid email');
    }
    final data = await _client.get(
      ApiConstants.walletTransferRecipient,
      queryParams: {'email': trimmed},
    );
    return PaymentDestination.fromJson(ApiFields.map(data, 'recipient'));
  }

  @override
  Future<PaymentDestination> debtDestination(int debtId) async {
    final data = await _client.get(ApiConstants.debtReceivingWallet(debtId));
    return PaymentDestination.fromJson(ApiFields.map(data, 'destination'));
  }

  @override
  Future<PaymentDestination> setReceivingWallet(
    int debtId, {
    int? walletId,
    required int expectedVersion,
  }) async {
    if (walletId != null && !PaymentIntent.validId(walletId)) {
      throw ArgumentError.value(walletId, 'walletId', 'not a wallet id');
    }
    if (expectedVersion < 0) {
      throw ArgumentError.value(expectedVersion, 'expectedVersion');
    }
    final data = await _client.put(
      ApiConstants.debtReceivingWallet(debtId),
      body: {'walletId': walletId, 'expectedVersion': expectedVersion},
    );
    return ApiFields.decodeWrite(
      () => PaymentDestination.fromJson(
        ApiFields.map(data, 'destination', write: true),
        write: true,
      ),
    );
  }

  @override
  Future<PaymentReceipt> submit(PaymentIntent intent) async {
    final body = intent.toRequestBody();
    final url = intent.debtId == null
        ? ApiConstants.walletTransfers
        : ApiConstants.debtPayments(intent.debtId!);
    final data = await _client.post(url, body: body);
    return _verified(intent, data);
  }

  @override
  Future<PaymentReceipt?> receiptByKey(PaymentIntent intent) async {
    final Object? data;
    try {
      data = await _client.get(ApiConstants.walletTransferByKey(intent.key));
    } catch (e) {
      if (e.toString().contains('API Error [404]')) return null;
      rethrow;
    }
    return _verified(intent, data);
  }

  PaymentReceipt _verified(PaymentIntent intent, Object? data) {
    final receipt = ApiFields.decodeWrite(
      () => PaymentReceipt.fromJson(
        ApiFields.map(data, 'receipt', write: true),
        write: true,
      ),
    );
    if (!intent.matches(receipt)) {
      // A different payment than the one authorized is never a confirmation.
      throw const ApiDataException(
        'receipt does not match the authorized payment',
        writeOutcomeUnknown: true,
      );
    }
    return receipt;
  }
}
