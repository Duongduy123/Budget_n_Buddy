import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../../../../core/constants/formatters.dart';
import '../../../../core/utils/financial_refresh.dart';
import '../../../../core/utils/vnd_amount.dart';
import '../../../../core/design/app_typography.dart';
import '../../../../core/design/design_tokens.dart';
import '../../../../core/services/ai_parser_service.dart';
import '../../../../core/utils/api_fields.dart';
import '../../../../core/utils/image_picker_helper.dart';
import '../../../../core/widgets/brand_header.dart';
import '../../../../core/widgets/golden_wave_card.dart';
import '../../../../core/widgets/ivory_panel.dart';
import '../../../../core/widgets/luminous_surfaces.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../categories/presentation/controllers/category_controller.dart';
import '../../../groups/presentation/controllers/group_budget_controller.dart';
import '../../../trips/presentation/controllers/trip_controller.dart';
import '../../../wallets/presentation/controllers/wallet_controller.dart';
import '../../../../domain/entities/expense_allocation.dart';
import '../../../../domain/repos/group_budget_repo.dart';
import '../../../../domain/entities/transaction.dart';
import '../../../../domain/entities/trip.dart';
import '../controllers/transaction_controller.dart';
import '../widgets/expense_split_selector.dart';
import 'candidate_review_page.dart';

enum ExpenseInputMode { manual, image, voice, text }

/// Shared draft model populated by Manual, Image OCR, Voice, or Text extraction.
class ExpenseDraft {
  final DateTime date;
  final int? amount;
  final String vendor;
  final int? categoryId;
  final int? walletId;
  final String? paymentMethod;
  final String taxIncluded;
  final String invoiceNumber;
  final int? tripId;

  /// Standalone group scope (canonical GroupBudget id). Never combined with a
  /// Trip: an Event expense uses [tripId] only.
  final int? groupBudgetId;
  final String markAs;
  final Uint8List? receiptBytes;
  final String notes;
  final ExpenseInputMode sourceMode;
  final bool isUncertain;
  final String? reviewMessage;

  const ExpenseDraft({
    required this.date,
    this.amount,
    this.vendor = '',
    this.categoryId,
    this.walletId,
    this.paymentMethod,
    this.taxIncluded = '',
    this.invoiceNumber = '',
    this.tripId,
    this.groupBudgetId,
    this.markAs = 'Chi tiêu cá nhân',
    this.receiptBytes,
    this.notes = '',
    this.sourceMode = ExpenseInputMode.manual,
    this.isUncertain = false,
    this.reviewMessage,
  });
}

/// A draft for ONE parser candidate. The amount is the candidate's exact amount
/// (never zero-defaulted); the user reviews every field before anything is saved.
ExpenseDraft candidateDraft(
  ParsedExpenseCandidate c, {
  int? tripId,
  int? groupBudgetId,
  required ExpenseInputMode mode,
  Uint8List? receiptBytes,
  String? fallbackNote,
}) {
  final from = switch (mode) {
    ExpenseInputMode.image => 'ảnh hóa đơn',
    ExpenseInputMode.voice => 'giọng nói',
    _ => 'văn bản',
  };
  return ExpenseDraft(
    date: c.date,
    amount: c.amount > 0 ? c.amount : null,
    vendor: c.title,
    categoryId: c.categoryId,
    tripId: tripId,
    groupBudgetId: groupBudgetId,
    receiptBytes: receiptBytes,
    notes: c.note ?? fallbackNote ?? '',
    sourceMode: mode,
    isUncertain: c.isUncertain,
    reviewMessage:
        c.uncertaintyReason ??
        'Đã điền nháp từ $from. Vui lòng kiểm tra lại trước khi lưu.',
  );
}

/// Compact 4-mode action sheet opened by the (+) lime dock button.
class AddExpenseModeSheet extends StatelessWidget {
  const AddExpenseModeSheet({super.key});

