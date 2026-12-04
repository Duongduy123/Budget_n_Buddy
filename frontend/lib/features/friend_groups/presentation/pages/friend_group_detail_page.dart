import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/formatters.dart';
import '../../../../core/design/app_typography.dart';
import '../../../../core/design/design_tokens.dart';
import '../../../../core/widgets/brand_header.dart';
import '../../../../core/widgets/luminous_surfaces.dart';
import '../../../../core/widgets/persistent_page_layout.dart';
import '../../../../domain/entities/friend_group.dart';
import '../../../../domain/entities/trip.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../trips/presentation/controllers/trip_controller.dart';
import '../../../trips/presentation/pages/trip_detail_page.dart';
import '../../../trips/presentation/widgets/add_trip_sheet.dart';
import '../controllers/friend_group_controller.dart';
import 'friend_groups_page.dart' show showFriendGroupNameDialog;

/// One group: its people and its events. Tapping an event opens the event page.
/// Same page system as "Nhóm chi tiêu" (event canvas, persistent header, glass cards).
class FriendGroupDetailPage extends StatefulWidget {
  final int groupId;

  const FriendGroupDetailPage({super.key, required this.groupId});

  @override
  State<FriendGroupDetailPage> createState() => _FriendGroupDetailPageState();
}

class _FriendGroupDetailPageState extends State<FriendGroupDetailPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<FriendGroupController>().loadGroup(widget.groupId);
    });
  }

  void _toast(String? error, String success) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(error ?? success),
      backgroundColor: error == null ? BbColors.forest : BbColors.negative,
    ));
  }

  Future<void> _addMember() async {
    final email = await showDialog<String>(
      context: context,
      builder: (_) => const _AddMemberDialog(),
    );
    if (email == null || !mounted) return;
    final error = await context.read<FriendGroupController>().addMember(widget.groupId, email);
    _toast(error, 'Đã thêm $email vào nhóm');
  }

  Future<void> _removeMember(FriendGroupMember m) async {
    final ok = await _confirm('Xóa ${m.displayName} khỏi nhóm?',
        'Các sự kiện đã tạo trước đó vẫn giữ nguyên thành viên.');
    if (ok != true || !mounted) return;
    final error = await context.read<FriendGroupController>().removeMember(widget.groupId, m.userId);
    _toast(error, 'Đã xóa ${m.displayName}');
  }

  Future<void> _rename(FriendGroup g) async {
    final name = await showFriendGroupNameDialog(context,
        title: 'Đổi tên nhóm', confirmText: 'Lưu', initial: g.name);
    if (name == null || !mounted) return;
    final error = await context.read<FriendGroupController>().renameGroup(g.id, name);
    _toast(error, 'Đã đổi tên nhóm');
  }

  Future<void> _delete(FriendGroup g) async {
    final ok = await _confirm('Xóa nhóm "${g.name}"?',
        'Các sự kiện và chi tiêu được giữ lại, chỉ không còn thuộc nhóm nào.');
    if (ok != true || !mounted) return;
    final error = await context.read<FriendGroupController>().deleteGroup(g.id);
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop();
    } else {
      _toast(error, '');
    }
  }

  Future<void> _leave(FriendGroup g) async {
    final user = context.read<AuthController>().user;
    if (user == null) return;
    final ok = await _confirm('Rời nhóm "${g.name}"?', 'Bạn sẽ không còn thấy nhóm này nữa.');
    if (ok != true || !mounted) return;
    final error = await context.read<FriendGroupController>().leaveGroup(g.id, user.id);
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop();
    } else {
      _toast(error, '');
    }
  }

  Future<void> _addEvent() async {
    final created = await AddTripSheet.show(context, friendGroupId: widget.groupId);
    if (created == true && mounted) {
      // Event pages read from TripController, so refresh it too.
      await context.read<TripController>().refresh();
    }
  }

  Future<void> _openEvent(Trip event) async {
    final id = event.id;
    if (id == null) return;
    final tripCtrl = context.read<TripController>();
    final user = context.read<AuthController>().user;
    if (tripCtrl.findById(id) == null && user != null) {
      await tripCtrl.load(user.id, force: true);
    }
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => TripDetailPage(tripId: id)),
    );
    if (mounted) context.read<FriendGroupController>().loadGroup(widget.groupId);
  }

  Future<bool?> _confirm(String title, String message) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Hủy')),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0A5D4B)),
            child: const Text('Xác nhận'),
          ),
        ],
      ),
    );
  }

  /// Owner: rename / delete. Member: leave.
  Future<void> _openMenu(FriendGroup g) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (g.isOwner)
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: const Text('Đổi tên nhóm'),
                onTap: () => Navigator.pop(ctx, 'rename'),
              ),
            if (g.isOwner)
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: const Text('Xóa nhóm'),
                onTap: () => Navigator.pop(ctx, 'delete'),
              ),
            if (!g.isOwner)
              ListTile(
                leading: const Icon(Icons.logout_rounded),
                title: const Text('Rời nhóm'),
                onTap: () => Navigator.pop(ctx, 'leave'),
              ),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;
    if (action == 'rename') await _rename(g);
    if (action == 'delete') await _delete(g);
    if (action == 'leave') await _leave(g);
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<FriendGroupController>();
    final myId = context.watch<AuthController>().user?.id;
    final group = ctrl.current?.id == widget.groupId ? ctrl.current : null;
    final isDark = BbSurfaceTheme.isDark(context);
    final metrics = BbLayoutMetrics.fromWidth(MediaQuery.sizeOf(context).width);

    Widget sectionHeader(String title, {Widget? action}) => Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: BbTypography.sectionTitle(
                size: 18,
                color: BbColors.primaryTextOn(isDark),
              ),
            ),
          ),
          ?action,
        ],
      ),
    );

    Widget body;
    if (group == null) {
      body = _Message(
        icon: ctrl.errorMessage != null ? Icons.error_outline : Icons.hourglass_empty_rounded,
        text: ctrl.errorMessage ?? 'Đang tải nhóm...',
        actionLabel: ctrl.errorMessage != null ? 'Thử lại' : null,
        onAction: () => ctrl.loadGroup(widget.groupId),
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          sectionHeader(
            'Thành viên (${group.members.length})',
            action: group.isOwner
                ? TextButton.icon(
                    key: const ValueKey('friend_group_add_member'),
                    onPressed: ctrl.isBusy ? null : _addMember,
                    icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                    label: const Text('Thêm'),
                  )
                : null,
          ),
          for (final m in group.members) ...[
            _MemberCard(
              member: m,
              isMe: m.userId == myId,
              onRemove: group.isOwner && !m.isOwner && !ctrl.isBusy ? () => _removeMember(m) : null,
            ),
            const SizedBox(height: 10),
          ],
          const SizedBox(height: 8),
          sectionHeader(
            'Sự kiện (${group.events.length})',
            action: TextButton.icon(
              key: const ValueKey('friend_group_add_event'),
              onPressed: ctrl.isBusy ? null : _addEvent,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Thêm sự kiện'),
            ),
          ),
          if (group.events.isEmpty)
            const _Message(
              icon: Icons.celebration_outlined,
              text:
                  'Nhóm này chưa có sự kiện. Thêm sự kiện để mọi thành viên cùng theo dõi ngân sách và chia chi tiêu.',
            )
          else
            for (final e in group.events) ...[
              _EventCard(event: e, onTap: () => _openEvent(e)),
              const SizedBox(height: 10),
            ],
        ],
      );
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: BbCanvasShell(
        recipe: BbPageRecipe.event,
        child: BbPersistentPage(
          gutter: metrics.gutter,
          isDark: isDark,
          onRefresh: () => ctrl.loadGroup(widget.groupId),
          appBar: SizedBox(
            height: 44,
            child: Row(
              children: [
                BbUtilityCircleButton(
                  icon: Icons.arrow_back_rounded,
                  semanticLabel: 'Quay lại',
                  onTap: () => Navigator.of(context).maybePop(),
                  soft: true,
                ),
                const SizedBox(width: 6),
                const Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: BrandWordmark(),
                  ),
                ),
                if (group != null)
                  BbUtilityCircleButton(
                    key: const ValueKey('friend_group_menu'),
                    icon: Icons.more_horiz_rounded,
                    semanticLabel: 'Tùy chọn nhóm',
                    onTap: () => _openMenu(group),
                    soft: true,
                  ),
              ],
            ),
          ),
          primary: Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  group?.name ?? 'Nhóm',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: BbTypography.sectionTitle(
                    size: 26,
                    color: BbColors.primaryTextOn(isDark),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  group == null
                      ? ''
                      : '${group.members.length} thành viên · ${group.events.length} sự kiện'
                          '${group.isOwner ? ' · Bạn là trưởng nhóm' : ''}',
                  style: BbTypography.metadata(size: 12.5),
                ),
              ],
            ),
          ),
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(metrics.gutter, 8, metrics.gutter, 32),
              sliver: SliverToBoxAdapter(child: body),
            ),
          ],
        ),
      ),
    );
  }
}

