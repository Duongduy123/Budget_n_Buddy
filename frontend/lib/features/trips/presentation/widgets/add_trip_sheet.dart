import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/utils/vnd_amount.dart';
import '../../../../core/constants/formatters.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../domain/entities/trip.dart';
import '../../../../domain/repos/group_budget_repo.dart';
import '../../../../domain/repos/trip_repo.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../groups/presentation/controllers/group_budget_controller.dart';
import '../../../groups/presentation/controllers/member_import_controller.dart';
import '../../../groups/presentation/widgets/member_import_widgets.dart';
import '../../../friend_groups/presentation/controllers/friend_group_controller.dart';
import '../controllers/trip_controller.dart';

class AddTripSheet extends StatefulWidget {
  /// When set, the event is created inside this friend group and the group's active members
  /// are copied into it by the server (no separate member import).
  final int? friendGroupId;

  const AddTripSheet({super.key, this.friendGroupId});

  static Future<bool?> show(BuildContext context, {int? friendGroupId}) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AddTripSheet(friendGroupId: friendGroupId),
    );
  }

  @override
  State<AddTripSheet> createState() => _AddTripSheetState();
}

class _AddTripSheetState extends State<AddTripSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _budgetCtrl = TextEditingController();
  final _descCtrl = TextEditingController();

  DateTime _startDate = DateTime.now().add(const Duration(days: 7));
  DateTime? _endDate = DateTime.now().add(const Duration(days: 10));

  /// Optional member selection from the actor's accessible groups. Applied only
  /// after the Event exists (its server identity), one add request per user.
  MemberImportController? _import;

  /// The Event was created and its import (if any) has run: show the outcomes.
  bool _created = false;

  @override
  void initState() {
    super.initState();
    final actor = context.read<AuthController>().user?.id;
    GroupBudgetRepo? repo;
    try {
      repo = Provider.of<GroupBudgetRepo>(context, listen: false);
    } catch (_) {
      repo = null; // no group source available: the Event is created alone
    }
    if (actor != null && repo != null && widget.friendGroupId == null) {
      _import = MemberImportController(repo, actorUserId: actor)..loadSources();
    }
  }

  @override
  void dispose() {
    _import?.dispose();
    _nameCtrl.dispose();
    _budgetCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDateRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 730)),
      initialDateRange: DateTimeRange(
        start: _startDate,
        end: _endDate ?? _startDate.add(const Duration(days: 3)),
      ),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: AppColors.primary,
              onPrimary: Colors.white,
              onSurface: AppColors.textPrimary,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _startDate = picked.start;
        _endDate = picked.end;
      });
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    if (_endDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng chọn ngày kết thúc chuyến đi'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }
    if (_endDate!.isBefore(_startDate)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ngày kết thúc không thể trước ngày bắt đầu'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    final authCtrl = context.read<AuthController>();
    final user = authCtrl.user;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng đăng nhập để tạo chuyến đi'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }
    final userId = user.id;
    final userName = user.name;

    // Optional limit: empty means "no limit"; anything else must be exact
    // plain digits > 0 within the safe bound (never stripped into another amount).
    final budgetResult = VndAmount.parse(_budgetCtrl.text, required: false);
    if (!budgetResult.isValid) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(budgetResult.message!)));
      return;
    }
    final int? budgetLimit = budgetResult.value;

    final tripCtrl = context.read<TripController>();
    if (widget.friendGroupId != null) {
      final groupError = await context.read<FriendGroupController>().createEvent(
            widget.friendGroupId!,
            Trip(
              name: _nameCtrl.text.trim(),
              ownerId: userId,
              startDate: _startDate,
              endDate: _endDate,
              budgetLimit: budgetLimit,
              createdAt: DateTime.now(),
            ),
          );
      if (!mounted) return;
      if (groupError == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Đã tạo sự kiện "${_nameCtrl.text.trim()}" trong nhóm'),
            backgroundColor: AppColors.primary,
          ),
        );
        await tripCtrl.refresh();
        _refreshGroups();
        if (mounted) Navigator.of(context).pop(true);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(groupError), backgroundColor: AppColors.error),
        );
      }
      return;
    }
    final success = await tripCtrl.addTrip(
      ownerId: userId,
      ownerName: userName,
      name: _nameCtrl.text.trim(),
      startDate: _startDate,
      endDate: _endDate,
      budgetLimit: budgetLimit,
    );

    if (mounted) {
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Đã tạo chuyến đi "${_nameCtrl.text.trim()}"!'),
            backgroundColor: AppColors.primary,
          ),
        );
        final created = tripCtrl.lastCreated;
        final imp = _import;
        if (imp != null && imp.selectedUserIds.isNotEmpty && created?.id != null) {
          // The Event is confirmed and independent of the import: members are
          // added one by one and each outcome is reported. A partial result
          // never deletes or recreates the Event.
          final repo = context.read<TripRepo>();
          final eventId = created!.id!;
          imp.bindTarget(
            loadMembers: () => repo.getMembers(eventId),
            addMember: (userId) =>
                repo.addMember(eventId, TripMember(userId: userId, name: '')),
          );
          setState(() => _created = true);
          await imp.run();
          if (!mounted) return;
          // Authoritative lists are re-read (never patched from the selection).
          await tripCtrl.refresh();
          if (mounted) _refreshGroups();
          return;
        }
        _refreshGroups();
        Navigator.of(context).pop(true);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(tripCtrl.errorMessage ?? 'Không thể tạo chuyến đi'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  /// The new Event owns a new group: re-read the actor's groups (read only).
  void _refreshGroups() {
    try {
      Provider.of<GroupBudgetController>(context, listen: false).refresh();
    } catch (_) {}
  }

  Widget _buildImportResults(BuildContext context) {
    final imp = _import!;
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        20 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Đã tạo sự kiện',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            const Text(
              'Sự kiện đã được tạo. Kết quả thêm từng thành viên:',
              key: ValueKey('event_created_import_header'),
            ),
            const SizedBox(height: 8),
            if (imp.running) const LinearProgressIndicator(),
            MemberImportResults(controller: imp),
            const SizedBox(height: 12),
            ListenableBuilder(
              listenable: imp,
              builder: (context, _) => FilledButton(
                key: const ValueKey('event_import_done'),
                onPressed: imp.running
                    ? null
                    : () => Navigator.of(context).pop(true),
                child: const Text('Xong'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_created && _import != null) return _buildImportResults(context);
    final tripCtrl = context.watch<TripController>();
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    final durationDays = _endDate != null
        ? _endDate!.difference(_startDate).inDays + 1
        : 1;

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

              // Sheet Title & Future Scope Badge
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.primaryLight,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.flight_takeoff_rounded,
                          color: AppColors.primary,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Flexible(
                        child: Text(
                          'Tạo chuyến đi mới',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ],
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
              const SizedBox(height: 18),

              // Trip Name
              TextFormField(
                controller: _nameCtrl,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Tên chuyến đi *',
                  hintText: 'Ví dụ: Đà Lạt cuối tuần, Phú Quốc hè 2026...',
                  prefixIcon: Icon(Icons.place_outlined),
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Vui lòng nhập tên chuyến đi';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Date range selector
              InkWell(
                onTap: _pickDateRange,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.divider),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.date_range_outlined,
                        size: 22,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Thời gian chuyến đi',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _endDate != null
                                  ? '${Formatters.formatDate(_startDate)} — ${Formatters.formatDate(_endDate!)} ($durationDays ngày)'
                                  : Formatters.formatDate(_startDate),
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.edit_calendar_outlined,
                        size: 18,
                        color: AppColors.textSecondary,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Group Budget Limit
              TextFormField(
                controller: _budgetCtrl,
                keyboardType: TextInputType.number,
                // no digit filter: the original text is validated (VndAmount), never rewritten
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Hạn mức ngân sách nhóm (₫)',
                  hintText: 'Ví dụ: 5.000.000',
                  suffixText: '₫',
                  prefixIcon: Icon(Icons.savings_outlined),
                ),
              ),
              const SizedBox(height: 16),

              // No description field: the backend does not persist an Event
              // description, so entering one would only look saved.
              if (_import != null)
                // Own Material: the sheet's decorated box would hide the tile's ink.
                Material(
                  type: MaterialType.transparency,
                  child: ExpansionTile(
                    key: const ValueKey('event_import_tile'),
                    tilePadding: EdgeInsets.zero,
                    childrenPadding: const EdgeInsets.only(bottom: 8),
                    leading: const Icon(Icons.group_add_outlined),
                    title: const Text(
                      'Thêm thành viên từ nhóm khác (tùy chọn)',
                    ),
                    children: [MemberImportSelector(controller: _import!)],
                  ),
                ),
              const SizedBox(height: 24),

              // Submit Button
              AppButton(
                label: 'Tạo chuyến đi',
                isLoading: tripCtrl.isSubmitting,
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
