import 'package:flutter/material.dart';

import '../../../../core/utils/vnd_amount.dart';
import '../../../../domain/entities/category.dart';

/// Edits a set of per-category limits: one checkbox + one positive whole-VND
/// amount per category. Returns the COMPLETE desired map (categoryId -> limit)
/// or null when cancelled.
///
/// * Only selected categories remain: a deselected category's amount is gone
///   (nothing hidden is kept).
/// * Every amount is validated from its original text (plain digits, > 0,
///   JS-safe). Zero is not accepted: the backend rejects a zero submission.
/// * The sum of limits is NOT checked against the total: the backend does not
///   enforce it either, so no guarantee is implied.
class CategoryLimitsDialog extends StatefulWidget {
  final String title;
  final List<Category> categories;
  final Map<int, int> initial;

  /// Categories that already have a limit but are no longer selectable (for
  /// example deactivated): kept visible, never silently dropped or invented.
  final Set<int> retainedUnavailable;

  const CategoryLimitsDialog({
    super.key,
    required this.title,
    required this.categories,
    required this.initial,
    this.retainedUnavailable = const {},
  });

  static Future<Map<int, int>?> show(
    BuildContext context, {
    required String title,
    required List<Category> categories,
    required Map<int, int> initial,
  }) {
    final selectable = {for (final c in categories) c.id};
    return showDialog<Map<int, int>>(
      context: context,
      builder: (_) => CategoryLimitsDialog(
        title: title,
        categories: categories,
        initial: initial,
        retainedUnavailable: {
          for (final id in initial.keys)
            if (!selectable.contains(id)) id,
        },
      ),
    );
  }

  @override
  State<CategoryLimitsDialog> createState() => _CategoryLimitsDialogState();
}

class _CategoryLimitsDialogState extends State<CategoryLimitsDialog> {
  final Map<int, TextEditingController> _ctrls = {};
  final Set<int> _on = {};
  String? _error;

  @override
  void initState() {
    super.initState();
    for (final e in widget.initial.entries) {
      _on.add(e.key);
      _ctrls[e.key] = TextEditingController(text: e.value.toString());
    }
  }

  @override
  void dispose() {
    for (final c in _ctrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _field(int id) =>
      _ctrls.putIfAbsent(id, () => TextEditingController());

  void _submit() {
    final out = <int, int>{};
    for (final id in _on) {
      final r = VndAmount.parse(_field(id).text);
      if (!r.isValid) {
        setState(() => _error = r.message);
        return;
      }
      out[id] = r.value!;
    }
    Navigator.of(context).pop(out);
  }

  /// One category: checkbox, name and a limit field. The field is ALWAYS laid
  /// out (disabled until the category is selected), so toggling a category
  /// never changes the row height or moves the rows below it. On a very narrow
  /// dialog the field drops under the name instead of squeezing it.
  Widget _row(int id, String name) {
    final on = _on.contains(id);
    void toggle(bool? v) => setState(() {
      v == true ? _on.add(id) : _on.remove(id);
    });
    final field = TextField(
      key: ValueKey('limit_amount_$id'),
      controller: _field(id),
      enabled: on,
      keyboardType: TextInputType.number,
      decoration: const InputDecoration(
        isDense: true,
        hintText: 'Giới hạn',
        suffixText: '₫',
      ),
    );
    return Padding(
      key: ValueKey('limit_cat_$id'),
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: LayoutBuilder(
        builder: (context, c) {
          final stacked = c.maxWidth < 300;
          final label = Expanded(
            child: InkWell(
              onTap: () => toggle(!on),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(name, maxLines: 2, overflow: TextOverflow.ellipsis),
              ),
            ),
          );
          final head = Row(
            children: [Checkbox(value: on, onChanged: toggle), label],
          );
          if (stacked) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                head,
                Padding(padding: const EdgeInsets.only(left: 48), child: field),
              ],
            );
          }
          return Row(
            children: [
              Checkbox(value: on, onChanged: toggle),
              label,
              const SizedBox(width: 8),
              SizedBox(width: 120, child: field),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      key: const ValueKey('category_limits_dialog'),
      title: Text(widget.title),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Chọn danh mục cần giới hạn. Bỏ chọn sẽ xóa giới hạn của danh mục đó.',
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 8),
              for (final id in widget.retainedUnavailable)
                _row(id, 'Danh mục không còn khả dụng'),
              for (final c in widget.categories) _row(c.id, c.name),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    _error!,
                    key: const ValueKey('limit_error'),
                    style: const TextStyle(color: Colors.red, fontSize: 12),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Hủy'),
        ),
        ElevatedButton(onPressed: _submit, child: const Text('Lưu')),
      ],
    );
  }
}
