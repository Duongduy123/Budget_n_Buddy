import '../../../../core/services/api_ai_parser_service.dart';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/formatters.dart';
import '../../../../core/services/ai_parser_service.dart';
import '../../../../core/utils/image_picker_helper.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../budgets/presentation/controllers/budget_controller.dart';
import '../../../categories/presentation/controllers/category_controller.dart';
import '../../../dashboard/presentation/controllers/dashboard_controller.dart';
import '../../../wallets/presentation/controllers/wallet_controller.dart';
import '../controllers/transaction_controller.dart';
import 'add_transaction_sheet.dart';

class AiExpenseSheet extends StatefulWidget {
  final PickedImageData? initialImage;

  const AiExpenseSheet({super.key, this.initialImage});

  static Future<bool?> show(
    BuildContext context, {
    PickedImageData? initialImage,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AiExpenseSheet(initialImage: initialImage),
    );
  }

  @override
  State<AiExpenseSheet> createState() => _AiExpenseSheetState();
}

class _AiExpenseSheetState extends State<AiExpenseSheet> {
  final _inputCtrl = TextEditingController();
  final stt.SpeechToText _speech = stt.SpeechToText();
  PickedImageData? _selectedImage;
  bool _isParsing = false;
  bool _isSaving = false;
  bool _isListening = false;
  int? _selectedWalletId;
  List<ParsedExpenseCandidate> _candidates = [];
  String? _errorMessage;

  static const List<String> _quickSuggestions = [
    'Ăn trưa 45k',
    'Cà phê Highlands 35000',
    'Grab đi làm 85k',
    'Siêu thị VinMart 280k',
    'Tiền điện 320k',
  ];

