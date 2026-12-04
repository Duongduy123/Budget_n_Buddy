import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_routes.dart';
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
import '../controllers/friend_group_controller.dart';
import 'friend_group_detail_page.dart';

/// Entry point of the friend-group flow: Groups -> Group -> Event.
/// Same page system as "Nhóm chi tiêu": event canvas, persistent header, glass cards.
class FriendGroupsPage extends StatefulWidget {
  const FriendGroupsPage({super.key});

  @override
  State<FriendGroupsPage> createState() => _FriendGroupsPageState();
}

class _FriendGroupsPageState extends State<FriendGroupsPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final user = context.read<AuthController>().user;
      if (user != null) {
        context.read<FriendGroupController>().load(force: true);
        // Events that belong to no group are listed here too, so nobody's event is hidden.
        context.read<TripController>().load(user.id, force: true);
      }
    });
  }

  Future<void> _createGroup() async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => const _NameDialog(
        title: 'Tạo nhóm mới',
        label: 'Tên nhóm',
        hint: 'Ví dụ: Hội bạn đại học',
        confirmText: 'Tạo nhóm',
      ),
    );
    if (name == null || !mounted) return;
    final error = await context.read<FriendGroupController>().createGroup(name);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(error ?? 'Đã tạo nhóm "$name"'),
      backgroundColor: error == null ? BbColors.forest : BbColors.negative,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthController>().user;
    final ctrl = context.watch<FriendGroupController>();
    final standalone = context
        .watch<TripController>()
        .trips
        .where((t) => t.groupId == null && t.id != null)
        .toList();
    final isDark = BbSurfaceTheme.isDark(context);
    final metrics = BbLayoutMetrics.fromWidth(MediaQuery.sizeOf(context).width);

    Widget body;
    if (user == null) {
      body = const _Message(
        icon: Icons.lock_outline,
        text: 'Vui lòng đăng nhập để xem nhóm.',
      );
    } else if (ctrl.isLoading && ctrl.groups.isEmpty && standalone.isEmpty) {
      body = const _Message(icon: Icons.hourglass_empty_rounded, text: 'Đang tải nhóm...');
    } else if (ctrl.errorMessage != null && ctrl.groups.isEmpty && standalone.isEmpty) {
      body = _Message(
        icon: Icons.error_outline,
        text: ctrl.errorMessage!,
        actionLabel: 'Thử lại',
        onAction: () => ctrl.load(force: true),
      );
    } else if (ctrl.groups.isEmpty && standalone.isEmpty) {
      body = _Message(
        key: const ValueKey('friend_groups_empty'),
        icon: Icons.groups_outlined,
        text:
            'Bạn chưa có nhóm nào. Tạo nhóm để cùng bạn bè lên kế hoạch và chia chi tiêu cho nhiều sự kiện.',
        actionLabel: 'Tạo nhóm đầu tiên',
        onAction: _createGroup,
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final g in ctrl.groups) ...[
            _GroupCard(group: g),
            const SizedBox(height: 10),
          ],
          if (standalone.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Sự kiện chưa thuộc nhóm',
              style: BbTypography.sectionTitle(
                size: 18,
                color: BbColors.primaryTextOn(isDark),
              ),
            ),
            const SizedBox(height: 10),
            for (final t in standalone) ...[
              _EventCard(event: t),
              const SizedBox(height: 10),
            ],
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
          onRefresh: user == null ? null : () => ctrl.load(force: true),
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
                BbUtilityCircleButton(
                  key: const ValueKey('friend_groups_all_events'),
                  icon: Icons.celebration_outlined,
                  semanticLabel: 'Tất cả sự kiện',
                  onTap: () => Navigator.of(context).pushNamed(AppRoutes.events),
                  soft: true,
                ),
                const SizedBox(width: 6),
                BbUtilityCircleButton(
                  key: const ValueKey('friend_groups_create'),
                  icon: Icons.add_rounded,
                  semanticLabel: 'Tạo nhóm',
                  onTap: user == null || ctrl.isBusy ? null : _createGroup,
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
                  'Nhóm của bạn',
                  style: BbTypography.sectionTitle(
                    size: 26,
                    color: BbColors.primaryTextOn(isDark),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Một nhóm có nhiều sự kiện — thêm người một lần, dùng cho mọi sự kiện.',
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

class _GroupCard extends StatelessWidget {
  final FriendGroup group;
  const _GroupCard({required this.group});

  @override
  Widget build(BuildContext context) {
    return SupportingGlassSurface(
      key: ValueKey('friend_group_card_${group.id}'),
      recipe: BbPageRecipe.event,
      borderRadius: 16,
      padding: const EdgeInsets.all(14),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => FriendGroupDetailPage(groupId: group.id)),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: const Color(0xFFD6EAE3),
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(Icons.groups_outlined, color: Color(0xFF0A5D4B)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  group.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: BbTypography.label(size: 14.5, color: BbColors.ink),
                ),
                const SizedBox(height: 3),
                Text(
                  '${group.memberCount} thành viên · ${group.eventCount} sự kiện'
                  '${group.isOwner ? ' · Trưởng nhóm' : ''}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: BbTypography.metadata(size: 11.5),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded),
        ],
      ),
    );
  }
}

class _EventCard extends StatelessWidget {
  final Trip event;
  const _EventCard({required this.event});

  @override
  Widget build(BuildContext context) {
    final end = event.endDate;
    final dates = end == null
        ? Formatters.formatDate(event.startDate)
        : '${Formatters.formatDate(event.startDate)} - ${Formatters.formatDate(end)}';
    return SupportingGlassSurface(
      recipe: BbPageRecipe.event,
      borderRadius: 16,
      padding: const EdgeInsets.all(14),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => TripDetailPage(tripId: event.id!)),
      ),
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
                  '$dates · ${event.members.length} thành viên',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: BbTypography.metadata(size: 11.5),
                ),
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

  const _Message({
    super.key,
    required this.icon,
    required this.text,
    this.actionLabel,
    this.onAction,
  });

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

/// Small reusable "type a name" dialog.
class _NameDialog extends StatefulWidget {
  final String title;
  final String label;
  final String hint;
  final String confirmText;
  final String initial;

  const _NameDialog({
    required this.title,
    required this.label,
    required this.hint,
    required this.confirmText,
    this.initial = '',
  });

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final TextEditingController _ctrl = TextEditingController(text: widget.initial);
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
      title: Text(widget.title),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _ctrl,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(labelText: widget.label, hintText: widget.hint),
          validator: (v) => (v == null || v.trim().isEmpty) ? 'Vui lòng nhập tên' : null,
          onFieldSubmitted: (_) => _submit(),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Hủy')),
        ElevatedButton(
          onPressed: _submit,
          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0A5D4B)),
          child: Text(widget.confirmText),
        ),
      ],
    );
  }
}

/// Exposed so the detail page can reuse the same dialog for renaming.
Future<String?> showFriendGroupNameDialog(
  BuildContext context, {
  required String title,
  required String confirmText,
  String initial = '',
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _NameDialog(
      title: title,
      label: 'Tên nhóm',
      hint: 'Ví dụ: Hội bạn đại học',
      confirmText: confirmText,
      initial: initial,
    ),
  );
}
