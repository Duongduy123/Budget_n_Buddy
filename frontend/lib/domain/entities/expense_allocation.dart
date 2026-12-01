import '../../core/utils/vnd_amount.dart';

enum SplitMode { equal, manual }

/// The explicit allocation of ONE Event expense, sent inside the single
/// transaction request (`participantUserIds`, `splitMode`, `splitAmounts`).
/// It is a mutation input only: responses never carry it.
class ExpenseAllocation {
  final SplitMode mode;

  /// Non-empty, unique, positive real member ids, in the user's order.
  final List<int> participantUserIds;

  /// MANUAL only: exactly one non-negative amount per participant.
  final Map<int, int>? manualAmounts;

  const ExpenseAllocation({
    required this.mode,
    required this.participantUserIds,
    this.manualAmounts,
  });

  /// Null when the allocation is valid for an expense of [total]; otherwise a
  /// user-facing reason. The rules mirror the backend contract: the backend
  /// still decides, this only stops an invalid request being sent.
  static String? validate({
    required SplitMode mode,
    required List<int> participants,
    required Map<int, int>? manual,
    required int total,
  }) {
    if (participants.isEmpty) return 'Hãy chọn ít nhất một người cùng chia.';
    if (participants.toSet().length != participants.length) {
      return 'Danh sách người chia bị trùng.';
    }
    if (participants.any((id) => id <= 0 || id > VndAmount.maxSafe)) {
      return 'Danh sách người chia có mã không hợp lệ.';
    }
    if (mode == SplitMode.equal) {
      return manual == null || manual.isEmpty
          ? null
          : 'Chia đều không kèm số tiền nhập tay.';
    }
    if (manual == null) return 'Hãy nhập số tiền cho từng người.';
    if (manual.length != participants.length ||
        !participants.every(manual.containsKey)) {
      return 'Số tiền nhập tay phải đúng bằng danh sách người chia.';
    }
    var sum = 0;
    for (final id in participants) {
      final v = manual[id]!;
      if (v < 0 || v > VndAmount.maxSafe) return 'Số tiền của một người không hợp lệ.';
      sum += v;
      if (sum > VndAmount.maxSafe) return 'Tổng số tiền chia vượt giới hạn.';
    }
    if (sum != total) {
      return 'Tổng các phần chia ($sum) phải bằng số tiền chi ($total).';
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
    'splitMode': mode == SplitMode.equal ? 'EQUAL' : 'MANUAL',
    'participantUserIds': participantUserIds,
    if (mode == SplitMode.manual)
      'splitAmounts': {
        for (final id in participantUserIds) id.toString(): manualAmounts![id],
      },
  };
}

/// One current share of an Event expense, from
/// `GET /group-budgets/{group}/transactions/{id}/splits`.
class ExpenseSplitShare {
  final int userId;
  final int shareAmount;
  final bool settled;
  const ExpenseSplitShare({
    required this.userId,
    required this.shareAmount,
    this.settled = false,
  });
}
