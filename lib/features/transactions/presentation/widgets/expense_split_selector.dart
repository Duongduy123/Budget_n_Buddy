import 'package:flutter/material.dart';

import '../../../../core/constants/formatters.dart';
import '../../../../core/design/app_typography.dart';
import '../../../../core/design/design_tokens.dart';
import '../../../../core/utils/vnd_amount.dart';
import '../../../../domain/entities/expense_allocation.dart';
import '../../../../domain/entities/trip.dart';

/// State of the explicit "who shares this Event expense" review.
///
/// The participant list and the EQUAL / MANUAL choice are the user's explicit
/// consent: nothing is defaulted silently at submit time, and a deselected
/// member never leaves a hidden amount behind (manual amounts exist only for
/// currently selected members).
class ExpenseSplitController extends ChangeNotifier {
  SplitMode _mode = SplitMode.equal;
  final List<int> _selected = [];
  final Map<int, TextEditingController> _manual = {};

  SplitMode get mode => _mode;
  List<int> get selected => List.unmodifiable(_selected);
  bool isSelected(int id) => _selected.contains(id);
  TextEditingController manualField(int id) =>
      _manual.putIfAbsent(id, () => TextEditingController());

  /// A manual amount text changed (re-renders the running total).
  void touch() => notifyListeners();

  void setMode(SplitMode m) {
    if (_mode == m) return;
    _mode = m;
    notifyListeners();
  }

  void toggle(int id, bool on) {
    if (on) {
      if (!_selected.contains(id)) _selected.add(id);
    } else {
      _selected.remove(id);
      _manual.remove(id)?.dispose(); // no hidden amount for a deselected member
    }
    notifyListeners();
  }

  /// Replaces the selection (for example with an expense's CURRENT shares).
  void load({
    required Iterable<int> participants,
    SplitMode mode = SplitMode.equal,
    Map<int, int>? manualAmounts,
  }) {
    _mode = mode;
    for (final c in _manual.values) {
      c.dispose();
    }
    _manual.clear();
    _selected
      ..clear()
      ..addAll(participants);
    if (manualAmounts != null) {
      for (final id in _selected) {
        final v = manualAmounts[id];
        if (v != null) manualField(id).text = v.toString();
      }
    }
    notifyListeners();
  }

  /// The allocation for an expense of [total], or the reason it is not valid
  /// yet. Manual text is validated as a plain whole-VND amount (zero allowed).
  ({ExpenseAllocation? allocation, String? error}) build(int total) {
    final ids = List<int>.of(_selected);
    Map<int, int>? manual;
    if (_mode == SplitMode.manual) {
      manual = {};
      for (final id in ids) {
        final r = VndAmount.parse(_manual[id]?.text, allowZero: true);
        if (!r.isValid) {
          return (allocation: null, error: r.message);
        }
        manual[id] = r.value!;
      }
    }
    final why = ExpenseAllocation.validate(
      mode: _mode,
      participants: ids,
      manual: manual,
      total: total,
    );
    if (why != null) return (allocation: null, error: why);
    return (
      allocation: ExpenseAllocation(
        mode: _mode,
        participantUserIds: ids,
        manualAmounts: manual,
      ),
      error: null,
    );
  }

  @override
  void dispose() {
    for (final c in _manual.values) {
      c.dispose();
    }
    super.dispose();
  }
}

/// Participant and split-mode review shown on an Event expense form.
class ExpenseSplitSelector extends StatelessWidget {
  final ExpenseSplitController controller;
  final List<TripMember> members;
  final int? currentUserId;

  /// Amount currently typed in the form (null when not a valid amount yet).
  final int? total;

  const ExpenseSplitSelector({
    super.key,
    required this.controller,
    required this.members,
    required this.currentUserId,
    required this.total,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final manual = controller.mode == SplitMode.manual;
        var entered = 0;
        if (manual) {
          for (final id in controller.selected) {
            final r = VndAmount.parse(
              controller.manualField(id).text,
              allowZero: true,
            );
            if (r.isValid) entered += r.value!;
          }
        }
        // The card follows the theme: on the dark canvas the member names and
        // amounts (theme text) were light-on-white (live smoke).
        final dark = Theme.of(context).brightness == Brightness.dark;
        return Container(
          key: const ValueKey('expense_split_selector'),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: dark ? BbColors.darkSurface : BbColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: dark ? BbColors.darkBorder : BbColors.border,
            ),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Chia khoản chi này cho ai?',
                  style: BbTypography.label(
                    size: 14,
                    color: BbColors.primaryTextOn(dark),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Chọn đúng những người cùng chịu khoản chi. Máy chủ chỉ ghi nợ cho những người được chọn.',
                  style: BbTypography.metadata(size: 12),
                ),
                const SizedBox(height: 8),
                SegmentedButton<SplitMode>(
                  segments: const [
                    ButtonSegment(
                      value: SplitMode.equal,
                      label: Text('Chia đều'),
                    ),
                    ButtonSegment(
                      value: SplitMode.manual,
                      label: Text('Nhập tay'),
                    ),
                  ],
                  selected: {controller.mode},
                  onSelectionChanged: (s) => controller.setMode(s.first),
                ),
                const SizedBox(height: 6),
                for (final m in members)
                  Column(
                    children: [
                      CheckboxListTile(
                        key: ValueKey('split_member_${m.userId}'),
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        value: controller.isSelected(m.userId),
                        onChanged: (v) =>
                            controller.toggle(m.userId, v == true),
                        title: Text(
                          m.userId == currentUserId
                              ? '${m.name} (bạn)'
                              : (m.name.isEmpty ? 'Thành viên' : m.name),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (manual && controller.isSelected(m.userId))
                        Padding(
                          padding: const EdgeInsets.only(left: 40, bottom: 6),
                          child: TextField(
                            key: ValueKey('split_amount_${m.userId}'),
                            controller: controller.manualField(m.userId),
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              isDense: true,
                              labelText: 'Số tiền (₫)',
                            ),
                            onChanged: (_) => controller.touch(),
                          ),
                        ),
                    ],
                  ),
                if (manual && total != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      'Đã nhập ${Formatters.formatVND(entered)} / ${Formatters.formatVND(total!)}',
                      key: const ValueKey('split_sum_line'),
                      style: BbTypography.metadata(
                        size: 12,
                        color: entered == total
                            ? BbColors.forest
                            : BbColors.terracottaText,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
