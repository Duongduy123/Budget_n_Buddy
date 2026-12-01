import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../domain/entities/trip.dart';
import '../../../../domain/repos/group_budget_repo.dart';
import '../../../../domain/repos/trip_repo.dart';
import '../controllers/member_import_controller.dart';

/// Where imported identities are added: the member list read and the single
/// add call of an Event (`/trips/{id}/members`) or of a group
/// (`/group-budgets/{id}/members`). Both are the EXISTING authorized APIs.
class ImportTarget {
  final String title;
  final Future<List<TripMember>> Function() loadMembers;
  final Future<void> Function(int userId) addMember;

  /// The target's own group, never offered as a source.
  final int? groupBudgetId;

  const ImportTarget({
    required this.title,
    required this.loadMembers,
    required this.addMember,
    this.groupBudgetId,
  });

  factory ImportTarget.event(TripRepo repo, int tripId, {String? groupName, int? groupBudgetId}) =>
      ImportTarget(
        title: groupName ?? 'sự kiện',
        loadMembers: () => repo.getMembers(tripId),
        addMember: (userId) =>
            repo.addMember(tripId, TripMember(userId: userId, name: '')),
        groupBudgetId: groupBudgetId,
      );

  factory ImportTarget.group(GroupBudgetRepo repo, int groupId, {String? name}) =>
      ImportTarget(
        title: name ?? 'nhóm',
        loadMembers: () => repo.members(groupId),
        addMember: (userId) => repo.addMemberById(groupId, userId),
        groupBudgetId: groupId,
      );
}

/// Selection UI: source groups (several allowed), then the deduplicated
/// members with select-all. Pure presentation over [MemberImportController].
class MemberImportSelector extends StatelessWidget {
  final MemberImportController controller;

  const MemberImportSelector({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final theme = Theme.of(context);
        final candidates = controller.candidates;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Chọn nhóm nguồn để lấy danh sách người. Chỉ danh tính được sao chép; vai trò, chi tiêu, hạn mức và công nợ không được sao chép, và thành viên mới độc lập với nhóm nguồn.',
              key: const ValueKey('import_note'),
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            if (controller.loadingSources)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(12),
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            else if (controller.sourcesError != null)
              Row(
                children: [
                  Expanded(child: Text(controller.sourcesError!)),
                  TextButton(
                    onPressed: controller.loadSources,
                    child: const Text('Thử lại'),
                  ),
                ],
              )
            else if (controller.sources.isEmpty)
              const Text(
                'Bạn chưa có nhóm nào khác để lấy thành viên.',
                key: ValueKey('import_no_sources'),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final g in controller.sources)
                    FilterChip(
                      key: ValueKey('import_group_${g.id}'),
                      label: Text(g.name, overflow: TextOverflow.ellipsis),
                      avatar: controller.isLoadingMembers(g.id)
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Icon(
                              g.isEventLinked
                                  ? Icons.celebration_outlined
                                  : Icons.groups_outlined,
                              size: 16,
                            ),
                      selected: controller.isGroupSelected(g.id),
                      onSelected: (v) => controller.toggleGroup(g.id, v),
                    ),
                ],
              ),
            for (final g in controller.sources)
              if (controller.memberError(g.id) != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    '${g.name}: ${controller.memberError(g.id)}',
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ),
            if (controller.selectedGroupIds.isNotEmpty) ...[
              const SizedBox(height: 8),
              if (candidates.isEmpty)
                const Text(
                  'Không có người nào có thể thêm từ các nhóm đã chọn (đã là thành viên hoặc không có thành viên khác).',
                  key: ValueKey('import_no_candidates'),
                )
              else ...[
                CheckboxListTile(
                  key: const ValueKey('import_select_all'),
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(
                    'Chọn tất cả (${candidates.length} người)',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  value: controller.allSelected,
                  onChanged: controller.running
                      ? null
                      : (v) => controller.setAll(v == true),
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 240),
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final c in candidates)
                        CheckboxListTile(
                          key: ValueKey('import_user_${c.userId}'),
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          title: Text(
                            c.name.isEmpty ? 'Tài khoản #${c.userId}' : c.name,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            [
                              if (c.email != null) c.email!,
                              'Từ: ${c.sourceNames.join(', ')}',
                            ].join(' · '),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          value: controller.isUserSelected(c.userId),
                          onChanged: controller.running
                              ? null
                              : (v) => controller.toggleUser(c.userId, v == true),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ],
        );
      },
    );
  }
}

/// Per-member import outcomes with an honest summary; "retry" only re-checks
/// and re-sends the members whose result is unknown.
class MemberImportResults extends StatelessWidget {
  final MemberImportController controller;