class _MemberCard extends StatelessWidget {
  final FriendGroupMember member;
  final bool isMe;
  final VoidCallback? onRemove;
  const _MemberCard({required this.member, required this.isMe, this.onRemove});

  @override
  Widget build(BuildContext context) {
    final initial = member.displayName.characters.first.toUpperCase();
    return SupportingGlassSurface(
      recipe: BbPageRecipe.event,
      borderRadius: 16,
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: member.isOwner ? const Color(0xFFF3E6C8) : const Color(0xFFD6EAE3),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Text(
              initial,
              style: BbTypography.label(
                size: 15,
                color: member.isOwner ? const Color(0xFF8A6A1F) : const Color(0xFF0A5D4B),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        '${member.displayName}${isMe ? ' (Bạn)' : ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: BbTypography.label(size: 14.5, color: BbColors.ink),
                      ),
                    ),
                    if (member.isOwner) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF3E6C8),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'Trưởng nhóm',
                          style: BbTypography.metadata(size: 10.5, color: const Color(0xFF8A6A1F)),
                        ),
                      ),
                    ],
                  ],
                ),
                if ((member.email ?? '').isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    member.email!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: BbTypography.metadata(size: 11.5),
                  ),
                ],
              ],
            ),
          ),
          if (onRemove != null)
            IconButton(
              icon: const Icon(Icons.person_remove_alt_1_outlined, size: 20),
              tooltip: 'Xóa khỏi nhóm',
              color: BbColors.negative,
              onPressed: onRemove,
            ),
        ],
      ),
    );
  }
}

