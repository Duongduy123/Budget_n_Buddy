import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/api_constants.dart';
import '../../../../core/services/api_client.dart';
import '../../../../domain/entities/category.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../controllers/category_controller.dart';

class CategoriesPage extends StatefulWidget {
  const CategoriesPage({super.key});

  @override
  State<CategoriesPage> createState() => _CategoriesPageState();
}

class _CategoriesPageState extends State<CategoriesPage> {
  bool _saving = false;
  String? _error;
  int? _actor;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final userId = context.watch<AuthController>().user?.id;
    if (_actor != userId) {
      _actor = userId;
      _saving = false;
      _error = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && userId != null && _actor == userId) {
          context.read<CategoryController>().loadCategories(userId);
        }
      });
    }
  }

  Future<void> _save(Category? category) async {
    final actor = _actor;
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _CategoryEditor(category: category),
    );
    if (!mounted || actor != _actor || result == null) return;
    await _mutate((client) async {
      if (category == null) {
        await client.post(ApiConstants.categories, body: result);
      } else {
        await client.put('${ApiConstants.categories}/${category.id}', body: result);
      }
    }, 'Chưa lưu được danh mục. Kiểm tra tên trùng hoặc tải lại để thử tiếp.');
  }

  Future<void> _delete(Category category) async {
    final actor = _actor;
    final confirmed = await showDialog<bool>(context: context, builder: (dialogContext) => AlertDialog(
      title: const Text('Xóa danh mục'),
      content: Text('Xóa danh mục “${category.name}”?'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Hủy')),
        FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Xóa')),
      ],
    ));
    if (!mounted || actor != _actor || confirmed != true) return;
    await _mutate((client) async {
      await client.delete('${ApiConstants.categories}/${category.id}');
    }, 'Chưa xóa được danh mục. Nếu danh mục đang có giao dịch hoặc hạn mức, bạn có thể tắt danh mục trong phần chỉnh sửa.');
  }

  Future<void> _mutate(Future<void> Function(ApiClient) operation, String failure) async {
    if (_saving || _actor == null) return;
    final actor = _actor;
    final client = context.read<ApiClient>();
    final categories = context.read<CategoryController>();
    setState(() { _saving = true; _error = null; });
    try {
      await operation(client);
      if (!mounted || actor != _actor) return;
      await categories.refreshCategories();
    } catch (_) {
      if (!mounted || actor != _actor) return;
      setState(() { _error = failure; });
    } finally {
      if (mounted && actor == _actor) setState(() { _saving = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final userId = context.watch<AuthController>().user?.id;
    final categories = context.watch<CategoryController>();
    final visible = categories.currentUserId == userId ? categories.categories : <Category>[];
    return Scaffold(
      appBar: AppBar(title: const Text('Danh mục chi tiêu'), actions: [
        IconButton(tooltip: 'Tải lại', onPressed: _saving || categories.isLoading || userId == null
            ? null : categories.refreshCategories, icon: const Icon(Icons.refresh)),
      ]),
      floatingActionButton: userId == null ? null : FloatingActionButton.extended(
        onPressed: _saving ? null : () => _save(null),
        icon: const Icon(Icons.add), label: const Text('Thêm danh mục'),
      ),
      body: Column(children: [
        if (_saving || categories.isLoading) const LinearProgressIndicator(),
        if (_error != null || categories.errorMessage != null) Padding(
          padding: const EdgeInsets.all(16),
          child: Text(_error ?? 'Không tải được danh mục. Vui lòng thử lại.',
              style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ),
        if (userId == null) const Padding(padding: EdgeInsets.all(16), child: Text('Đăng nhập để quản lý danh mục.')),
        Expanded(child: ListView.builder(
          padding: const EdgeInsets.only(bottom: 96),
          itemCount: visible.length,
          itemBuilder: (context, index) {
            final category = visible[index];
            final editable = category.userId == userId;
            return ListTile(
              key: ValueKey('category-${category.id}'),
              leading: Icon(category.icon, color: category.color),
              title: Text(category.name),
              subtitle: Text(category.isSystem ? 'Danh mục hệ thống' : category.isActive ? 'Danh mục cá nhân' : 'Đã tắt'),
              trailing: editable ? Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(tooltip: 'Sửa danh mục', onPressed: _saving ? null : () => _save(category), icon: const Icon(Icons.edit_outlined)),
                IconButton(tooltip: 'Xóa danh mục', onPressed: _saving ? null : () => _delete(category), icon: const Icon(Icons.delete_outline)),
              ]) : const Icon(Icons.lock_outline, size: 18),
            );
          },
        )),
      ]),
    );
  }
}

class _CategoryEditor extends StatefulWidget {
  final Category? category;
  const _CategoryEditor({this.category});

  @override
  State<_CategoryEditor> createState() => _CategoryEditorState();
}

class _CategoryEditorState extends State<_CategoryEditor> {
  late final TextEditingController _name = TextEditingController(text: widget.category?.name ?? '');
  late bool _active = widget.category?.isActive ?? true;
  String? _error;

  @override
  void dispose() { _name.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.category == null ? 'Thêm danh mục' : 'Sửa danh mục'),
    content: Column(mainAxisSize: MainAxisSize.min, children: [
      TextField(controller: _name, autofocus: true, maxLength: 255,
          decoration: InputDecoration(labelText: 'Tên danh mục', errorText: _error)),
      if (widget.category != null) SwitchListTile(contentPadding: EdgeInsets.zero,
          title: const Text('Sử dụng cho khoản chi mới'), value: _active, onChanged: (value) => setState(() { _active = value; })),
    ]),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Hủy')),
      FilledButton(onPressed: () {
        final name = _name.text.trim();
        if (name.isEmpty) { setState(() { _error = 'Nhập tên danh mục'; }); return; }
        Navigator.pop(context, <String, dynamic>{'name': name, 'isActive': _active});
      }, child: const Text('Lưu')),
    ],
  );
}