  const MemberImportResults({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final added = controller.count(ImportStatus.added);
        final dup = controller.count(ImportStatus.alreadyMember);
        final rejected = controller.count(ImportStatus.rejected);
        final unknown = controller.count(ImportStatus.unknown);
        final total = controller.outcomes.length;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Đã thêm $added/$total người'
              '${dup > 0 ? ' · $dup đã là thành viên' : ''}'
              '${rejected > 0 ? ' · $rejected bị từ chối' : ''}'
              '${unknown > 0 ? ' · $unknown chưa xác định' : ''}.',
              key: const ValueKey('import_summary'),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            const Text(
              'Mỗi người được thêm bằng một yêu cầu riêng; việc nhập không phải một thao tác nguyên khối.',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 240),
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final o in controller.outcomes.values)
                    ListTile(
                      key: ValueKey('import_result_${o.userId}'),
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(_icon(o.status), color: _color(context, o.status)),
                      title: Text(controller.nameOf(o.userId)),
                      subtitle: Text(_label(o)),
                    ),
                ],
              ),
            ),
            if (unknown > 0)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  key: const ValueKey('import_retry'),
                  onPressed: controller.running ? null : controller.retryUnresolved,
                  child: const Text('Kiểm tra và thử lại các mục chưa xác định'),
                ),
              ),
          ],
        );
      },
    );
  }

  static IconData _icon(ImportStatus s) => switch (s) {
    ImportStatus.added => Icons.check_circle_outline,
    ImportStatus.alreadyMember => Icons.info_outline,
    ImportStatus.rejected => Icons.block_outlined,
    ImportStatus.unknown => Icons.help_outline,
    ImportStatus.pending => Icons.hourglass_empty,
  };

  static Color _color(BuildContext c, ImportStatus s) => switch (s) {
    ImportStatus.added => Colors.green.shade700,
    ImportStatus.alreadyMember => Theme.of(c).colorScheme.primary,
    ImportStatus.rejected => Theme.of(c).colorScheme.error,
    ImportStatus.unknown => Colors.orange.shade800,
    ImportStatus.pending => Theme.of(c).disabledColor,
  };

  static String _label(ImportOutcome o) => switch (o.status) {
    ImportStatus.added => o.message ?? 'Đã thêm',
    ImportStatus.alreadyMember => 'Đã là thành viên',
    ImportStatus.rejected => o.message ?? 'Bị từ chối',
    ImportStatus.unknown => 'Chưa xác định đã thêm hay chưa',
    ImportStatus.pending => 'Chưa gửi',
  };
}

/// Bottom sheet used from Event/group management: pick, add, review outcomes.
/// Returns true when at least one member was confirmed added.
class MemberImportSheet extends StatefulWidget {
  final ImportTarget target;
  final int actorUserId;

  const MemberImportSheet({
    super.key,
    required this.target,
    required this.actorUserId,
  });

  static Future<bool?> show(
    BuildContext context, {
    required ImportTarget target,
    required int actorUserId,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) =>
          MemberImportSheet(target: target, actorUserId: actorUserId),
    );
  }

  @override
  State<MemberImportSheet> createState() => _MemberImportSheetState();
}

class _MemberImportSheetState extends State<MemberImportSheet> {
  late final MemberImportController _c;
  bool _started = false;
  String? _targetError;

  @override
  void initState() {
    super.initState();
    _c = MemberImportController(
      context.read<GroupBudgetRepo>(),
      actorUserId: widget.actorUserId,
    );
    _c.bindTarget(
      loadMembers: widget.target.loadMembers,
      addMember: widget.target.addMember,
    );
    _init();
  }

  Future<void> _init() async {
    // The target's CURRENT members are never offered. If they cannot be read,
    // nothing is guessed: import stays unavailable.
    try {
      final members = await widget.target.loadMembers();
      if (!mounted) return;
      _c.setExcluded(members.map((m) => m.userId));
    } catch (_) {
      if (!mounted) return;
      setState(() => _targetError = 'Không tải được thành viên hiện tại của nhóm đích.');
      return;
    }
    await _c.loadSources(excludeGroupId: widget.target.groupBudgetId);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    setState(() => _started = true);
    await _c.run();
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + bottom),
      child: SingleChildScrollView(
        child: ListenableBuilder(
          listenable: _c,
          builder: (context, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Thêm thành viên từ nhóm khác vào ${widget.target.title}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 10),
              if (_targetError != null)
                Text(_targetError!, key: const ValueKey('import_target_error'))
              else if (!_started) ...[
                MemberImportSelector(controller: _c),
                const SizedBox(height: 12),
                FilledButton(
                  key: const ValueKey('import_run'),
                  onPressed: _c.selectedUserIds.isEmpty ? null : _go,
                  child: Text('Thêm ${_c.selectedUserIds.length} người'),
                ),
              ] else ...[
                if (_c.running) const LinearProgressIndicator(),
                MemberImportResults(controller: _c),
                const SizedBox(height: 8),
                FilledButton(
                  key: const ValueKey('import_done'),
                  onPressed: _c.running
                      ? null
                      : () => Navigator.of(context).pop(
                          _c.count(ImportStatus.added) > 0,
                        ),
                  child: const Text('Xong'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