  @override
  void initState() {
    super.initState();
    if (widget.initialImage != null) {
      _selectedImage = widget.initialImage;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_selectedImage != null) {
          _parseImage(_selectedImage!);
        }
      });
    }
  }

  @override
  void dispose() {
    _speech.stop();
    _inputCtrl.dispose();
    super.dispose();
  }

  Future<void> _toggleListening() async {
    if (_isListening) {
      await _speech.stop();
      if (mounted) {
        setState(() => _isListening = false);
      }
      if (_inputCtrl.text.trim().isNotEmpty) {
        await _parseText(_inputCtrl.text.trim());
      }
      return;
    }

    try {
      final available = await _speech.initialize(
        onStatus: (status) {
          if ((status == 'done' || status == 'notListening') && mounted) {
            setState(() => _isListening = false);
          }
        },
        onError: (_) {
          if (mounted) {
            setState(() => _isListening = false);
          }
        },
      );
      if (!available) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Thiết bị hoặc trình duyệt chưa cấp quyền micro Speech-to-Text.',
              ),
              backgroundColor: AppColors.warning,
            ),
          );
        }
        return;
      }

      setState(() => _isListening = true);
      await _speech.listen(
        listenOptions: stt.SpeechListenOptions(localeId: 'vi_VN'),
        onResult: (result) {
          if (!mounted) return;
          setState(() {
            _inputCtrl.text = result.recognizedWords;
          });
          if (result.finalResult && result.recognizedWords.trim().isNotEmpty) {
            setState(() => _isListening = false);
            _parseText(result.recognizedWords.trim());
          }
        },
      );
    } catch (e) {
      if (mounted) {
        setState(() => _isListening = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Không thể bật micro: $e')));
      }
    }
  }

  Future<void> _pickAndParseImage() async {
    final img = await ImagePickerHelper.showImageSourceDialog(context);
    if (img != null) {
      setState(() {
        _selectedImage = img;
      });
      await _parseImage(img);
    }
  }

  Future<void> _parseImage(PickedImageData img) async {
    setState(() {
      _isParsing = true;
      _errorMessage = null;
      _candidates = [];
    });

    try {
      final parser = context.read<AiParserService>();
      final results = await parser.parseExpenseImage(
        imageBase64: img.base64,
        imageMimeType: img.mimeType,
        hint: _inputCtrl.text.trim().isNotEmpty ? _inputCtrl.text.trim() : null,
      );
      if (mounted) {
        setState(() {
          _isParsing = false;
          _candidates = results;
          if (results.isEmpty) {
            _errorMessage = 'Không nhận diện được chi tiêu từ hóa đơn. Vui lòng chụp ảnh rõ nét hơn hoặc nhập thủ công.';
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isParsing = false;
          _errorMessage = e is ExpenseImageParseException ? e.message : 'Không thể kết nối để phân tích ảnh. Vui lòng thử lại hoặc nhập thủ công.';
        });
      }
    }
  }

  Future<void> _parseText([String? textToParse]) async {
    final text = textToParse ?? _inputCtrl.text.trim();
    if (text.isEmpty && _selectedImage == null) return;

    if (_selectedImage != null) {
      await _parseImage(_selectedImage!);
      return;
    }

    if (textToParse != null) {
      _inputCtrl.text = textToParse;
    }

    setState(() {
      _isParsing = true;
      _errorMessage = null;
      _candidates = [];
    });

    try {
      final parser = context.read<AiParserService>();
      final results = await parser.parseExpenses(text);
      if (mounted) {
        setState(() {
          _isParsing = false;
          _candidates = results;
          if (results.isEmpty) {
            _errorMessage = 'Không nhận diện được chi tiêu. Vui lòng nhập rõ số tiền (ví dụ: "Ăn trưa 50k").';
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isParsing = false;
          _errorMessage = 'Đã có lỗi khi phân tích cú pháp. Vui lòng thử lại.';
        });
      }
    }
  }

  Future<void> _saveCandidate(ParsedExpenseCandidate c) async {
    final authCtrl = context.read<AuthController>();
    final user = authCtrl.user;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng đăng nhập để lưu chi tiêu'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }
    final userId = user.id;

    if (c.categoryId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Vui lòng chọn danh mục cho chi tiêu này trước khi lưu',
          ),
          backgroundColor: AppColors.warning,
        ),
      );
      _editCandidate(c);
      return;
    }

    setState(() => _isSaving = true);
    final txCtrl = context.read<TransactionController>();
    final success = await txCtrl.addTransaction(
      userId: userId,
      categoryId: c.categoryId!,
      amount: c.amount,
      date: c.date,
      title: c.title,
      note: c.note,
      walletId: _selectedWalletId,
    );

    if (mounted) {
      setState(() => _isSaving = false);
      if (success) {
        context.read<DashboardController>().load(userId);
        context.read<BudgetController>().refreshProgress(userId);
        try {
          context.read<WalletController?>()?.loadWallets(userId);
        } catch (_) {}

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Đã lưu chi tiêu: ${c.title} (${Formatters.formatVND(c.amount)})',
            ),
            backgroundColor: AppColors.primary,
          ),
        );
        Navigator.of(context).pop(true);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(txCtrl.errorMessage ?? 'Không thể lưu'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  void _editCandidate(ParsedExpenseCandidate c) {
    Navigator.of(context).pop();
    AddTransactionSheet.show(
      context,
      initialTitle: c.title,
      initialAmount: c.amount,
      initialCategoryId: c.categoryId,
      initialNote: c.note,
      initialDate: c.date,
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.88,
      ),
      child: SingleChildScrollView(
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

            // Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.auto_awesome,
                    color: AppColors.primary,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Nhập chi tiêu tự nhiên (AI)',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        'Nhập văn bản tự nhiên bằng tiếng Việt',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: AppColors.textSecondary),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Image preview banner (if an image is selected)
            if (_selectedImage != null) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.memory(
                        _selectedImage!.bytes,
                        width: 48,
                        height: 48,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Ảnh hóa đơn đã chọn 🧾',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          Text(
                            _selectedImage!.name,
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.close,
                        size: 18,
                        color: AppColors.textSecondary,
                      ),
                      tooltip: 'Hủy chọn ảnh',
                      onPressed: () {
                        setState(() {
                          _selectedImage = null;
                          _candidates = [];
                        });
                      },
                    ),
                  ],
                ),
              ),
            ],

            // Input TextField
            TextField(
              controller: _inputCtrl,
              autofocus: _selectedImage == null,
              maxLines: 2,
              decoration: InputDecoration(
                hintText: _isListening
                    ? 'Đang nghe giọng nói của bạn...'
                    : (_selectedImage != null
                          ? 'Nhập thêm ghi chú/gợi ý cho hóa đơn (tùy chọn)...'
                          : 'Ví dụ: "Ăn trưa phở bò 45k", "Grab đi làm 85k"...'),
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: Icon(
                        _isListening ? Icons.mic : Icons.mic_none_outlined,
                        color: _isListening
                            ? AppColors.error
                            : AppColors.primary,
                      ),
                      tooltip: _isListening
                          ? 'Dừng ghi âm'
                          : 'Nhập bằng giọng nói (Speech-to-Text)',
                      onPressed: _isParsing ? null : _toggleListening,
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.camera_alt_outlined,
                        color: AppColors.primary,
                      ),
                      tooltip: 'Chụp hoặc tải ảnh hóa đơn',
                      onPressed: _isParsing ? null : _pickAndParseImage,
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.arrow_forward_rounded,
                        color: AppColors.primary,
                      ),
                      tooltip: 'Phân tích',
                      onPressed: _isParsing ? null : () => _parseText(),
                    ),
                  ],
                ),
              ),
              onSubmitted: (val) => _parseText(val),
            ),
            const SizedBox(height: 12),

            // Quick suggestion chips
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: _quickSuggestions.map((text) {
                return ActionChip(
                  label: Text(text, style: const TextStyle(fontSize: 12)),
                  backgroundColor: AppColors.background,
                  side: const BorderSide(color: AppColors.divider),
                  onPressed: () => _parseText(text),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),

            // Loading state
            if (_isParsing) ...[
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Column(
                    children: [
                      const CircularProgressIndicator(color: AppColors.primary),
                      const SizedBox(height: 12),
                      Text(
                        _selectedImage != null
                            ? 'AI đang đọc và bóc tách hóa đơn...'
                            : 'Đang phân tích thông tin chi tiêu...',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],

            // Error message
            if (_errorMessage != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEECEC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFFCA5A5)),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.error_outline,
                      color: AppColors.error,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.error,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.of(context).pop();
                  AddTransactionSheet.show(
                    context,
                    initialTitle: _inputCtrl.text.trim(),
                  );
                },
                icon: const Icon(Icons.edit, size: 16),
                label: const Text('Nhập thủ công thay thế'),
              ),
            ],

            // Candidates
            if (_candidates.isNotEmpty) ...[
              const Text(
                'Kết quả nhận diện được:',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              ..._candidates.map((c) {
                final cat = context.watch<CategoryController>().resolve(
                  c.categoryId,
                );
                final catName = cat?.name ?? 'Chưa phân loại';
                final catIcon = cat?.icon ?? Icons.help_outline;
                final catColor = cat?.color ?? Colors.grey;

                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.3),
                      width: 1.5,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: catColor.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(catIcon, color: catColor, size: 20),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  c.title,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                Text(
                                  '$catName • ${Formatters.formatDate(c.date)}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            Formatters.formatVND(c.amount),
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                      if (c.note != null && c.note!.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Ghi chú: ${c.note}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ],
                      if (c.isUncertain) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF7ED),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFFDBA74)),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.help_outline,
                                size: 16,
                                color: Color(0xFFEA580C),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  c.uncertaintyReason ??
                                      'Chưa chắc chắn về danh mục',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Color(0xFFC2410C),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => _editCandidate(c),
                              child: const Text('Chỉnh sửa'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 2,
                            child: AppButton(
                              label: 'Xác nhận & Lưu',
                              isLoading: _isSaving,
                              icon: Icons.check,
                              onPressed: () => _saveCandidate(c),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }
}
