import 'package:flutter_test/flutter_test.dart';
import 'package:budget_buddy/data/repos/mock_wallet_repo.dart';
import 'package:budget_buddy/domain/entities/wallet.dart';
import 'package:budget_buddy/features/wallets/presentation/controllers/wallet_controller.dart';

void main() {
  group('WalletController Tests', () {
    test('loads seeded wallets, creates, transfers, and deletes cleanly', () async {
      final ctrl = WalletController(MockWalletRepo());
      await ctrl.loadWallets(1);
      expect(ctrl.wallets.length, 3);
      final initialTotal = ctrl.totalBalance;

      final created = await ctrl.createWallet(const Wallet(
        userId: 1,
        name: 'Ví ZaloPay',
        walletType: 'E_WALLET',
        provider: 'ZALOPAY',
        balance: 500000,
        linked: true,
      ));
      expect(created, isTrue);
      expect(ctrl.wallets.length, 4);
      expect(ctrl.totalBalance, initialTotal + 500000);

      final w1 = ctrl.wallets[0].id!;
      final w2 = ctrl.wallets[1].id!;
      final okTransfer = await ctrl.transfer(
        userId: 1,
        fromWalletId: w1,
        toWalletId: w2,
        amount: 100000,
      );
      expect(okTransfer, isTrue);
      expect(ctrl.totalBalance, initialTotal + 500000);

      final deleted = await ctrl.deleteWallet(1, ctrl.wallets.last.id!);
      expect(deleted, isTrue);
      expect(ctrl.wallets.length, 3);
    });
  });
}

