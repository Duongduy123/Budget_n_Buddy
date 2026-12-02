import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_routes.dart';
import '../../../../core/constants/formatters.dart';
import '../../../../core/design/app_typography.dart';
import '../../../../core/design/design_tokens.dart';
import '../../../../core/utils/vnd_amount.dart';
import '../../../../core/widgets/brand_header.dart';
import '../../../../core/widgets/luminous_surfaces.dart';
import '../../../../core/widgets/persistent_page_layout.dart';
import '../../../../core/widgets/skeleton/skeleton.dart';
import '../../../../domain/entities/group_budget.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../controllers/group_budget_controller.dart';

/// "Nhóm chi tiêu": the actor's standalone groups (no Event involved). Event
/// budgets keep their own list ("Sự kiện"); each Event's group is managed from
/// its Event.
class GroupsPage extends StatelessWidget {
  const GroupsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<GroupBudgetController>();
    final user = context.watch<AuthController>().user;
    final isDark = BbSurfaceTheme.isDark(context);
    final metrics = BbLayoutMetrics.fromWidth(MediaQuery.sizeOf(context).width);
    final groups = ctrl.standalone;

    Widget body;
    if (user == null) {
      body = const _Message(
        icon: Icons.lock_outline,
        text: 'Vui lòng đăng nhập để xem nhóm chi tiêu.',
      );
    } else if (ctrl.isLoading && !ctrl.isLoaded) {
      body = const _GroupCardsSkeleton();
    } else if (ctrl.errorMessage != null && !ctrl.isLoaded) {
      body = _Message(
        icon: Icons.error_outline,
        text: ctrl.errorMessage!,
        actionLabel: 'Thử lại',
        onAction: ctrl.refresh,
      );
    } else if (groups.isEmpty) {
      body = _Message(
        key: const ValueKey('groups_empty'),
        icon: Icons.groups_outlined,
        text:
            'Chưa có nhóm chi tiêu nào. Tạo nhóm cho gia đình, bạn bè hoặc đồng nghiệp để cùng theo dõi chi tiêu và công nợ.',
        actionLabel: 'Tạo nhóm đầu tiên',
        onAction: () => CreateGroupSheet.show(context),
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final g in groups) ...[
            _GroupCard(group: g),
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
          onRefresh: user == null ? null : ctrl.refresh,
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
                  key: const ValueKey('groups_create'),
                  icon: Icons.add_rounded,
                  semanticLabel: 'Tạo nhóm chi tiêu',
                  onTap: () => CreateGroupSheet.show(context),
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
                  'Nhóm chi tiêu',
                  style: BbTypography.sectionTitle(
                    size: 26,
                    color: BbColors.primaryTextOn(isDark),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Chia sẻ chi tiêu, hạn mức và công nợ với bạn bè — không cần sự kiện.',
                  style: BbTypography.metadata(size: 12.5),
                ),
              ],
            ),
          ),
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                metrics.gutter,
                8,
                metrics.gutter,
                32,
              ),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    body,
                    if (ctrl.errorMessage != null && ctrl.isLoaded)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          ctrl.errorMessage!,
                          style: const TextStyle(color: BbColors.negative),
                        ),
                      ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        key: const ValueKey('groups_to_events'),
                        onPressed: () =>
                            Navigator.of(context).pushNamed(AppRoutes.trips),
                        icon: const Icon(Icons.celebration_outlined, size: 18),
                        label: const Text('Ngân sách sự kiện'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// First-load placeholder: three cards with the real `_GroupCard` chrome
/// (glass surface, radius 16, 14 dp padding, 42 dp tile) and a 10 dp gap.
class _GroupCardsSkeleton extends StatelessWidget {
  const _GroupCardsSkeleton();

  @override
  Widget build(BuildContext context) {
    Widget card() => const SupportingGlassSurface(
      recipe: BbPageRecipe.event,
      borderRadius: 16,
      padding: EdgeInsets.all(14),
      child: Row(
        children: [
          SkeletonBone(width: 42, height: 42, radius: 13),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonBone.line(width: 140, height: 15),
                SizedBox(height: 6),
                SkeletonBone.line(width: 200, height: 12),
              ],
            ),
          ),
          SizedBox(width: 24),
        ],
      ),
    );
    return SkeletonSection(
      semanticLabel: 'Đang tải nhóm chi tiêu',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          card(),
          const SizedBox(height: 10),
          card(),
          const SizedBox(height: 10),
          card(),
          const SizedBox(height: 10),
        ],
      ),
    );
  }
}

