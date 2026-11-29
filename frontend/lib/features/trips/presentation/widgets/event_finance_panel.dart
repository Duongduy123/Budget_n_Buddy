import '../../../../core/utils/vnd_amount.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../payments/payment_page.dart';

import '../../../../core/constants/api_constants.dart';
import '../../../../core/services/api_client.dart';
import '../../../../data/repos/api_trip_repo.dart';
import '../../../../domain/entities/budget.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../categories/presentation/controllers/category_controller.dart';
import '../controllers/trip_controller.dart';

class EventFinancePanel extends StatefulWidget {
  final int tripId;
  final int ownerId;

  const EventFinancePanel({
    super.key,
    required this.tripId,
    required this.ownerId,
  });

  @override
  State<EventFinancePanel> createState() => _EventFinancePanelState();
}

class _EventFinancePanelState extends State<EventFinancePanel> {
  List<Map<String, dynamic>> _members = [];
  List<CategoryBudgetLimit> _limits = [];
  int? _boundUser;
  int _requestId = 0;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final userId = context.watch<AuthController>().user?.id;
    if (_boundUser != userId) {
      _boundUser = userId;
      _members = [];
      _limits = [];
      _error = null;
      _loading = true;
      _saving = false;
      ++_requestId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _boundUser == userId && userId != null) _load();
      });
    }
  }

  @override
  void didUpdateWidget(covariant EventFinancePanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tripId != widget.tripId) {
      _members = [];
      _limits = [];
      ++_requestId;
      _load();
    }
  }

  Future<void> _load() async {
    final actor = _boundUser;
    if (actor == null) return;
    final request = ++_requestId;
    final client = context.read<ApiClient>();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await client.get(
        ApiConstants.eventMemberSummary(widget.tripId),
      ) as List;
      final limits = await ApiTripRepo(client: client)
          .getGroupCategoryLimits(widget.tripId);
      if (!mounted || actor != _boundUser || request != _requestId) return;
      setState(() {
        _members = rows
            .map((row) => Map<String, dynamic>.from(row as Map))
            .toList();
        _limits = limits;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || actor != _boundUser || request != _requestId) return;
      setState(() {
        _error = 'Không tải được công nợ và hạn mức nhóm. Vui lòng thử lại.';
        _loading = false;
      });
    }
  }

  Future<void> _write(Future<void> Function(ApiClient) operation) async {
    if (_saving || _boundUser == null) return;
    final actor = _boundUser;
    final client = context.read<ApiClient>();
    final trips = context.read<TripController>();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await operation(client);
      if (!mounted || actor != _boundUser) return;
      await trips.refresh();
      if (!mounted || actor != _boundUser) return;
      await _load();
    } catch (_) {
      if (!mounted || actor != _boundUser) return;
      setState(() {
        _error = 'Thao tác chưa hoàn tất. Hãy tải lại để kiểm tra quyền và dữ liệu hiện tại.';
      });
    } finally {
      if (mounted && actor == _boundUser) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  Future<void> _transferOwner(Map<String, dynamic> member) async {
    final actor = _boundUser;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Chuyển quyền chủ nhóm'),
        content: Text(
          'Chuyển quyền quản lý nhóm và xác nhận thanh toán cho ${member['name']}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Chuyển quyền'),
          ),
        ],
      ),
    );
    if (!mounted || actor != _boundUser || confirmed != true) return;
    await _write((client) async {
      await client.post(
        '${ApiConstants.events}/${widget.tripId}/transfer-ownership',
        body: {'userId': member['userId']},
      );
    });
  }

  Future<void> _editLimit([CategoryBudgetLimit? existing]) async {
    final actor = _boundUser;
    final categories = context
        .read<CategoryController>()
        .visibleCategories
        .where(
          (category) =>
              category.userId == null || category.userId == widget.ownerId,
        )
        .toList();
    if (categories.isEmpty) {
      setState(() {
        _error = 'Hãy tải danh mục trước khi đặt hạn mức.';
      });
      return;
    }
    if (existing != null &&
        !categories.any((category) => category.id == existing.categoryId)) {
      setState(() {
        _error = 'Danh mục này thuộc chủ nhóm trước. Bạn có thể xóa hạn mức và đặt lại bằng danh mục hiện có.';
      });
      return;
    }
    int categoryId = existing?.categoryId ?? categories.first.id;
    final amount = TextEditingController(
      text: existing?.limit.toString() ?? '',
    );
    String? validation;
    final route = DialogRoute<Map<String, int>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(
            existing == null ? 'Thêm hạn mức danh mục' : 'Sửa hạn mức danh mục',
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int>(
                initialValue: categoryId,
                items: categories
                    .map(
                      (category) => DropdownMenuItem(
                        value: category.id,
                        child: Text(category.name),
                      ),
                    )
                    .toList(),
                onChanged: existing == null
                    ? (value) {
                        if (value != null) categoryId = value;
                      }
                    : null,
                decoration: const InputDecoration(labelText: 'Danh mục'),
              ),
              TextField(
                controller: amount,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(
                  labelText: 'Hạn mức VND',
                  errorText: validation,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () {
                final limit = tryParseVnd(amount.text);
                if (limit == null || limit <= 0) {
                  setDialogState(() {
                    validation = 'Nhập số VND lớn hơn 0';
                  });
                  return;
                }
                Navigator.pop(dialogContext, {
                  'categoryId': categoryId,
                  'limit': limit,
                });
              },
              child: const Text('Lưu'),
            ),
          ],
        ),
      ),
    );
    final result = await Navigator.of(context).push(route);
    await route.completed;
    amount.dispose();
    if (!mounted || actor != _boundUser || result == null) return;
    await _write(
      (client) => ApiTripRepo(client: client).setGroupCategoryLimit(
        widget.tripId,
        result['categoryId']!,
        result['limit']!,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthController>().user?.id;
    if (user == null || user != _boundUser) return const SizedBox.shrink();
    final owner = user == widget.ownerId;
    final categories = context.watch<CategoryController>();
    String money(dynamic value) => '${readVnd(value ?? 0)}đ';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Chi tiêu và công nợ nhóm',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                IconButton(
                  tooltip: 'Tải lại',
                  onPressed: _loading || _saving ? null : _load,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            if (_loading || _saving) const LinearProgressIndicator(),
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            if (!_loading && _members.isEmpty && _error == null)
              const Text('Chưa có dữ liệu chi tiêu nhóm.'),
            for (final member in _members)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${member['name']}${member['active'] == true ? '' : ' · Đã rời nhóm'}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      'Đã trả ${money(member['totalPaid'])} · Phần chịu ${money(member['fairShare'])}',
                    ),
                    Text(
                      'Còn phải trả ${money(member['outstandingPayable'])} · Còn được nhận ${money(member['outstandingReceivable'])}',
                    ),
                    if ((member['unallocatedAmount'] as num? ?? 0) > 0)
                      Text(
                        'Khoản cũ chưa phân bổ ${money(member['unallocatedAmount'])}',
                      ),
                    if (owner)
                      Wrap(
                        spacing: 8,
                        children: [
                          if (member['active'] == true &&
                              member['userId'] != user)
                            TextButton(
                              onPressed: _saving
                                  ? null
                                  : () => _transferOwner(member),
                              child: const Text('Chuyển quyền chủ nhóm'),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => PaymentPage(
                    eventId: widget.tripId,
                    ownerId: widget.ownerId,
                  ),
                ),
              ),
              child: const Text('Payments & debt receipts'),
            ),
            const Divider(),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Hạn mức danh mục',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                if (owner)
                  IconButton(
                    tooltip: 'Thêm hạn mức',
                    onPressed: _saving ? null : _editLimit,
                    icon: const Icon(Icons.add),
                  ),
              ],
            ),
            for (final limit in _limits)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  categories.findById(limit.categoryId)?.name ??
                      'Danh mục #${limit.categoryId}',
                ),
                subtitle: Text(money(limit.limit)),
                trailing: owner
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Sửa hạn mức',
                            onPressed: _saving ? null : () => _editLimit(limit),
                            icon: const Icon(Icons.edit_outlined),
                          ),
                          IconButton(
                            tooltip: 'Xóa hạn mức',
                            onPressed: _saving
                                ? null
                                : () => _write(
                                    (client) => ApiTripRepo(client: client)
                                        .deleteGroupCategoryLimit(
                                          widget.tripId,
                                          limit.categoryId,
                                        ),
                                  ),
                            icon: const Icon(Icons.delete_outline),
                          ),
                        ],
                      )
                    : null,
              ),
          ],
        ),
      ),
    );
  }
}
