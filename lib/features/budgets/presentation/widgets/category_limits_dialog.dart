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

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      key: const ValueKey('category_limits_dialog'),
      title: Text(widget.title),
      content: SizedBox(
        width: 360,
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
                CheckboxListTile(
                  key: ValueKey('limit_cat_$id'),
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: _on.contains(id),
                  onChanged: (v) => setState(() {
                    v == true ? _on.add(id) : _on.remove(id);
                  }),
                  title: const Text('Danh mục không còn khả dụng'),
                  subtitle: _on.contains(id)
                      ? TextField(
                          key: ValueKey('limit_amount_$id'),
                          controller: _field(id),
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            isDense: true,
                            suffixText: '₫',
                          ),
                        )
                      : null,
                ),
              for (final c in widget.categories)
                CheckboxListTile(
                  key: ValueKey('limit_cat_${c.id}'),
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: _on.contains(c.id),
                  onChanged: (v) => setState(() {
                    v == true ? _on.add(c.id) : _on.remove(c.id);
                  }),
                  title: Text(c.name),
                  subtitle: _on.contains(c.id)
                      ? TextField(
                          key: ValueKey('limit_amount_${c.id}'),
                          controller: _field(c.id),
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            isDense: true,
                            labelText: 'Giới hạn (₫)',
                            suffixText: '₫',
                          ),
                        )
                      : null,
                ),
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