class _GroupCard extends StatelessWidget {
  final GroupBudget group;
  const _GroupCard({required this.group});

  @override
  Widget build(BuildContext context) {
    final limit = group.totalLimit;
    return SupportingGlassSurface(
      key: ValueKey('group_card_${group.id}'),
      recipe: BbPageRecipe.event,
      borderRadius: 16,
      padding: const EdgeInsets.all(14),
      onTap: () => Navigator.of(context).pushNamed(
        AppRoutes.groupDetail,
        arguments: {'groupBudgetId': group.id},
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
                  [
                    group.groupTag.label,
                    group.actorIsOwner ? 'Chủ nhóm' : 'Thành viên',
                    limit == null
                        ? 'Chỉ theo dõi'
                        : 'Hạn mức ${Formatters.formatVND(limit)}',
                  ].join(' · '),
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
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF0A5D4B),
              ),
              onPressed: onAction,
              child: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}

/// Creates a standalone group: required name and tag, optional lifetime limit
/// (empty = tracking-only, never zero). The group id shown afterwards is the
/// server's.
class CreateGroupSheet extends StatefulWidget {
  const CreateGroupSheet({super.key});

  static Future<void> show(BuildContext context) async {
    final created = await showModalBottomSheet<GroupBudget>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const CreateGroupSheet(),
    );
    if (created == null || !context.mounted) return;
    await Navigator.of(context).pushNamed(
      AppRoutes.groupDetail,
      arguments: {'groupBudgetId': created.id},
    );
  }

  @override
  State<CreateGroupSheet> createState() => _CreateGroupSheetState();
}

class _CreateGroupSheetState extends State<CreateGroupSheet> {
  final _name = TextEditingController();
  final _limit = TextEditingController();
  GroupTag _tag = GroupTag.friends;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _limit.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Vui lòng nhập tên nhóm.');
      return;
    }
    final limit = VndAmount.parse(_limit.text, required: false);
    if (!limit.isValid) {
      setState(() => _error = limit.message);
      return;
    }
    final ctrl = context.read<GroupBudgetController>();
    final ok = await ctrl.create(
      name: name,
      tag: _tag.code,
      totalLimit: limit.value,
    );
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(ctrl.lastCreated);
    } else {
      setState(() => _error = ctrl.errorMessage ?? 'Không thể tạo nhóm.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = context.watch<GroupBudgetController>().isSubmitting;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Tạo nhóm chi tiêu',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 14),
            TextField(
              key: const ValueKey('create_group_name'),
              controller: _name,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Tên nhóm *',
                hintText: 'Ví dụ: Gia đình, Nhóm học tập...',
                prefixIcon: Icon(Icons.groups_outlined),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<GroupTag>(
              key: const ValueKey('create_group_tag'),
              initialValue: _tag,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Nhãn',
                prefixIcon: Icon(Icons.label_outline),
              ),
              items: [
                for (final t in GroupTag.values)
                  DropdownMenuItem(value: t, child: Text(t.label)),
              ],
              onChanged: (v) => setState(() => _tag = v ?? _tag),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('create_group_limit'),
              controller: _limit,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Hạn mức cả vòng đời (₫, tùy chọn)',
                helperText: 'Để trống = chỉ theo dõi, không giới hạn.',
                suffixText: '₫',
                prefixIcon: Icon(Icons.savings_outlined),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                key: const ValueKey('create_group_error'),
                style: const TextStyle(color: BbColors.negative),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              key: const ValueKey('create_group_submit'),
              onPressed: busy ? null : _submit,
              child: busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Tạo nhóm'),
            ),
          ],
        ),
      ),
    );
  }
}
