import '../entities/member_payment.dart';

/// Debts, receipts and member payments (backend `payment` package). The actor
/// is the authenticated user; no endpoint takes a user id.
abstract class PaymentRepo {
  /// Debts where the actor is debtor or creditor (every event, settled too).
  Future<List<DebtBalance>> myDebts();

  /// The latest (at most 100) receipts of the actor.
  Future<List<PaymentReceipt>> recentReceipts();

  /// Installments of one debt (both parties).
  Future<List<PaymentReceipt>> debtPayments(int debtId);

  Future<PaymentDestination> findRecipient(String email);
  Future<PaymentDestination> debtDestination(int debtId);

  /// Creditor-only: choose the receiving wallet ([walletId] null = default).
  Future<PaymentDestination> setReceivingWallet(
    int debtId, {
    int? walletId,
    required int expectedVersion,
  });

  /// Sends the intent's immutable request (direct transfer or debt payment).
  /// Returns the receipt only if it matches the intent exactly; any other 2xx
  /// is an unknown write outcome ([ApiDataException]).
  Future<PaymentReceipt> submit(PaymentIntent intent);

  /// Receipt for the intent's key, or null for a 404 (which does not prove the
  /// first request never ran).
  Future<PaymentReceipt?> receiptByKey(PaymentIntent intent);
}
