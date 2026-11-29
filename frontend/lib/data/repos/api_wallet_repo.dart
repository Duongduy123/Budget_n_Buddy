import 'package:uuid/uuid.dart';

import '../../core/constants/api_constants.dart';
import '../../core/services/api_client.dart';
import '../../domain/entities/wallet.dart';
import '../../domain/repos/wallet_repo.dart';

class ApiWalletRepo implements WalletRepo {
  final ApiClient _client;

  ApiWalletRepo({ApiClient? client}) : _client = client ?? ApiClient();

  final Map<String, String> _pendingTransfers = {};

  @override
  Future<List<Wallet>> getWallets(int userId) async {
    final data = await _client.get(
      ApiConstants.wallets,
      queryParams: {'userId': userId.toString()},
    );
    if (data is List) {
      return data
          .whereType<Map<String, dynamic>>()
          .map(Wallet.fromJson)
          .toList();
    }
    return [];
  }

  @override
  Future<Wallet> createWallet(Wallet wallet) async {
    final data = await _client.post(
      '${ApiConstants.wallets}?userId=${wallet.userId}',
      body: wallet.toJson(),
    );
    if (data is Map<String, dynamic>) {
      return Wallet.fromJson(data);
    }
    throw Exception('Không thể tạo ví trên server');
  }

  @override
  Future<Wallet> updateWallet(Wallet wallet) async {
    if (wallet.id == null) {
      throw ArgumentError('Wallet id is required');
    }
    final data = await _client.put(
      '${ApiConstants.wallet(wallet.id!)}?userId=${wallet.userId}',
      body: wallet.toJson()..remove('balance'),
    );
    if (data is Map<String, dynamic>) {
      return Wallet.fromJson(data);
    }
    throw Exception('Không thể cập nhật ví trên server');
  }

  @override
  Future<Wallet> syncWallet(int userId, int walletId) async {
    final data = await _client.post(
      '${ApiConstants.walletSync(walletId)}?userId=$userId',
    );
    if (data is Map<String, dynamic>) {
      return Wallet.fromJson(data);
    }
    throw Exception('Không thể đồng bộ ví');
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
  }) async {
    final intent = '$userId:$fromWalletId:$toWalletId:$amount';
    final requestKey = _pendingTransfers.putIfAbsent(
      intent,
      () => const Uuid().v4(),
    );
    await _client.post(
      '${ApiConstants.walletTransfer}?userId=$userId',
      body: {
        'fromWalletId': fromWalletId,
        'toWalletId': toWalletId,
        'amount': amount,
        'idempotencyKey': requestKey,
      },
    );
    _pendingTransfers.remove(intent);
  }
}
