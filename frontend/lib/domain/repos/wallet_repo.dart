import '../entities/wallet.dart';

abstract class WalletRepo {
  Future<List<Wallet>> getWallets(int userId);
  Future<Wallet> createWallet(Wallet wallet);
  Future<Wallet> updateWallet(Wallet wallet);
  Future<Wallet> syncWallet(int userId, int walletId);
  Future<void> deleteWallet(int userId, int walletId);
  Future<void> transfer({
    required int userId,
    required int fromWalletId,
    required int toWalletId,
    required int amount,
  });
}

