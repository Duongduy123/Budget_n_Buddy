import '../../../../core/utils/vnd_amount.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/category_chip.dart';
import '../../../../domain/entities/activity_template.dart';
import '../../../categories/presentation/controllers/category_controller.dart';
import '../controllers/template_controller.dart';

class AddCustomTemplateSheet extends StatefulWidget {
  final ActivityTemplate? templateToEdit;

  const AddCustomTemplateSheet({super.key, this.templateToEdit});

  static Future<bool?> show(
    BuildContext context, {
    ActivityTemplate? templateToEdit,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AddCustomTemplateSheet(templateToEdit: templateToEdit),
    );
  }

  @override
  State<AddCustomTemplateSheet> createState() => _AddCustomTemplateSheetState();
}

class _AddCustomTemplateSheetState extends State<AddCustomTemplateSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _amountCtrl;
  late final TextEditingController _descCtrl;
  int? _selectedCategory;
  late String _selectedEmoji;

  static const List<String> _emojiOptions = [
    '📝',
    '☕',
    '🚗',
    '🍜',
    '🛒',
    '🎬',
    '💪',
    '🎵',
    '🏠',
    '💡',
    '💊',
    '📚',
    '🎁',
    '✈️',
    '⚡',
    '🎮',
  ];

  @override
  void initState() {
    super.initState();
    final t = widget.templateToEdit;
    _nameCtrl = TextEditingController(text: t?.name ?? '');
    _amountCtrl = TextEditingController(
      text: t?.suggestedAmount != null && t!.suggestedAmount! > 0
          ? t.suggestedAmount.toString()
          : '',
    );
    _descCtrl = TextEditingController(text: t?.description ?? '');
    _selectedCategory = t?.categoryId;
    _selectedEmoji = t?.emoji ?? '📝';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _amountCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    int? suggestedAmount;
    final rawAmount = _amountCtrl.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (rawAmount.isNotEmpty) {
      final parsed = tryParseVnd(rawAmount);
      if (parsed == null || parsed <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Số tiền gợi ý phải lớn hơn 0'),
            backgroundColor: AppColors.error,
          ),
        );
        return;
      }
      suggestedAmount = parsed;
    }

    if (_selectedCategory == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng chọn danh mục cho mẫu chi tiêu'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    final tmplCtrl = context.read<TemplateController>();
    final isEditing = widget.templateToEdit != null;

    bool success;
    if (isEditing) {
      final updated = widget.templateToEdit!.copyWith(
        name: _nameCtrl.text.trim(),
        categoryId: _selectedCategory!,
        suggestedAmount: suggestedAmount,
        description: _descCtrl.text.trim().isEmpty
            ? null
            : _descCtrl.text.trim(),
        emoji: _selectedEmoji,
      );
      success = await tmplCtrl.updateCustomTemplate(updated);
    } else {
      success = await tmplCtrl.addCustomTemplate(
        name: _nameCtrl.text.trim(),
        categoryId: _selectedCategory!,
        suggestedAmount: suggestedAmount,
        description: _descCtrl.text.trim().isEmpty
            ? null
            : _descCtrl.text.trim(),
        emoji: _selectedEmoji,
      );
    }

    if (mounted) {
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isEditing
                  ? 'Đã cập nhật mẫu "${_nameCtrl.text.trim()}"'
                  : 'Đã tạo mẫu chi tiêu "${_nameCtrl.text.trim()}"',
            ),
            backgroundColor: AppColors.primary,
          ),
        );
        Navigator.of(context).pop(true);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(tmplCtrl.errorMessage ?? 'Không thể lưu mẫu'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final tmplCtrl = context.watch<TemplateController>();
    final isEditing = widget.templateToEdit != null;

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.90,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Grab handle
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.divider,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Title
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    isEditing
                        ? 'Chỉnh sửa mẫu chi tiêu'
                        : 'Tạo mẫu chi tiêu mới',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.close,
                      color: AppColors.textSecondary,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Emoji Picker
              const Text(
                'Biểu tượng đại diện',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 46,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _emojiOptions.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final em = _emojiOptions[index];
                    final isSelected = _selectedEmoji == em;
                    return InkWell(
                      onTap: () => setState(() => _selectedEmoji = em),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        width: 44,
                        height: 44,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.primaryLight
                              : AppColors.background,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isSelected
                                ? AppColors.primary
                                : AppColors.divider,
                            width: isSelected ? 2 : 1,
                          ),
                        ),
                        child: Text(em, style: const TextStyle(fontSize: 20)),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),

              // Template Name
              TextFormField(
                controller: _nameCtrl,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Tên mẫu chi tiêu *',
                  hintText: 'Ví dụ: Ăn sáng bánh mì, Nạp tiền điện thoại...',
                  prefixIcon: Icon(Icons.bookmark_outline),
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Vui lòng nhập tên mẫu chi tiêu';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Category Picker
              const Text(
                'Danh mục mặc định',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Builder(
                builder: (context) {
                  final catCtrl = context.watch<CategoryController>();

                  if (catCtrl.isLoading && !catCtrl.isLoaded) {
                    return const SizedBox(
                      height: 40,
                      child: Center(
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                    );
                  }

                  if (catCtrl.errorMessage != null && !catCtrl.isLoaded) {
                    return SizedBox(
                      height: 40,
                      child: Row(
                        children: [
                          const Text(
                            'Không tải được danh mục',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.error,
                            ),
                          ),
                          const Spacer(),
                          TextButton(
                            onPressed: catCtrl.refreshCategories,
                            child: const Text(
                              'Thử lại',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                  final categories = catCtrl.visibleCategories;
                  if (categories.isEmpty) {
                    return const SizedBox(
                      height: 40,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Chưa có danh mục khả dụng',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    );
                  }

                  return SizedBox(
                    height: 40,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: categories.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final cat = categories[index];
                        return CategoryChip(
                          category: cat,
                          isSelected: _selectedCategory == cat.id,
                          onTap: () =>
                              setState(() => _selectedCategory = cat.id),
                        );
                      },
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),

              // Suggested Amount (optional)
              TextFormField(
                controller: _amountCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Số tiền gợi ý (₫, không bắt buộc)',
                  hintText: 'Để trống nếu số tiền thay đổi mỗi lần',
                  suffixText: '₫',
                  prefixIcon: Icon(Icons.payments_outlined),
                ),
              ),
              const SizedBox(height: 16),

              // Default Note
              TextFormField(
                controller: _descCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Ghi chú mặc định (không bắt buộc)',
                  hintText: 'Địa điểm thường ăn, gói đăng ký...',
                  prefixIcon: Icon(Icons.notes_outlined),
                ),
              ),
              const SizedBox(height: 24),

              // Save button
              AppButton(
                label: isEditing ? 'Lưu thay đổi' : 'Tạo mẫu chi tiêu',
                isLoading: tmplCtrl.isSubmitting,
                icon: Icons.check,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