  static Future<void> show(
    BuildContext context, {
    int? tripId,
    int? groupBudgetId,
  }) async {
    final mode = await showModalBottomSheet<ExpenseInputMode>(
      context: context,
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? BbColors.darkSurface
          : BbColors.surface,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => const AddExpenseModeSheet(),
    );
    if (mode == null || !context.mounted) return;

    switch (mode) {
      case ExpenseInputMode.manual:
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => RecordExpensePage(
              initialDraft: ExpenseDraft(
                date: DateTime.now(),
                tripId: tripId,
                groupBudgetId: groupBudgetId,
                sourceMode: ExpenseInputMode.manual,
              ),
            ),
          ),
        );
        break;
      case ExpenseInputMode.image:
        await _handleImageMode(context, tripId: tripId, groupBudgetId: groupBudgetId);
        break;
      case ExpenseInputMode.voice:
        await _handleVoiceMode(context, tripId: tripId, groupBudgetId: groupBudgetId);
        break;
      case ExpenseInputMode.text:
        await _handleTextMode(context, tripId: tripId, groupBudgetId: groupBudgetId);
        break;
    }
  }

  static Future<void> _handleImageMode(
    BuildContext context, {
    int? tripId,
    int? groupBudgetId,
  }) async {
    final img = await ImagePickerHelper.showImageSourceDialog(context);
    if (img == null || !context.mounted) return;

    final parser = context.read<AiParserService>();
    ExpenseDraft draft;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _AiParsingDialog(label: 'Đang đọc hóa đơn...'),
    );

    try {
      final candidates = await parser.parseExpenseImage(
        imageBase64: base64Encode(img.bytes),
        imageMimeType: img.mimeType,
      );
      if (context.mounted) Navigator.of(context).pop();
      if (candidates.length > 1) {
        // Every extracted row is kept for individual review (never only the
        // first one): the list records saved / skipped / uncertain per row.
        if (!context.mounted) return;
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => CandidateReviewPage(
              candidates: candidates,
              tripId: tripId,
              groupBudgetId: groupBudgetId,
              mode: ExpenseInputMode.image,
              receiptBytes: img.bytes,
            ),
          ),
        );
        return;
      }
      if (candidates.isNotEmpty) {
        draft = candidateDraft(
          candidates.first,
          tripId: tripId,
          groupBudgetId: groupBudgetId,
          mode: ExpenseInputMode.image,
          receiptBytes: img.bytes,
        );
      } else {
        draft = ExpenseDraft(
          date: DateTime.now(),
          tripId: tripId,
          groupBudgetId: groupBudgetId,
          receiptBytes: img.bytes,
          sourceMode: ExpenseInputMode.image,
          isUncertain: true,
          reviewMessage: 'Không trích xuất được đầy đủ thông tin từ ảnh. Bạn có thể nhập bổ sung bên dưới.',
        );
      }
    } catch (e) {
      if (context.mounted) Navigator.of(context).pop();
      draft = ExpenseDraft(
        date: DateTime.now(),
        tripId: tripId,
        groupBudgetId: groupBudgetId,
        receiptBytes: img.bytes,
        sourceMode: ExpenseInputMode.image,
        isUncertain: true,
        reviewMessage: e is ApiDataException
            ? 'Kết quả đọc hóa đơn không hợp lệ nên không dùng. Bạn có thể nhập thủ công.'
            : 'Dịch vụ AI tạm thời không phản hồi. Bạn có thể nhập thủ công.',
      );
    }

    if (!context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => RecordExpensePage(initialDraft: draft)),
    );
  }

  static Future<void> _handleVoiceMode(
    BuildContext context, {
    int? tripId,
    int? groupBudgetId,
  }) async {
    final transcript = await showDialog<String>(
      context: context,
      builder: (_) => const _VoiceCaptureDialog(),
    );
    if (!context.mounted) return;
    if (transcript == null || transcript.trim().isEmpty) {
      return;
    }
    await _parseTextAndOpenForm(
      context,
      text: transcript.trim(),
      mode: ExpenseInputMode.voice,
      tripId: tripId,
      groupBudgetId: groupBudgetId,
    );
  }

  static Future<void> _handleTextMode(
    BuildContext context, {
    int? tripId,
    int? groupBudgetId,
  }) async {
    final ctrl = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: BbColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(
          'Phân tích từ văn bản',
          style: BbTypography.sectionTitle(size: 22),
        ),
        content: TextField(
          controller: ctrl,
          maxLines: 4,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Ví dụ: Ăn trưa Highlands 85k, Grab 45k',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Phân tích'),
          ),
        ],
      ),
    );
    if (!context.mounted || text == null || text.isEmpty) return;

    await _parseTextAndOpenForm(
      context,
      text: text,
      mode: ExpenseInputMode.text,
      tripId: tripId,
      groupBudgetId: groupBudgetId,
    );
  }

  static Future<void> _parseTextAndOpenForm(
    BuildContext context, {
    required String text,
    required ExpenseInputMode mode,
    int? tripId,
    int? groupBudgetId,
  }) async {
    final parser = context.read<AiParserService>();
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) =>
          const _AiParsingDialog(label: 'Đang phân tích chi tiêu...'),
    );

    ExpenseDraft draft;
    try {
      final candidates = await parser.parseExpenses(text);
      if (context.mounted) Navigator.of(context).pop();
      if (candidates.length > 1) {
        if (!context.mounted) return;
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => CandidateReviewPage(
              candidates: candidates,
              tripId: tripId,
              groupBudgetId: groupBudgetId,
              mode: mode,
            ),
          ),
        );
        return;
      }
      if (candidates.isNotEmpty) {
        draft = candidateDraft(
          candidates.first,
          tripId: tripId,
          groupBudgetId: groupBudgetId,
          mode: mode,
          fallbackNote: text,
        );
      } else {
        draft = ExpenseDraft(
          date: DateTime.now(),
          tripId: tripId,
          groupBudgetId: groupBudgetId,
          notes: text,
          sourceMode: mode,
          isUncertain: true,
          reviewMessage: 'Không bóc tách được số tiền hoặc danh mục rõ ràng. Vui lòng hoàn thiện bên dưới.',
        );
      }
    } catch (e) {
      if (context.mounted) Navigator.of(context).pop();
      draft = ExpenseDraft(
        date: DateTime.now(),
        tripId: tripId,
        groupBudgetId: groupBudgetId,
        notes: text,
        sourceMode: mode,
        isUncertain: true,
        reviewMessage: e is ApiDataException
            ? 'Kết quả phân tích không hợp lệ nên không dùng. Đã giữ nguyên nội dung để bạn nhập tay.'
            : 'Không thể kết nối AI parser. Đã giữ nguyên nội dung để bạn nhập tay.',
      );
    }

    if (!context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => RecordExpensePage(initialDraft: draft)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final options = [
      (
        ExpenseInputMode.manual,
        'Nhập thủ công',
        'Điền đầy đủ thông tin hóa đơn',
        Icons.edit_outlined,
        BbColors.sageSoft,
      ),
      (
        ExpenseInputMode.image,
        'Quét hóa đơn',
        'Chụp hoặc chọn ảnh để AI bóc tách',
        Icons.document_scanner_outlined,
        BbColors.peachSoft,
      ),
      (
        ExpenseInputMode.voice,
        'Giọng nói',
        'Đọc nhanh khoản chi tiêu vừa trả',
        Icons.mic_none_rounded,
        BbColors.lavenderSoft,
      ),
      (
        ExpenseInputMode.text,
        'Phân tích văn bản',
        'Dán tin nhắn hoặc ghi chú chi tiêu',
        Icons.text_fields_rounded,
        BbColors.sageSoft,
      ),
    ];

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Thêm chi tiêu',
              style: BbTypography.sectionTitle(
                size: 25,
                color: BbColors.primaryTextOn(
                  Theme.of(context).brightness == Brightness.dark,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Chọn phương thức nhập — mọi chế độ đều đi qua biểu mẫu kiểm tra trước khi lưu.',
              style: BbTypography.body(
                size: 13.5,
                color: Theme.of(context).brightness == Brightness.dark
                    ? BbColors.darkMuted
                    : BbColors.muted,
              ),
            ),
            const SizedBox(height: 14),
            for (final opt in options) ...[
              IvoryPanel(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                borderRadius: 18,
                onTap: () => Navigator.of(context).pop(opt.$1),
                child: Row(
                  children: [
                    PastelIconTile(
                      icon: opt.$4,
                      backgroundColor: opt.$5,
                      size: 42,
                      iconSize: 20,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            opt.$2,
                            style: BbTypography.label(
                              size: 14.5,
                              color: BbColors.primaryTextOn(
                                Theme.of(context).brightness == Brightness.dark,
                              ),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            opt.$3,
                            style: BbTypography.metadata(
                              size: 12,
                              color:
                                  Theme.of(context).brightness == Brightness.dark
                                  ? BbColors.darkMuted
                                  : BbColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: BbColors.muted,
                      size: 20,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
          ],
        ),
      ),
    );
  }
}

/// R05 — Full-page Record Expense Form shared across all 4 input modes.
/// Hooks for an expense that starts from a PROPOSAL (Buddy): [beforeSubmit]
/// persists "submitted" first (false = send nothing), [afterSubmit] records the
/// known result (a confirmed transaction id, or a definite rejection). An
/// unknown outcome calls neither result, so the proposal stays blocked.
class ExpenseSubmitHooks {
  final Future<bool> Function() beforeSubmit;
  final Future<void> Function({int? transactionId, bool rejected}) afterSubmit;
  const ExpenseSubmitHooks({
    required this.beforeSubmit,
    required this.afterSubmit,
  });
}

class RecordExpensePage extends StatefulWidget {
  final ExpenseDraft? initialDraft;

  /// Edit mode: the expense to change. The form re-reads the CURRENT server
  /// record first, keeps its scope (personal / the same Event) and sends one PUT.
  final Transaction? existing;

  /// Proposal-originated expense (see [ExpenseSubmitHooks]).
  final ExpenseSubmitHooks? hooks;

  const RecordExpensePage({
    super.key,
    this.initialDraft,
    this.existing,
    this.hooks,
  });

  @override
  State<RecordExpensePage> createState() => _RecordExpensePageState();
}

class _RecordExpensePageState extends State<RecordExpensePage> {
  final _formKey = GlobalKey<FormState>();

  late DateTime _date;
  late final TextEditingController _amountCtrl;
  late final TextEditingController _vendorCtrl;
  late final TextEditingController _taxCtrl;
  late final TextEditingController _invoiceCtrl;
  late final TextEditingController _notesCtrl;

  int? _categoryId;
  int? _walletId;
  int? _tripId;
  int? _groupBudgetId;

  /// Standalone group supplied by the launcher (group workspace): fixed scope,
  /// like [_lockedTripId] for an Event.
  int? _lockedGroupBudgetId;

  /// Event supplied by the launcher (Event Details). While set, the form is an
  /// Event-specific flow: the event and its classification cannot be changed
  /// here, and AI output never overrides it (drafts take it from the launcher,
  /// not from parsed candidates). `null` keeps the global flow fully editable.
  int? _lockedTripId;
  String _markAs = 'Chi tiêu cá nhân';
  Uint8List? _receiptBytes;
  bool _isDirty = false;
  bool _isSaving = false;
  late ExpenseInputMode _sourceMode;
  String? _reviewMessage;

  static const _eventMark = 'Chi tiêu sự kiện';
  static const _groupMark = 'Chi tiêu nhóm';

  final ExpenseSplitController _split = ExpenseSplitController();
  bool get _isEdit => widget.existing != null;
  Transaction? _current; // edit: the server record the review started from
  bool _loadingCurrent = false;
  String? _currentError;
  bool _hadSplits = false;
  bool _splitTouched = false;

  List<String> get _markOptions => [
    'Chi tiêu cá nhân',
    _eventMark,
    'Hoàn ứng / Chia sẻ',
    if (_lockedGroupBudgetId != null) _groupMark,
  ];

  /// Active members offered for the explicit split review: the Event's or the
  /// standalone group's. Null when their list is not loaded.
  List<TripMember>? _scopeMembers(BuildContext context) {
    final tripId = _lockedTripId ?? _tripId;
    if (tripId != null) {
      return context.watch<TripController>().findById(tripId)?.members;
    }
    final gid = _lockedGroupBudgetId ?? _groupBudgetId;
    if (gid == null) return null;
    return context.watch<GroupBudgetController>().membersOf(gid);
  }

  @override
  void initState() {
    super.initState();
    final d = widget.initialDraft;
    _date = d?.date ?? DateTime.now();
    _amountCtrl = TextEditingController(
      text: d?.amount != null && d!.amount! > 0 ? d.amount.toString() : '',
    );
    _vendorCtrl = TextEditingController(text: d?.vendor ?? '');
    _taxCtrl = TextEditingController(text: d?.taxIncluded ?? '');
    _invoiceCtrl = TextEditingController(text: d?.invoiceNumber ?? '');
    _notesCtrl = TextEditingController(text: d?.notes ?? '');
    _categoryId = d?.categoryId;
    _walletId = d?.walletId;
    _tripId = d?.tripId;
    _lockedTripId = d?.tripId;
    _groupBudgetId = d?.groupBudgetId;
    _lockedGroupBudgetId = d?.groupBudgetId;
    // Event-specific flow: the classification is always the event expense
    // (the draft's default markAs is "personal" and must not win here).
    _markAs = _lockedTripId != null
        ? _eventMark
        : _lockedGroupBudgetId != null
        ? _groupMark
        : (d?.markAs ?? 'Chi tiêu cá nhân');
    _receiptBytes = d?.receiptBytes;
    _sourceMode = d?.sourceMode ?? ExpenseInputMode.manual;
    _reviewMessage = d?.reviewMessage;

    if (d != null &&
        (d.vendor.isNotEmpty || d.amount != null || d.receiptBytes != null)) {
      _isDirty = true;
    }

    final ex = widget.existing;
    if (ex != null) {
      // Edit: scope is fixed (an Event expense stays in its Event, a personal
      // one stays personal). Values are refreshed from the server below.
      _applyRecord(ex);
      _markAs = ex.tripId != null
          ? _eventMark
          : ex.groupBudgetId != null
          ? _groupMark
          : 'Chi tiêu cá nhân';
      _lockedTripId = ex.tripId;
      _lockedGroupBudgetId = ex.tripId == null ? ex.groupBudgetId : null;
      WidgetsBinding.instance.addPostFrameCallback((_) => _loadCurrent());
    }
  }

  void _applyRecord(Transaction t) {
    _amountCtrl.text = t.amount.toString();
    _vendorCtrl.text = t.title;
    _notesCtrl.text = t.note ?? '';
    _date = t.date;
    _categoryId = t.categoryId;
    _walletId = t.walletId;
    _tripId = t.tripId;
    _groupBudgetId = t.tripId == null ? t.groupBudgetId : null;
  }

  Future<void> _loadCurrent() async {
    final id = widget.existing?.id;
    if (id == null) return;
    setState(() {
      _loadingCurrent = true;
      _currentError = null;
    });
    final txCtrl = context.read<TransactionController>();
    final tripCtrl = context.read<TripController>();
    try {
      final cur = await txCtrl.fetchCurrent(id);
      if (!mounted) return;
      if (cur == null) {
        setState(() {
          _loadingCurrent = false;
          _currentError = 'Không tìm thấy giao dịch này trên máy chủ.';
        });
        return;
      }
      List<ExpenseSplitShare>? shares;
      final tripId = cur.tripId;
      if (tripId != null) {
        final trip = tripCtrl.findById(tripId);
        if (trip == null) {
          throw StateError('event not loaded');
        }
        shares = await tripCtrl.loadSplits(trip, id);
      } else if (cur.groupBudgetId != null) {
        // Standalone group expense: the shares come from the group endpoint.
        shares = await context.read<GroupBudgetRepo>().splits(
          cur.groupBudgetId!,
          id,
        );
      }
      if (!mounted) return;
      setState(() {
        _current = cur;
        _applyRecord(cur);
        if (shares != null) {
          _hadSplits = shares.isNotEmpty;
          _split.load(
            participants: shares.map((s) => s.userId),
            mode: SplitMode.manual,
            manualAmounts: {for (final s in shares) s.userId: s.shareAmount},
          );
        }
        _loadingCurrent = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadingCurrent = false;
        _currentError = 'Chưa tải được dữ liệu hiện tại của giao dịch (hoặc phân bổ của sự kiện). Chưa thể sửa; hãy thử lại.';
      });
    }
  }

  @override
  void dispose() {
    _split.dispose();
    _amountCtrl.dispose();
    _vendorCtrl.dispose();
    _taxCtrl.dispose();
    _invoiceCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<bool> _confirmDiscard() async {
    if (!_isDirty) return true;
    final res = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: BbColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text('Bỏ thay đổi?', style: BbTypography.sectionTitle(size: 22)),
        content: Text(
          'Bạn có thông tin chi tiêu chưa lưu. Rời khỏi màn hình sẽ mất bản nháp hiện tại.',
          style: BbTypography.body(size: 14, color: BbColors.muted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Ở lại'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: BbColors.terracottaText,
            ),
            child: const Text('Bỏ nháp'),
          ),
        ],
      ),
    );
    return res == true;
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() {
        _date = picked;
        _isDirty = true;
      });
    }
  }

  Future<void> _pickReceipt() async {
    final img = await ImagePickerHelper.showImageSourceDialog(context);
    if (img != null && mounted) {
      setState(() {
        _receiptBytes = img.bytes;
        _isDirty = true;
      });
    }
  }

  void _viewReceiptZoom() {
    if (_receiptBytes == null) return;
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        child: Stack(
          alignment: Alignment.topRight,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: InteractiveViewer(child: Image.memory(_receiptBytes!)),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: CircleAvatar(
                backgroundColor: BbColors.ink.withValues(alpha: 0.72),
                child: IconButton(
                  icon: const Icon(Icons.close, color: BbColors.white),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _save({required bool addAnother}) async {
    if (_isSaving) return;
    if (_isEdit && (_loadingCurrent || _current == null)) {
      _showSnack(
        _currentError ?? 'Đang tải dữ liệu hiện tại của giao dịch.',
        isError: true,
      );
      return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) return;

    // Validate the ORIGINAL text (plain digits, > 0, JS-safe); never strip it.
    final amountResult = VndAmount.parse(_amountCtrl.text);
    if (!amountResult.isValid) {
      _showSnack(amountResult.message!, isError: true);
      return;
    }
    final rawAmount = amountResult.value!;

    final user = context.read<AuthController>().user;
    if (user == null) {
      _showSnack('Vui lòng đăng nhập để lưu chi tiêu.', isError: true);
      return;
    }

    final catCtrl = context.read<CategoryController>();
    final resolvedCat = _categoryId != null
        ? catCtrl.findById(_categoryId!)
        : null;
    if (_categoryId == null || resolvedCat == null) {
      _showSnack('Vui lòng chọn danh mục chi tiêu.', isError: true);
      return;
    }

    setState(() => _isSaving = true);

    // Combine optional metadata cleanly into note without inventing backend fields
    final extraParts = <String>[];
    if (_notesCtrl.text.trim().isNotEmpty) {
      extraParts.add(_notesCtrl.text.trim());
    }
    if (_taxCtrl.text.trim().isNotEmpty) {
      extraParts.add('VAT gồm: ${_taxCtrl.text.trim()}');
    }
    if (_invoiceCtrl.text.trim().isNotEmpty) {
      extraParts.add('HĐ: ${_invoiceCtrl.text.trim()}');
    }
    if (_markAs != 'Chi tiêu cá nhân' && _markAs != _groupMark) {
      extraParts.add(_markAs);
    }

    final wallet = context.read<WalletController>().findById(_walletId);

    // Event expense: the participants and mode are the user's explicit review.
    // Nothing is defaulted here (a deselected member sends nothing).
    final scopeTripId = _lockedTripId ?? _tripId;
    // Standalone group scope (never together with an Event).
    final scopeGroupId = scopeTripId != null
        ? null
        : (_lockedGroupBudgetId ?? _groupBudgetId);
    ExpenseAllocation? allocation;
    if (scopeTripId != null || scopeGroupId != null) {
      if (_isEdit && !_hadSplits && _split.selected.isEmpty) {
        allocation = null; // an unallocated Event expense stays as it is
      } else {
        final r = _split.build(rawAmount);
        if (r.error != null) {
          setState(() => _isSaving = false);
          _showSnack(r.error!, isError: true);
          return;
        }
        allocation = r.allocation;
      }
    }

    final txCtrl = context.read<TransactionController>();
    final hooks = _isEdit ? null : widget.hooks;
    if (hooks != null && !await hooks.beforeSubmit()) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      _showSnack(
        'Không thể ghi nhận trước khi lưu (đề xuất đã dùng hoặc lỗi lưu trên thiết bị). Chưa gửi yêu cầu nào.',
        isError: true,
      );
      return;
    }
    final bool ok;
    if (_isEdit) {
      final base = _current!;
      ok = await txCtrl.updateTransaction(
        base.copyWith(
          categoryId: _categoryId!,
          amount: rawAmount,
          date: _date,
          title: _vendorCtrl.text.trim(),
          note: extraParts.isEmpty ? '' : extraParts.join(' • '),
          paymentMethod: wallet?.name ?? base.paymentMethod,
          walletId: _walletId,
          allocation: allocation,
        ),
      );
    } else {
      ok = await txCtrl.addTransaction(
        userId: user.id,
        categoryId: _categoryId!,
        amount: rawAmount,
        date: _date,
        title: _vendorCtrl.text.trim(),
        note: extraParts.isEmpty ? null : extraParts.join(' • '),
        paymentMethod: wallet?.name,
        walletId: _walletId,
        tripId: scopeTripId,
        groupBudgetId: scopeGroupId,
        paidByUserId: (scopeTripId != null || scopeGroupId != null)
            ? user.id
            : null,
        // MANUAL for typed entry; AI when the parser produced the draft (the
        // user's edits keep AI provenance). Only these two values exist.
        inputSource: _sourceMode == ExpenseInputMode.manual ? 'MANUAL' : 'AI',
        allocation: allocation,
      );
    }

    if (hooks != null) {
      if (ok) {
        await hooks.afterSubmit(transactionId: txCtrl.lastCreatedId);
      } else if (!txCtrl.writeOutcomeUnknown) {
        await hooks.afterSubmit(rejected: true); // definite refusal
      }
      // unknown outcome: the proposal stays submitted (blocked)
    }

    if (!mounted) return;
    setState(() => _isSaving = false);

    if (!ok) {
      _showSnack(
        context.read<TransactionController>().errorMessage ??
            'Không thể lưu giao dịch. Dữ liệu của bạn vẫn được giữ nguyên.',
        isError: true,
      );
      return;
    }

    final savedText =
        '${_isEdit ? 'Đã cập nhật' : 'Đã lưu'}: ${_vendorCtrl.text.trim()} (${Formatters.formatVND(rawAmount)})';
    _showSnack(savedText);
    // The write is confirmed. Refresh reads are independent of it: a failure is
    // reported, with a read-only retry, but never reverses the saved expense.
    unawaited(
      FinancialRefresh.afterExpenseChange(context, user.id).then((ok) {
        if (!ok && mounted) {
          FinancialRefresh.showRefreshWarning(context, user.id);
        }
      }),
    );

    if (addAnother && !_isEdit) {
      setState(() {
        _date = DateTime.now();
        _amountCtrl.clear();
        _vendorCtrl.clear();
        _taxCtrl.clear();
        _invoiceCtrl.clear();
        _notesCtrl.clear();
        _receiptBytes = null;
        _reviewMessage = null;
        _sourceMode = ExpenseInputMode.manual;
        _isDirty = false;
      });
    } else {
      Navigator.of(context).pop(true);
    }
  }

  void _showSnack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? BbColors.terracottaText : BbColors.forest,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final categories = context.watch<CategoryController>().visibleCategories;
    final wallets = context.watch<WalletController>().wallets;
    final trips = context.watch<TripController>().trips;
    final user = context.watch<AuthController>().user;

    final sourceLabel = switch (_sourceMode) {
      ExpenseInputMode.image => 'Quét hóa đơn',
      ExpenseInputMode.voice => 'Giọng nói',
      ExpenseInputMode.text => 'Phân tích văn bản',
      ExpenseInputMode.manual => 'Thủ công',
    };

    final metrics = BbLayoutMetrics.fromWidth(MediaQuery.sizeOf(context).width);

    return PopScope(
      canPop: !_isDirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final discard = await _confirmDiscard();
        if (discard && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: BbCanvasShell(
          child: SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      metrics.gutter,
                      12,
                      metrics.gutter,
                      20,
                    ),
                    child: Form(
                      key: _formKey,
                      onChanged: () => _isDirty = true,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          EditorialHeaderBlock(
                            headline: _isEdit
                                ? 'Sửa chi tiêu'
                                : 'Ghi chép chi tiêu',
                            subtitle: 'Ghi nhận rõ ràng từng khoản chi cho cá nhân hoặc sự kiện.',
                            userName: user?.name,
                            showActions: false,
                            onBack: () async {
                              if (await _confirmDiscard() && context.mounted) {
                                Navigator.of(context).pop();
                              }
                            },
                          ),
                          const SizedBox(height: 16),

                          if (_isEdit && _loadingCurrent)
                            const Padding(
                              padding: EdgeInsets.only(bottom: 12),
                              child: LinearProgressIndicator(),
                            ),
                          if (_isEdit && _currentError != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Row(
                                key: const ValueKey('edit_load_error'),
                                children: [
                                  Expanded(
                                    child: Text(
                                      _currentError!,
                                      style: BbTypography.metadata(
                                        size: 12.5,
                                        color: BbColors.terracottaText,
                                      ),
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: _loadCurrent,
                                    child: const Text('Thử lại'),
                                  ),
                                ],
                              ),
                            ),
                          if (_reviewMessage != null) ...[
                            _OrigamiUnfoldBanner(
                              child: PastelInsightCard(
                                useLavender: true,
                                padding: const EdgeInsets.all(14),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const PastelIconTile(
                                      icon: Icons.auto_awesome_outlined,
                                      backgroundColor: BbColors.lavender,
                                      size: 36,
                                      iconSize: 18,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  'Kiểm tra thông tin đã trích xuất',
                                                  style: BbTypography.label(
                                                    size: 13.5,
                                                  ),
                                                ),
                                              ),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 3,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: BbColors.surface,
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                        BbRadii.pill,
                                                      ),
                                                ),
                                                child: Text(
                                                  sourceLabel,
                                                  style: BbTypography.metadata(
                                                    size: 10.5,
                                                    color: BbColors.forest,
                                                    weight: FontWeight.w600,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            _reviewMessage!,
                                            style: BbTypography.body(
                                              size: 12.5,
                                              color: BbColors.muted,
                                            ),
                                          ),
                                          if (_vendorCtrl.text.isNotEmpty ||
                                              _amountCtrl.text.isNotEmpty) ...[
                                            const SizedBox(height: 8),
                                            Wrap(
                                              spacing: 6,
                                              runSpacing: 6,
                                              children: [
                                                if (_vendorCtrl.text.isNotEmpty)
                                                  _DraftChip(
                                                    label:
                                                        'Nơi chi: ${_vendorCtrl.text}',
                                                  ),
                                                if (_amountCtrl.text.isNotEmpty)
                                                  _DraftChip(
                                                    label:
                                                        'Số tiền: ${Formatters.formatVND(VndAmount.parse(_amountCtrl.text).value ?? 0)}',
                                                  ),
                                              ],
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                          ],

                          IvoryPanel(
                            padding: const EdgeInsets.all(16),
                            borderRadius: 24,
                            child: LayoutBuilder(
                              builder: (context, constraints) {
                                final twoCol = constraints.maxWidth >= 420;

                                final dateField = _LabeledField(
                                  label: 'Ngày',
                                  child: InkWell(
                                    onTap: _pickDate,
                                    borderRadius: BorderRadius.circular(
                                      BbRadii.input,
                                    ),
                                    child: InputDecorator(
                                      decoration: const InputDecoration(
                                        prefixIcon: Icon(
                                          Icons.calendar_today_outlined,
                                          size: 18,
                                        ),
                                      ),
                                      child: Text(
                                        Formatters.formatDate(_date),
                                        style: BbTypography.uiAmount(
                                          size: 14.5,
                                          weight: FontWeight.w500,
                                          color: BbColors.primaryTextOn(
                                            Theme.of(context).brightness ==
                                                Brightness.dark,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                );

                                final amountField = _LabeledField(
                                  label: 'Số tiền đã trả (₫)',
                                  child: TextFormField(
                                    controller: _amountCtrl,
                                    keyboardType: TextInputType.number,
                                    // no digit filter: the original text is validated (VndAmount), never rewritten
                                    style: BbTypography.uiAmount(
                                      size: 16,
                                      color: BbColors.forest,
                                      weight: FontWeight.w700,
                                    ),
                                    decoration: InputDecoration(
                                      hintText: '0',
                                      suffixText: '₫',
                                      enabledBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(
                                          BbRadii.input,
                                        ),
                                        borderSide: const BorderSide(
                                          color: BbColors.sage,
                                          width: 1.5,
                                        ),
                                      ),
                                    ),
                                    validator: (v) => VndAmount.validate(v),
                                  ),
                                );

                                final categoryField = _LabeledField(
                                  label: 'Danh mục',
                                  child: DropdownButtonFormField<int>(
                                    initialValue:
                                        categories.any(
                                          (c) => c.id == _categoryId,
                                        )
                                        ? _categoryId
                                        : null,
                                    isExpanded: true,
                                    decoration: const InputDecoration(
                                      hintText: 'Chọn danh mục',
                                      prefixIcon: Icon(
                                        Icons.category_outlined,
                                        size: 18,
                                      ),
                                    ),
                                    items: categories
                                        .map(
                                          (c) => DropdownMenuItem(
                                            value: c.id,
                                            child: Text(
                                              c.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        )
                                        .toList(),
                                    onChanged: (v) => setState(() {
                                      _categoryId = v;
                                      _isDirty = true;
                                    }),
                                    validator: (v) =>
                                        v == null ? 'Chọn danh mục' : null,
                                  ),
                                );

                                final walletField = _LabeledField(
                                  label: 'Thanh toán bằng',
                                  child: DropdownButtonFormField<int?>(
                                    initialValue:
                                        wallets.any((w) => w.id == _walletId)
                                        ? _walletId
                                        : null,
                                    isExpanded: true,
                                    decoration: const InputDecoration(
                                      hintText: 'Chọn ví',
                                      prefixIcon: Icon(
                                        Icons.account_balance_wallet_outlined,
                                        size: 18,
                                      ),
                                    ),
                                    items: [
                                      const DropdownMenuItem<int?>(
                                        value: null,
                                        child: Text(
                                          'Không gắn ví (không trừ số dư)',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      ...wallets.map(
                                        (w) => DropdownMenuItem<int?>(
                                          value: w.id,
                                          child: Text(
                                            w.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ),
                                    ],
                                    onChanged: (v) => setState(() {
                                      _walletId = v;
                                      _isDirty = true;
                                    }),
                                  ),
                                );

                                final taxField = _LabeledField(
                                  label: 'Thuế VAT đã gồm (tùy chọn)',
                                  child: TextFormField(
                                    controller: _taxCtrl,
                                    keyboardType: TextInputType.number,
                                    inputFormatters: [
                                      FilteringTextInputFormatter.digitsOnly,
                                    ],
                                    decoration: const InputDecoration(
                                      hintText: '0 ₫',
                                      prefixIcon: Icon(
                                        Icons.percent_rounded,
                                        size: 18,
                                      ),
                                    ),
                                  ),
                                );

                                final invoiceField = _LabeledField(
                                  label: 'Số hóa đơn (tùy chọn)',
                                  child: TextFormField(
                                    controller: _invoiceCtrl,
                                    decoration: const InputDecoration(
                                      hintText: 'HD-...',
                                      prefixIcon: Icon(
                                        Icons.receipt_outlined,
                                        size: 18,
                                      ),
                                    ),
                                  ),
                                );

                                final eventProjectField = _LabeledField(
                                  label: _lockedTripId != null
                                      ? 'Sự kiện / Dự án'
                                      : 'Sự kiện / Dự án (tùy chọn)',
                                  child: DropdownButtonFormField<int?>(
                                    initialValue:
                                        trips.any((t) => t.id == _tripId)
                                        ? _tripId
                                        : null,
                                    isExpanded: true,
                                    decoration: const InputDecoration(
                                      hintText: 'Không gắn sự kiện',
                                      prefixIcon: Icon(
                                        Icons.celebration_outlined,
                                        size: 18,
                                      ),
                                    ),
                                    items: [
                                      const DropdownMenuItem<int?>(
                                        value: null,
                                        child: Text(
                                          'Cá nhân (Không)',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      ...trips.map(
                                        (t) => DropdownMenuItem<int?>(
                                          value: t.id,
                                          child: Text(
                                            t.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ),
                                    ],
                                    onChanged:
                                        (_lockedTripId != null || _isEdit)
                                        ? null
                                        : (v) => setState(() {
                                            _tripId = v;
                                            _isDirty = true;
                                          }),
                                  ),
                                );

                                final markField = _LabeledField(
                                  label: 'Đánh dấu là',
                                  child: DropdownButtonFormField<String>(
                                    initialValue: _markAs,
                                    isExpanded: true,
                                    decoration: const InputDecoration(
                                      prefixIcon: Icon(
                                        Icons.bookmark_outline_rounded,
                                        size: 18,
                                      ),
                                    ),
                                    items: _markOptions
                                        .map(
                                          (m) => DropdownMenuItem(
                                            value: m,
                                            child: Text(
                                              m,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        )
                                        .toList(),
                                    onChanged:
                                        (_lockedTripId != null ||
                                            _lockedGroupBudgetId != null ||
                                            _isEdit)
                                        ? null
                                        : (v) => setState(() {
                                            _markAs = v ?? _markOptions.first;
                                            _isDirty = true;
                                          }),
                                  ),
                                );

                                final groupName = _lockedGroupBudgetId == null
                                    ? null
                                    : context
                                          .watch<GroupBudgetController>()
                                          .findById(_lockedGroupBudgetId!)
                                          ?.name;
                                final projectField = _lockedGroupBudgetId == null
                                    ? eventProjectField
                                    : _LabeledField(
                                        label: 'Nhóm chi tiêu',
                                        child: InputDecorator(
                                          key: const ValueKey('locked_group_field'),
                                          decoration: const InputDecoration(
                                            prefixIcon: Icon(
                                              Icons.groups_outlined,
                                              size: 18,
                                            ),
                                          ),
                                          child: Text(
                                            groupName ?? 'Nhóm #$_lockedGroupBudgetId',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      );

                                Widget rowOrCol(Widget left, Widget right) {
                                  if (!twoCol) {
                                    return Column(
                                      children: [
                                        left,
                                        const SizedBox(height: 14),
                                        right,
                                      ],
                                    );
                                  }
                                  return Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(child: left),
                                      const SizedBox(width: 12),
                                      Expanded(child: right),
                                    ],
                                  );
                                }

                                return Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    // Row 1: Date · Amount paid
                                    rowOrCol(dateField, amountField),
                                    const SizedBox(height: 14),

                                    // Row 2: Paid to (full width)
                                    _LabeledField(
                                      label: 'Chi trả cho',
                                      child: TextFormField(
                                        controller: _vendorCtrl,
                                        decoration: const InputDecoration(
                                          hintText: 'Ví dụ: Highlands Coffee, Grab, VinMart...',
                                          prefixIcon: Icon(
                                            Icons.storefront_outlined,
                                            size: 18,
                                          ),
                                        ),
                                        validator: (v) {
                                          if (v == null || v.trim().isEmpty) {
                                            return 'Vui lòng nhập nơi chi hoặc tên khoản chi';
                                          }
                                          return null;
                                        },
                                      ),
                                    ),
                                    const SizedBox(height: 14),

                                    // Row 3: Category · Paid with
                                    rowOrCol(categoryField, walletField),
                                    const SizedBox(height: 14),

                                    // Row 4: Sales tax · Invoice no
                                    rowOrCol(taxField, invoiceField),
                                    const SizedBox(height: 14),

                                    // Row 5: Project/Event · Mark as
                                    rowOrCol(projectField, markField),
                                    const SizedBox(height: 16),

                                    if ((_lockedTripId ?? _tripId) != null ||
                                        (_lockedGroupBudgetId ??
                                                _groupBudgetId) !=
                                            null) ...[
                                      Builder(
                                        builder: (context) {
                                          final scopeMembers = _scopeMembers(
                                            context,
                                          );
                                          if (scopeMembers == null ||
                                              scopeMembers.isEmpty) {
                                            return Text(
                                              'Chưa tải được danh sách thành viên nên chưa thể chia khoản chi.',
                                              key: const ValueKey(
                                                'split_members_missing',
                                              ),
                                              style: BbTypography.metadata(
                                                size: 12.5,
                                                color: BbColors.terracottaText,
                                              ),
                                            );
                                          }
                                          // First time on a NEW Event expense: the
                                          // active members are offered pre-checked,
                                          // visible and editable (never hidden).
                                          if (!_isEdit &&
                                              _split.selected.isEmpty &&
                                              !_splitTouched) {
                                            WidgetsBinding.instance
                                                .addPostFrameCallback((_) {
                                                  if (!mounted ||
                                                      _splitTouched) {
                                                    return;
                                                  }
                                                  _splitTouched = true;
                                                  _split.load(
                                                    participants: scopeMembers
                                                        .map((m) => m.userId),
                                                  );
                                                });
                                          }
                                          return ExpenseSplitSelector(
                                            controller: _split,
                                            members: scopeMembers,
                                            currentUserId: user?.id,
                                            total: VndAmount.parse(
                                              _amountCtrl.text,
                                            ).value,
                                          );
                                        },
                                      ),
                                      const SizedBox(height: 16),
                                    ],

                                    // Row 6: Receipt photo
                                    _LabeledField(
                                      label: 'Ảnh hóa đơn (chỉ để đọc thông tin, không được lưu cùng khoản chi)',
                                      child: Container(
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: BbColors.canvas,
                                          borderRadius: BorderRadius.circular(
                                            BbRadii.input,
                                          ),
                                          border: Border.all(
                                            color: BbColors.border,
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            if (_receiptBytes != null)
                                              Stack(
                                                clipBehavior: Clip.none,
                                                children: [
                                                  GestureDetector(
                                                    onTap: _viewReceiptZoom,
                                                    child: ClipRRect(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            12,
                                                          ),
                                                      child: Image.memory(
                                                        _receiptBytes!,
                                                        width: 96,
                                                        height: 96,
                                                        fit: BoxFit.cover,
                                                      ),
                                                    ),
                                                  ),
                                                  Positioned(
                                                    top: -6,
                                                    right: -6,
                                                    child: InkWell(
                                                      onTap: () => setState(
                                                        () => _receiptBytes =
                                                            null,
                                                      ),
                                                      child: const CircleAvatar(
                                                        radius: 12,
                                                        backgroundColor:
                                                            BbColors.ink,
                                                        child: Icon(
                                                          Icons.close,
                                                          size: 14,
                                                          color: BbColors.white,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              )
                                            else
                                              Container(
                                                width: 82,
                                                height: 82,
                                                decoration: BoxDecoration(
                                                  color: BbColors.surface,
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                  border: Border.all(
                                                    color: BbColors.border,
                                                  ),
                                                ),
                                                child: const Icon(
                                                  Icons.receipt_long_outlined,
                                                  color: BbColors.muted,
                                                  size: 28,
                                                ),
                                              ),
                                            const SizedBox(width: 14),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    _receiptBytes != null
                                                        ? 'Chạm ảnh để phóng to'
                                                        : 'Đính kèm ảnh phiếu thu hoặc hóa đơn',
                                                    style:
                                                        BbTypography.metadata(
                                                          size: 12,
                                                        ),
                                                  ),
                                                  const SizedBox(height: 8),
                                                  OutlinedButton.icon(
                                                    onPressed: _pickReceipt,
                                                    icon: const Icon(
                                                      Icons
                                                          .photo_camera_outlined,
                                                      size: 17,
                                                    ),
                                                    label: Text(
                                                      _receiptBytes != null
                                                          ? 'Đổi ảnh'
                                                          : 'Chọn ảnh / Chụp',
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 14),

                                    // Row 7: Notes
                                    _LabeledField(
                                      label: 'Ghi chú',
                                      child: TextFormField(
                                        controller: _notesCtrl,
                                        minLines: 3,
                                        maxLines: 5,
                                        decoration: const InputDecoration(
                                          hintText: 'Thêm mô tả ngắn cho giao dịch...',
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // Row 8: Footer Save & add another · Save (keyboard safe, no dock!)
                Container(
                  padding: EdgeInsets.fromLTRB(
                    metrics.gutter,
                    10,
                    metrics.gutter,
                    14,
                  ),
                  decoration: BoxDecoration(
                    color: BbColors.canvasBot.withValues(alpha: 0.94),
                    border: Border(
                      top: BorderSide(
                        color: BbColors.border.withValues(alpha: 0.7),
                      ),
                    ),
                  ),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final stack = constraints.maxWidth < 330;
                      final secondary = OutlinedButton(
                        onPressed: (_isSaving || _isEdit)
                            ? null
                            : () => _save(addAnother: true),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 50),
                          backgroundColor: BbColors.surface,
                        ),
                        child: const Text('Lưu & thêm tiếp'),
                      );
                      final primary = PrimaryForestButton(
                        label: _isEdit ? 'Lưu thay đổi' : 'Lưu',
                        isLoading: _isSaving,
                        onPressed: () => _save(addAnother: false),
                      );
                      if (stack) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            primary,
                            const SizedBox(height: 8),
                            secondary,
                          ],
                        );
                      }
                      return Row(
                        children: [
                          Expanded(child: secondary),
                          const SizedBox(width: 12),
                          Expanded(child: primary),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LabeledField extends StatelessWidget {
  final String label;
  final Widget child;
  const _LabeledField({required this.label, required this.child});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: BbTypography.label(
            size: 13,
            weight: FontWeight.w500,
            // Readable on the dark canvas (live smoke).
            color: BbColors.primaryTextOn(
              Theme.of(context).brightness == Brightness.dark,
            ),
          ),
        ),
        const SizedBox(height: 6),
        child,
      ],
    );
  }
}

class _OrigamiUnfoldBanner extends StatelessWidget {
  final Widget child;
  const _OrigamiUnfoldBanner({required this.child});

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 400),
      curve: BbMotion.expansionCurve,
      builder: (context, t, c) {
        final angle = (1 - t) * -0.22;
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform(
            alignment: Alignment.topCenter,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.001)
              ..rotateX(angle),
            child: c,
          ),
        );
      },
      child: child,
    );
  }
}

class _DraftChip extends StatelessWidget {
  final String label;
  const _DraftChip({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: BbColors.surface.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(BbRadii.pill),
        border: Border.all(color: BbColors.border),
      ),
      child: Text(
        label,
        style: BbTypography.metadata(
          size: 11,
          color: BbColors.ink,
          weight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _AiParsingDialog extends StatefulWidget {
  final String label;
  const _AiParsingDialog({required this.label});

  @override
  State<_AiParsingDialog> createState() => _AiParsingDialogState();
}

class _AiParsingDialogState extends State<_AiParsingDialog>
    with SingleTickerProviderStateMixin {
  late final AnimationController _scanCtrl;

  @override
  void initState() {
    super.initState();
    _scanCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _scanCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return AlertDialog(
      backgroundColor: BbColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 140,
            height: 86,
            decoration: BoxDecoration(
              color: BbColors.canvas,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: BbColors.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 72,
                        height: 8,
                        decoration: BoxDecoration(
                          color: BbColors.border,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        width: 100,
                        height: 6,
                        decoration: BoxDecoration(
                          color: BbColors.border.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      const Spacer(),
                      Container(
                        width: 54,
                        height: 10,
                        decoration: BoxDecoration(
                          color: BbColors.sage,
                          borderRadius: BorderRadius.circular(5),
                        ),
                      ),
                    ],
                  ),
                ),
                AnimatedBuilder(
                  animation: _scanCtrl,
                  builder: (context, _) {
                    final pos = reduceMotion
                        ? 0.45
                        : Curves.easeInOut.transform(_scanCtrl.value);
                    return Positioned(
                      left: 6,
                      right: 6,
                      top: 10 + pos * 62,
                      child: Container(
                        height: 2.5,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Colors.transparent,
                              BbColors.lavenderStrong,
                              Colors.transparent,
                            ],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: BbColors.lavenderStrong.withValues(
                                alpha: 0.55,
                              ),
                              blurRadius: 6,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            widget.label,
            style: BbTypography.body(size: 14.5, weight: FontWeight.w500),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _VoiceCaptureDialog extends StatefulWidget {
  const _VoiceCaptureDialog();

  @override
  State<_VoiceCaptureDialog> createState() => _VoiceCaptureDialogState();
}

class _VoiceCaptureDialogState extends State<_VoiceCaptureDialog> {
  final stt.SpeechToText _speech = stt.SpeechToText();
  final _textCtrl = TextEditingController();
  bool _listening = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    try {
      final ok = await _speech.initialize(
        onStatus: (s) {
          if ((s == 'done' || s == 'notListening') && mounted) {
            setState(() => _listening = false);
          }
        },
        onError: (_) {
          if (mounted) {
            setState(() {
              _listening = false;
              _error = 'Không nhận được tín hiệu micro. Bạn có thể nhập tay bên dưới.';
            });
          }
        },
      );
      if (!ok) {
        if (mounted) {
          setState(() {
            _error = 'Thiết bị chưa hỗ trợ hoặc chưa cấp quyền micro. Bạn có thể nhập câu chi tiêu bên dưới.';
          });
        }
        return;
      }
      if (!mounted) return;
      setState(() => _listening = true);
      await _speech.listen(
        listenOptions: stt.SpeechListenOptions(localeId: 'vi_VN'),
        onResult: (res) {
          if (!mounted) return;
          setState(() => _textCtrl.text = res.recognizedWords);
        },
      );
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Micro không khả dụng trên thiết bị này.';
        });
      }
    }
  }

  @override
  void dispose() {
    _speech.stop();
    _textCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: BbColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: Text(
        'Nhận diện giọng nói',
        style: BbTypography.sectionTitle(size: 22),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: _listening ? BbColors.lime : BbColors.lavenderSoft,
              shape: BoxShape.circle,
            ),
            child: Icon(
              _listening ? Icons.mic_rounded : Icons.mic_none_rounded,
              color: BbColors.forest,
              size: 28,
            ),
          ),
          const SizedBox(height: 12),
          if (_error != null)
            Text(
              _error!,
              style: BbTypography.metadata(
                size: 12,
                color: BbColors.terracottaText,
              ),
              textAlign: TextAlign.center,
            ),
          const SizedBox(height: 10),
          TextField(
            controller: _textCtrl,
            maxLines: 3,
            decoration: const InputDecoration(
              hintText: 'Nội dung ghi âm sẽ hiển thị tại đây...',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Hủy'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(context, _textCtrl.text.trim()),
          child: const Text('Tiếp tục'),
        ),
      ],
    );
  }
}
