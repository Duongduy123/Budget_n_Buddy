import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/app_routes.dart';
import '../../core/design/app_typography.dart';
import '../../core/design/design_tokens.dart';

/// "Needs the welcome guide" flag per account. Set once when an account is
/// registered on this device and cleared when the guide is finished or skipped,
/// so existing accounts never see it and a reload does not lose it.
class OnboardingStore {
  OnboardingStore._();

  static String _key(int userId) => 'bb_onboarding_pending_$userId';

  static Future<void> markPending(int userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_key(userId), true);
    } catch (_) {
      // Preferences unavailable: the guide simply is not shown.
    }
  }

  static Future<bool> isPending(int userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_key(userId)) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> markDone(int userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_key(userId));
    } catch (_) {}
  }
}

class _Step {
  final IconData icon;
  final String title;
  final String body;
  final String? actionLabel;
  final String? route;
  const _Step(this.icon, this.title, this.body, {this.actionLabel, this.route});
}

const _steps = <_Step>[
  _Step(
    Icons.account_balance_wallet_outlined,
    'Tạo ví của bạn',
    'Thêm tiền mặt, tài khoản ngân hàng hoặc ví điện tử. Mọi khoản chi sẽ trừ vào ví bạn chọn, '
        'nên số dư luôn khớp với thực tế.',
    actionLabel: 'Mở trang Ví',
    route: AppRoutes.wallets,
  ),
  _Step(
    Icons.edit_note_rounded,
    'Ghi chi tiêu trong vài giây',
    'Bấm nút + ở giữa thanh dưới để ghi một khoản chi. Bạn có thể gõ tự nhiên, '
        'ví dụ "ăn trưa 45k", Buddy sẽ tách số tiền và danh mục giúp bạn.',
  ),
  _Step(
    Icons.savings_outlined,
    'Đặt ngân sách tháng',
    'Đặt hạn mức cho cả tháng hoặc từng danh mục. App sẽ báo khi bạn sắp chạm hạn mức.',
  ),
  _Step(
    Icons.groups_outlined,
    'Chi tiêu cùng bạn bè',
    'Tạo nhóm, thêm bạn bằng email và tạo sự kiện (chuyến đi, tiệc...). '
        'Chi tiêu được chia cho từng người, công nợ được tính tự động và có thể trả ngay trong app.',
    actionLabel: 'Mở trang Nhóm',
    route: AppRoutes.trips,
  ),
  _Step(
    Icons.smart_toy_outlined,
    'Hỏi Buddy bất cứ lúc nào',
    'Tab Trợ lý giúp bạn xem tình hình chi tiêu, gợi ý kế hoạch trong ngân sách '
        'và ghi chi tiêu bằng lời nói tự nhiên.',
  ),
];

/// Welcome guide shown once after registration. Returns when finished or skipped.
class OnboardingGuide extends StatefulWidget {
  const OnboardingGuide({super.key});

  static Future<void> show(BuildContext context) {
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierLabel: 'Hướng dẫn',
      barrierColor: Colors.black.withValues(alpha: 0.35),
      pageBuilder: (_, _, _) => const OnboardingGuide(),
    );
  }

  @override
  State<OnboardingGuide> createState() => _OnboardingGuideState();
}

class _OnboardingGuideState extends State<OnboardingGuide> {
  final _pages = PageController();
  int _index = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _next() {
    if (_index == _steps.length - 1) {
      Navigator.of(context).pop();
      return;
    }
    _pages.nextPage(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOut,
    );
  }

  Future<void> _openStepRoute(String route) async {
    final nav = Navigator.of(context);
    nav.pop();
    await nav.pushNamed(route);
  }

  @override
  Widget build(BuildContext context) {
    final last = _index == _steps.length - 1;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400, maxHeight: 520),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Material(
            key: const ValueKey('onboarding_guide'),
            color: BbColors.surface,
            borderRadius: BorderRadius.circular(24),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Chào mừng đến Budget&Buddy',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: BbTypography.metadata(
                            size: 12.5,
                            color: BbColors.mutedStrong,
                          ),
                        ),
                      ),
                      TextButton(
                        key: const ValueKey('onboarding_skip'),
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Bỏ qua'),
                      ),
                    ],
                  ),
                  Expanded(
                    child: PageView.builder(
                      controller: _pages,
                      itemCount: _steps.length,
                      onPageChanged: (i) => setState(() => _index = i),
                      itemBuilder: (context, i) {
                        final s = _steps[i];
                        // Scrollable so short screens / large text never overflow.
                        return Center(
                          child: SingleChildScrollView(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 76,
                                  height: 76,
                                  decoration: BoxDecoration(
                                    color: BbColors.sageSoft,
                                    borderRadius: BorderRadius.circular(24),
                                  ),
                                  child: Icon(
                                    s.icon,
                                    size: 38,
                                    color: BbColors.forest,
                                  ),
                                ),
                                const SizedBox(height: 20),
                                Text(
                                  s.title,
                                  textAlign: TextAlign.center,
                                  style: BbTypography.sectionTitle(
                                    size: 22,
                                    color: BbColors.ink,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  s.body,
                                  textAlign: TextAlign.center,
                                  style: BbTypography.body(
                                    size: 14,
                                    color: BbColors.muted,
                                  ),
                                ),
                                if (s.route != null) ...[
                                  const SizedBox(height: 14),
                                  TextButton(
                                    onPressed: () => _openStepRoute(s.route!),
                                    child: Text(s.actionLabel!),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < _steps.length; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          width: i == _index ? 18 : 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: i == _index
                                ? BbColors.forest
                                : BbColors.border,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  FilledButton(
                    key: const ValueKey('onboarding_next'),
                    style: FilledButton.styleFrom(
                      backgroundColor: BbColors.forest,
                      minimumSize: const Size.fromHeight(46),
                    ),
                    onPressed: _next,
                    child: Text(last ? 'Bắt đầu' : 'Tiếp'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
