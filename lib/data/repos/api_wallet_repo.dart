import '../../core/constants/api_constants.dart';
import '../../core/services/api_client.dart';
import '../../core/services/financial_api.dart';
import '../../core/utils/api_fields.dart';
import '../../core/utils/vnd_amount.dart';
import '../../domain/entities/wallet.dart';
import '../../domain/repos/wallet_repo.dart';

class ApiWalletRepo implements WalletRepo {
  final FinancialApi _client;

  ApiWalletRepo({ApiClient? client})
    : _client = FinancialApi(client ?? ApiClient());

  @override
  Future<List<Wallet>> getWallets(int userId) async {
    final data = await _client.get(
      ApiConstants.wallets,
      queryParams: {'userId': userId.toString()},
    );
    return ApiFields.mapList(data, 'wallets').map(Wallet.fromJson).toList();
  }

  @override
  Future<Wallet> createWallet(Wallet wallet) async {
    // Opening balance: zero is a documented valid value; unsafe values never leave.
    VndAmount.requireValid(wallet.balance, name: 'balance', allowZero: true);
    final data = await _client.post(
      '${ApiConstants.wallets}?userId=${wallet.userId}',
      body: wallet.toJson(),
    );
    return ApiFields.decodeWrite(
      () => Wallet.fromJson(
        ApiFields.map(data, 'wallet', write: true),
        write: true,
      ),
    );
  }

  @override
  Future<Wallet> updateWallet(Wallet wallet) async {
    if (wallet.id == null) {
      throw ArgumentError('Wallet id is required');
    }
    final data = await _client.put(
      '${ApiConstants.wallet(wallet.id!)}?userId=${wallet.userId}',
      body: wallet.toMetadataJson(),
    );
    return ApiFields.decodeWrite(
      () => Wallet.fromJson(
        ApiFields.map(data, 'wallet', write: true),
        write: true,
      ),
    );
  }

  @override
  Future<Wallet> syncWallet(int userId, int walletId) async {
    final data = await _client.post(
      '${ApiConstants.walletSync(walletId)}?userId=$userId',
    );
    return ApiFields.decodeWrite(
      () => Wallet.fromJson(
        ApiFields.map(data, 'wallet', write: true),
        write: true,
      ),
    );
  }

  @override
  Future<void> deleteWallet(int userId, int walletId) async {
    await _client.delete('${ApiConstants.wallet(walletId)}?userId=$userId');
  }

  @override
  Future<void> transfer({
    required int userId,
    required int fromWalletId,
    required int toWalletId,
    required int amount,
    String? idempotencyKey,
  }) async {
    VndAmount.requireValid(amount, name: 'amount'); // positive, JS-safe
    if (userId <= 0 ||
        userId > VndAmount.maxSafe ||
        fromWalletId <= 0 ||
        toWalletId <= 0 ||
        fromWalletId > VndAmount.maxSafe ||
        toWalletId > VndAmount.maxSafe ||
        fromWalletId == toWalletId) {
      throw ArgumentError(
        'transfer needs a positive owner and two distinct wallet ids',
      );
    }
    if (idempotencyKey != null &&
        (idempotencyKey.trim().isEmpty || idempotencyKey.length > 100)) {
      throw ArgumentError.value(
        idempotencyKey,
        'idempotencyKey',
        'must be 1-100 characters',
      );
    }
    final data = await _client.post(
      '${ApiConstants.walletTransfer}?userId=$userId',
      body: {
        'fromWalletId': fromWalletId,
        'toWalletId': toWalletId,
        'amount': amount,
        'idempotencyKey': ?idempotencyKey,
      },
    );
    // Contract: 200 with the two WalletDto objects. A 2xx that does not match is
    // an unknown outcome (the transfer may be applied), never a confirmed success.
    final wallets = _transferWallets(data);
    final ids = wallets.map((w) => w.id).toSet();
    if (!ids.contains(fromWalletId) || !ids.contains(toWalletId)) {
      throw const ApiDataException(
        'transfer response does not contain both wallets',
        writeOutcomeUnknown: true,
      );
    }
  }

  List<Wallet> _transferWallets(Object? data) {
    return ApiFields.decodeWrite(
      () => ApiFields.mapList(
        data,
        'transfer response',
      ).map((j) => Wallet.fromJson(j, write: true)).toList(),
    );
  }
}