class _EventCard extends StatelessWidget {
  final Trip event;
  final VoidCallback onTap;
  const _EventCard({required this.event, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final end = event.endDate;
    final dates = end == null
        ? Formatters.formatDate(event.startDate)
        : '${Formatters.formatDate(event.startDate)} - ${Formatters.formatDate(end)}';
    final budget = event.budgetLimit == null
        ? 'Không giới hạn ngân sách'
        : 'Ngân sách ${Formatters.formatVND(event.budgetLimit!)}';
    return SupportingGlassSurface(
      recipe: BbPageRecipe.event,
      borderRadius: 16,
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: const Color(0xFFF3E6C8),
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(Icons.celebration_outlined, color: Color(0xFF8A6A1F)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  event.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: BbTypography.label(size: 14.5, color: BbColors.ink),
                ),
                const SizedBox(height: 3),
                Text(
                  '$dates · ${event.members.length} người',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: BbTypography.metadata(size: 11.5),
                ),
                Text(budget, maxLines: 1, overflow: TextOverflow.ellipsis, style: BbTypography.metadata(size: 11.5)),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded),
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  final IconData icon;
  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;
  const _Message({required this.icon, required this.text, this.actionLabel, this.onAction});

  @override
  Widget build(BuildContext context) {
    return SupportingGlassSurface(
      recipe: BbPageRecipe.event,
      borderRadius: 16,
      padding: const EdgeInsets.all(18),
      child: Column(
        children: [
          Icon(icon, size: 30, color: const Color(0xFF0A5D4B)),
          const SizedBox(height: 10),
          Text(text, textAlign: TextAlign.center),
          if (actionLabel != null) ...[
            const SizedBox(height: 10),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF0A5D4B)),
              onPressed: onAction,
              child: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}

class _AddMemberDialog extends StatefulWidget {
  const _AddMemberDialog();

  @override
  State<_AddMemberDialog> createState() => _AddMemberDialogState();
}

class _AddMemberDialogState extends State<_AddMemberDialog> {
  final _ctrl = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState!.validate()) Navigator.of(context).pop(_ctrl.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text('Thêm thành viên'),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _ctrl,
          autofocus: true,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(
            labelText: 'Email tài khoản Budget&Buddy',
            hintText: 'nam@example.com',
            helperText: 'Người này cũng sẽ được thêm vào mọi sự kiện của nhóm.',
            helperMaxLines: 2,
            prefixIcon: Icon(Icons.email_outlined),
          ),
          validator: (v) {
            final t = v?.trim() ?? '';
            return (t.isEmpty || !t.contains('@')) ? 'Nhập email của tài khoản đã đăng ký' : null;
          },
          onFieldSubmitted: (_) => _submit(),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Hủy')),
        ElevatedButton(
          onPressed: _submit,
          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0A5D4B)),
          child: const Text('Thêm vào nhóm'),
        ),
      ],
    );
  }
}
