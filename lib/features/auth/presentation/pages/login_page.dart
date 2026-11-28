import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_routes.dart';
import '../../../../core/design/app_typography.dart';
import '../../../../core/design/design_tokens.dart';
import '../../../../core/widgets/brand_header.dart';
import '../../../../core/widgets/golden_wave_card.dart';
import '../../../../core/widgets/luminous_surfaces.dart';
import '../controllers/auth_controller.dart';
import '../widgets/floating_financial_cards.dart';

class LoginPage extends StatefulWidget {
  final bool initialRegister;

  const LoginPage({super.key, this.initialRegister = false});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage>
    with SingleTickerProviderStateMixin {
  final _loginFormKey = GlobalKey<FormState>();
  final _registerFormKey = GlobalKey<FormState>();

  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  late final AnimationController _bloomCtrl;

  late bool _isRegisterMode;
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _rememberMe = true;
  bool _acceptTerms = false;
  bool _hasNavigated = false;
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    _isRegisterMode = widget.initialRegister;
    _bloomCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
      reverseDuration: const Duration(milliseconds: 240),
      value: widget.initialRegister ? 1.0 : 0.0,
    );
  }

  @override
  void dispose() {
    _bloomCtrl.dispose();
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  void _toggleRegisterMode(bool register) {
    if (_bloomCtrl.isAnimating) return;
    if (context.read<AuthController>().state == AuthState.loading) return;

    FocusScope.of(context).unfocus();
    setState(() {
      _isRegisterMode = register;
      _statusMessage = null;
    });

    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) {
      _bloomCtrl.value = register ? 1.0 : 0.0;
    } else if (register) {
      _bloomCtrl.forward();
    } else {
      _bloomCtrl.reverse();
    }
  }

  Future<void> _onSignIn() async {
    if (!(_loginFormKey.currentState?.validate() ?? false)) return;
    final ctrl = context.read<AuthController>();
    final ok = await ctrl.login(_emailCtrl.text.trim(), _passwordCtrl.text);
    if (!mounted) return;
    if (ok && !_hasNavigated) {
      _hasNavigated = true;
      Navigator.of(context).pushReplacementNamed(AppRoutes.home);
    } else if (!ok) {
      _showError(ctrl.errorMessage ?? 'Đăng nhập thất bại');
      ctrl.clearError();
    }
  }

  Future<void> _onRegister() async {
    if (!(_registerFormKey.currentState?.validate() ?? false)) return;
    if (!_acceptTerms) {
      setState(() {
        _statusMessage =
            'Vui lòng đồng ý với Điều khoản và Chính sách bảo mật.';
      });
      return;
    }

    final ctrl = context.read<AuthController>();
    final ok = await ctrl.register(
      _nameCtrl.text.trim(),
      _emailCtrl.text.trim(),
      _passwordCtrl.text,
    );
    if (!mounted) return;
    if (ok && !_hasNavigated) {
      _hasNavigated = true;
      Navigator.of(context).pushReplacementNamed(AppRoutes.home);
    } else if (!ok) {
      _showError(ctrl.errorMessage ?? 'Đăng ký thất bại');
      ctrl.clearError();
    }
  }

  Future<void> _onDemo() async {
    final ctrl = context.read<AuthController>();
    await ctrl.loginDemo();
    if (!mounted) return;
    if (ctrl.isAuthenticated && !_hasNavigated) {
      _hasNavigated = true;
      Navigator.of(context).pushReplacementNamed(AppRoutes.home);
    } else if (!ctrl.isAuthenticated) {
      _showError(ctrl.errorMessage ?? 'Không thể bắt đầu phiên demo.');
      ctrl.clearError();
    }
  }

  Future<void> _onBiometricCheck() async {
    final localAuth = LocalAuthentication();
    try {
      final supported = await localAuth.isDeviceSupported();
      final canCheck = await localAuth.canCheckBiometrics;
      if (!supported || !canCheck) {
        if (mounted) {
          setState(() {
            _statusMessage =
                'Thiết bị này chưa thiết lập Face ID hoặc sinh trắc học.';
          });
        }
        return;
      }

      final ok = await localAuth.authenticate(
        localizedReason: 'Xác thực sinh trắc học để mở khóa Budget&Buddy',
        options: const AuthenticationOptions(biometricOnly: true),
      );
      if (!mounted) return;
      setState(() {
        _statusMessage = ok
            ? 'Xác thực sinh trắc học thành công. Vui lòng đăng nhập tài khoản đã liên kết phiên.'
            : 'Đã hủy xác thực sinh trắc học.';
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _statusMessage =
              'Xác thực sinh trắc học chưa khả dụng trên nền tảng này.';
        });
      }
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: BbColors.negative),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authCtrl = context.watch<AuthController>();
    final isLoading = authCtrl.state == AuthState.loading;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final mediaSize = MediaQuery.sizeOf(context);
    final metrics = BbLayoutMetrics.fromWidth(mediaSize.width);
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final isShortViewport = mediaSize.height <= 810;
    final atmosphereHeight = (mediaSize.height * 0.54).clamp(360.0, 470.0);
    final basePanelHeight = isShortViewport
        ? (mediaSize.height * 0.30).clamp(220.0, 250.0)
        : (mediaSize.height * 0.33).clamp(250.0, 305.0);
    final panelHeight =
        basePanelHeight + (textScale - 1.0).clamp(0.0, 0.6) * 72.0;

    final titleColor = isDark ? BbColors.darkInk : BbColors.ink;
    final subtitleColor = isDark ? BbColors.darkMuted : BbColors.mutedStrong;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: BbCanvasShell(
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Continuous edge-to-edge top atmospheric paint above and behind logo
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: atmosphereHeight,
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: _LoginAtmospherePainter(isDark: isDark),
                    ),
                  ),
                ),
              ),
            ),

            SafeArea(
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.fromLTRB(
                  metrics.gutter,
                  isShortViewport ? 16 : 26,
                  metrics.gutter,
                  18,
                ),
                child: AnimatedBuilder(
                  animation: _bloomCtrl,
                  builder: (context, _) {
                    final rawBloom = _bloomCtrl.value;
                    final morph = BbMotion.expansionCurve.transform(rawBloom);
                    final convergence = (rawBloom / 0.35).clamp(0.0, 1.0);
                    final loginOpacity = (1 - (rawBloom / 0.40)).clamp(
                      0.0,
                      1.0,
                    );
                    final cardsOpacity = (1 - ((rawBloom - 0.18) / 0.34)).clamp(
                      0.0,
                      1.0,
                    );
                    final cardsScale =
                        1.0 + ((rawBloom - 0.16) / 0.48).clamp(0.0, 1.0) * 0.25;
                    final registerOpacity = ((rawBloom - 0.48) / 0.42).clamp(
                      0.0,
                      1.0,
                    );

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: BrandWordmark(
                            fontSize: metrics.isCompact ? 19.5 : 21.0,
                          ),
                        ),
                        SizedBox(height: isShortViewport ? 14 : 20),
                        AnimatedSwitcher(
                          duration: reduceMotion
                              ? Duration.zero
                              : BbMotion.control,
                          child: Align(
                            key: ValueKey(_isRegisterMode),
                            alignment: Alignment.centerLeft,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _isRegisterMode
                                      ? 'Khởi đầu mới.'
                                      : 'Chào mừng trở lại.',
                                  style: BbTypography.pageDisplay(
                                    size: metrics.isCompact ? 26 : 29,
                                    color: titleColor,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  _isRegisterMode
                                      ? 'Dành không gian cho những điều quan trọng.'
                                      : 'Quản lý tài chính nhẹ nhàng hơn,\ntừng ngày cùng Buddy.',
                                  style: BbTypography.subtitle(
                                    size: 13.5,
                                    color: subtitleColor,
                                  ).copyWith(height: 1.42),
                                ),
                              ],
                            ),
                          ),
                        ),
                        SizedBox(height: isShortViewport ? 16 : 24),

                        // Luminous Financial Illustration Panel / Register Form Container
                        _MorphingSceneContainer(
                          morph: morph,
                          collapsedHeight: panelHeight,
                          cardsOpacity: cardsOpacity,
                          cardsScale: cardsScale,
                          registerOpacity: registerOpacity,
                          isRegisterMode: _isRegisterMode,
                          convergence: convergence,
                          isDark: isDark,
                          registerChild: _buildRegisterForm(isLoading, isDark),
                        ),

                        // Quiet Auth Form (immediately interactive from frame 0)
                        if (loginOpacity > 0.01)
                          IgnorePointer(
                            ignoring: _isRegisterMode || isLoading,
                            child: Opacity(
                              opacity: loginOpacity,
                              child: Transform.translate(
                                offset: Offset(0, (1 - loginOpacity) * 10),
                                child: _buildLoginForm(
                                  isLoading: isLoading,
                                  isCompact: metrics.isCompact,
                                  isDark: isDark,
                                ),
                              ),
                            ),
                          ),

                        if (_statusMessage != null) ...[
                          const SizedBox(height: 12),
                          SupportingGlassSurface(
                            borderRadius: 12,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.info_outline_rounded,
                                  size: 17,
                                  color: isDark
                                      ? BbColors.incomeAccent
                                      : BbColors.emeraldActive,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _statusMessage!,
                                    style: BbTypography.body(
                                      size: 13,
                                      color: titleColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _authFieldDecoration({
    required String hintText,
    required IconData prefixIcon,
    required bool isDark,
    Widget? suffixIcon,
  }) {
    final fill = isDark ? BbColors.darkSurface : BbColors.popupBg;
    final border = isDark ? BbColors.darkBorder : BbColors.glassBorder;
    return InputDecoration(
      hintText: hintText,
      isDense: true,
      filled: true,
      fillColor: fill,
      prefixIcon: Icon(
        prefixIcon,
        size: 18,
        color: isDark ? BbColors.darkMuted : BbColors.mutedStrong,
      ),
      prefixIconConstraints: const BoxConstraints(
        minWidth: 38,
        minHeight: 40,
        maxHeight: 40,
      ),
      suffixIcon: suffixIcon,
      suffixIconConstraints: const BoxConstraints(minWidth: 38, maxHeight: 40),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(BbRadii.input),
        borderSide: BorderSide(color: border, width: 1),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(BbRadii.input),
        borderSide: BorderSide(color: border, width: 1),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(BbRadii.input),
        borderSide: const BorderSide(color: BbColors.focusRing, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(BbRadii.input),
        borderSide: const BorderSide(color: BbColors.negative, width: 1.3),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(BbRadii.input),
        borderSide: const BorderSide(color: BbColors.negative, width: 1.6),
      ),
    );
  }

  Widget _buildLabeledField({
    required String label,
    required Widget child,
    required bool isDark,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: BbTypography.label(
            size: 12,
            color: isDark ? BbColors.darkInk : BbColors.inkControl,
            weight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 4),
        child,
      ],
    );
  }

  Widget _buildLoginForm({
    required bool isLoading,
    required bool isCompact,
    required bool isDark,
  }) {
    final labelInk = isDark ? BbColors.darkMuted : BbColors.mutedStrong;
    final secondarySurface = isDark ? BbColors.darkSurface : BbColors.popupBg;
    final secondaryBorder = isDark ? BbColors.darkBorder : BbColors.glassBorder;
    final secondaryFg = isDark ? BbColors.darkInk : BbColors.inkControl;

    return Form(
      key: _loginFormKey,
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: isCompact ? 14 : 18),
            // Group 1: Credentials
            _buildLabeledField(
              label: 'Email',
              isDark: isDark,
              child: TextFormField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
                decoration: _authFieldDecoration(
                  hintText: 'Nhập email của bạn',
                  prefixIcon: Icons.mail_outline_rounded,
                  isDark: isDark,
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return 'Vui lòng nhập email';
                  }
                  if (!v.contains('@')) return 'Email không hợp lệ';
                  return null;
                },
              ),
            ),
            const SizedBox(height: 8),
            _buildLabeledField(
              label: 'Mật khẩu',
              isDark: isDark,
              child: TextFormField(
                controller: _passwordCtrl,
                obscureText: _obscurePassword,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.password],
                onFieldSubmitted: (_) => _onSignIn(),
                decoration: _authFieldDecoration(
                  hintText: 'Nhập mật khẩu',
                  prefixIcon: Icons.lock_outline_rounded,
                  isDark: isDark,
                  suffixIcon: IconButton(
                    tooltip: _obscurePassword ? 'Hiện mật khẩu' : 'Ẩn mật khẩu',
                    padding: EdgeInsets.zero,
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 18,
                      color: isDark ? BbColors.darkMuted : BbColors.utilityIcon,
                    ),
                    onPressed: () =>
                        setState(() => _obscurePassword = !_obscurePassword),
                  ),
                ),
                validator: (v) {
                  if (v == null || v.isEmpty) return 'Vui lòng nhập mật khẩu';
                  if (v.length < 6) return 'Mật khẩu tối thiểu 6 ký tự';
                  return null;
                },
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => setState(() => _rememberMe = !_rememberMe),
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 17,
                            height: 17,
                            child: Checkbox(
                              value: _rememberMe,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              visualDensity: VisualDensity.compact,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(5),
                              ),
                              side: BorderSide(
                                color: isDark
                                    ? BbColors.darkBorder
                                    : BbColors.glassBorderHover,
                                width: 1.4,
                              ),
                              activeColor: BbColors.emeraldActive,
                              checkColor: BbColors.white,
                              onChanged: (v) =>
                                  setState(() => _rememberMe = v ?? true),
                            ),
                          ),
                          const SizedBox(width: 7),
                          Flexible(
                            child: Text(
                              'Ghi nhớ đăng nhập',
                              style: BbTypography.metadata(
                                size: 12.2,
                                color: labelInk,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Flexible(
                  flex: 0,
                  child: TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: isDark
                          ? BbColors.incomeAccent
                          : BbColors.emeraldActive,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 4,
                      ),
                      minimumSize: const Size(44, 28),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: () => setState(() {
                      _statusMessage = 'Khôi phục mật khẩu sẽ gửi liên kết khi kết nối máy chủ xác thực.';
                    }),
                    child: Text(
                      'Quên mật khẩu?',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: BbTypography.label(
                        size: 12.2,
                        color: isDark
                            ? BbColors.incomeAccent
                            : BbColors.emeraldActive,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            // Group 2: Primary Authentication
            PrimaryForestButton(
              label: 'Đăng nhập',
              trailingIcon: Icons.arrow_forward_rounded,
              height: 46,
              isLoading: isLoading,
              onPressed: _onSignIn,
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Divider(
                    height: 14,
                    color: isDark ? BbColors.darkBorder : BbColors.divider,
                  ),
                ),
                Flexible(
                  flex: 0,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Text(
                      'Hoặc tiếp tục với',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: BbTypography.metadata(size: 11.8, color: labelInk),
                    ),
                  ),
                ),
                Expanded(
                  child: Divider(
                    height: 14,
                    color: isDark ? BbColors.darkBorder : BbColors.divider,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: isLoading
                        ? null
                        : () => setState(() {
                            _statusMessage = 'Đăng nhập Google cần cấu hình OAuth phía máy chủ.';
                          }),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: secondarySurface,
                      foregroundColor: secondaryFg,
                      minimumSize: const Size(0, 36),
                      maximumSize: const Size(double.infinity, 38),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 0,
                      ),
                      side: BorderSide(color: secondaryBorder, width: 1),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(BbRadii.pill),
                      ),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _GoogleLogoGlyph(size: 15),
                        SizedBox(width: 7),
                        Flexible(
                          child: Text(
                            'Google',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                    onPressed: isLoading ? null : _onBiometricCheck,
                    style: OutlinedButton.styleFrom(
                      backgroundColor: secondarySurface,
                      foregroundColor: secondaryFg,
                      minimumSize: const Size(0, 36),
                      maximumSize: const Size(double.infinity, 38),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 0,
                      ),
                      side: BorderSide(color: secondaryBorder, width: 1),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(BbRadii.pill),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.center_focus_weak_rounded,
                          size: 17,
                          color: isDark
                              ? BbColors.darkMuted
                              : BbColors.mutedStrong,
                        ),
                        const SizedBox(width: 7),
                        const Flexible(
                          child: Text(
                            'Face ID',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            // Group 3: Secondary Actions
            OutlinedButton(
              onPressed: isLoading ? null : _onDemo,
              style: OutlinedButton.styleFrom(
                backgroundColor: isDark
                    ? BbColors.emeraldActive.withValues(alpha: 0.20)
                    : BbColors.tagFill.withValues(alpha: 0.72),
                side: BorderSide(
                  color: isDark
                      ? BbColors.incomeAccent.withValues(alpha: 0.45)
                      : BbColors.incomeAccent.withValues(alpha: 0.52),
                  width: 1,
                ),
                foregroundColor: isDark
                    ? BbColors.incomeAccent
                    : BbColors.brand,
                minimumSize: const Size(double.infinity, 36),
                maximumSize: const Size(double.infinity, 38),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 0,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(BbRadii.pill),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      'Dùng thử ứng dụng · Demo',
                      style: BbTypography.label(
                        size: 13,
                        color: isDark ? BbColors.incomeAccent : BbColors.brand,
                        weight: FontWeight.w600,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    Icons.arrow_forward_rounded,
                    size: 15,
                    color: isDark ? BbColors.incomeAccent : BbColors.brand,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Center(
              child: InkWell(
                key: const Key('signup_bloom_button'),
                onTap: () => _toggleRegisterMode(true),
                borderRadius: BorderRadius.circular(14),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 3,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Bạn mới dùng Budget&Buddy?',
                        style: BbTypography.body(size: 12, color: labelInk),
                      ),
                      const SizedBox(height: 1),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              'Đăng ký tài khoản',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: BbTypography.label(
                                size: 13,
                                color: isDark
                                    ? BbColors.incomeAccent
                                    : BbColors.emeraldActive,
                                weight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.arrow_forward_rounded,
                            size: 14,
                            color: isDark
                                ? BbColors.incomeAccent
                                : BbColors.emeraldActive,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRegisterForm(bool isLoading, bool isDark) {
    return Form(
      key: _registerFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Tạo tài khoản',
            style: BbTypography.sectionTitle(
              size: 22,
              color: isDark ? BbColors.darkInk : BbColors.ink,
            ),
          ),
          const SizedBox(height: 12),
          _buildLabeledField(
            label: 'Họ và tên',
            isDark: isDark,
            child: TextFormField(
              controller: _nameCtrl,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: _authFieldDecoration(
                hintText: 'Nguyễn Văn A',
                prefixIcon: Icons.person_outline_rounded,
                isDark: isDark,
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) {
                  return 'Vui lòng nhập họ tên';
                }
                return null;
              },
            ),
          ),
          const SizedBox(height: 10),
          _buildLabeledField(
            label: 'Email',
            isDark: isDark,
            child: TextFormField(
              controller: _emailCtrl,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              decoration: _authFieldDecoration(
                hintText: 'Nhập email của bạn',
                prefixIcon: Icons.mail_outline_rounded,
                isDark: isDark,
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'Vui lòng nhập email';
                if (!v.contains('@')) return 'Email không hợp lệ';
                return null;
              },
            ),
          ),
          const SizedBox(height: 10),
          _buildLabeledField(
            label: 'Mật khẩu',
            isDark: isDark,
            child: TextFormField(
              controller: _passwordCtrl,
              obscureText: _obscurePassword,
              textInputAction: TextInputAction.next,
              decoration: _authFieldDecoration(
                hintText: 'Tối thiểu 6 ký tự',
                prefixIcon: Icons.lock_outline_rounded,
                isDark: isDark,
                suffixIcon: IconButton(
                  tooltip: _obscurePassword ? 'Hiện mật khẩu' : 'Ẩn mật khẩu',
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    size: 19,
                  ),
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                ),
              ),
              validator: (v) {
                if (v == null || v.isEmpty) return 'Vui lòng nhập mật khẩu';
                if (v.length < 6) return 'Mật khẩu tối thiểu 6 ký tự';
                return null;
              },
            ),
          ),
          const SizedBox(height: 10),
          _buildLabeledField(
            label: 'Xác nhận mật khẩu',
            isDark: isDark,
            child: TextFormField(
              controller: _confirmCtrl,
              obscureText: _obscureConfirm,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _onRegister(),
              decoration: _authFieldDecoration(
                hintText: 'Nhập lại mật khẩu',
                prefixIcon: Icons.lock_reset_rounded,
                isDark: isDark,
                suffixIcon: IconButton(
                  tooltip: _obscureConfirm ? 'Hiện mật khẩu' : 'Ẩn mật khẩu',
                  icon: Icon(
                    _obscureConfirm
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    size: 19,
                  ),
                  onPressed: () =>
                      setState(() => _obscureConfirm = !_obscureConfirm),
                ),
              ),
              validator: (v) {
                if (v != _passwordCtrl.text) {
                  return 'Mật khẩu xác nhận không khớp';
                }
                return null;
              },
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              SizedBox(
                width: 22,
                height: 36,
                child: Checkbox(
                  value: _acceptTerms,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(5),
                  ),
                  activeColor: BbColors.emeraldActive,
                  onChanged: (v) => setState(() => _acceptTerms = v ?? false),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _acceptTerms = !_acceptTerms),
                  child: Text(
                    'Tôi đồng ý với Điều khoản và Chính sách bảo mật.',
                    style: BbTypography.metadata(
                      size: 12.5,
                      color: isDark ? BbColors.darkMuted : BbColors.mutedStrong,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          PrimaryForestButton(
            label: 'Tạo tài khoản',
            trailingIcon: Icons.arrow_forward_rounded,
            isLoading: isLoading,
            onPressed: _onRegister,
          ),
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: isLoading
                ? null
                : () => setState(() {
                    _statusMessage =
                        'Tiếp tục với Google cần cấu hình OAuth phía máy chủ.';
                  }),
            style: OutlinedButton.styleFrom(
              backgroundColor: isDark ? BbColors.darkSurface : BbColors.popupBg,
              foregroundColor: isDark ? BbColors.darkInk : BbColors.inkControl,
              minimumSize: const Size(0, 44),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              side: BorderSide(
                color: isDark ? BbColors.darkBorder : BbColors.glassBorder,
              ),
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                _GoogleLogoGlyph(size: 16),
                SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Tiếp tục với Google',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Center(
            child: TextButton(
              onPressed: isLoading ? null : () => _toggleRegisterMode(false),
              child: const Text('Đã có tài khoản? Đăng nhập'),
            ),
          ),
        ],
      ),
    );
  }
}

/// Static edge-to-edge top luminous atmosphere extending behind and above the wordmark.
class _LoginAtmospherePainter extends CustomPainter {
  final bool isDark;
  const _LoginAtmospherePainter({required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    if (isDark) {
      final darkWash = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            BbColors.emeraldActive.withValues(alpha: 0.22),
            Colors.transparent,
          ],
        ).createShader(Offset.zero & size);
      canvas.drawRect(Offset.zero & size, darkWash);
      return;
    }

    // 1. Localized cool aqua wash at shell top fading smoothly into canvas
    final topWash = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          const Color(0xFFD9EAF0).withValues(alpha: 0.72),
          const Color(0xFFE7F3F7).withValues(alpha: 0.34),
          Colors.transparent,
        ],
        stops: const [0.0, 0.48, 1.0],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, topWash);

    // 2. Broad upper-right white/aqua elliptical radial bloom
    canvas.save();
    canvas.translate(w * 0.70, h * 0.04);
    canvas.scale(w * 0.88, h * 0.68);
    final bloomPaint = Paint()
      ..shader = RadialGradient(
        center: Alignment.center,
        radius: 0.9,
        colors: [
          BbColors.white.withValues(alpha: 0.84),
          const Color(0xFFD4F1ED).withValues(alpha: 0.42),
          Colors.transparent,
        ],
        stops: const [0.0, 0.45, 1.0],
      ).createShader(Rect.fromCircle(center: Offset.zero, radius: 0.9));
    canvas.drawCircle(Offset.zero, 0.9, bloomPaint);
    canvas.restore();

    // 3. Restrained right-side lavender atmospheric depth near illustration right edge
    canvas.save();
    canvas.translate(w * 0.92, h * 0.76);
    canvas.scale(w * 0.60, h * 0.55);
    final lavPaint = Paint()
      ..shader = RadialGradient(
        center: Alignment.center,
        radius: 0.9,
        colors: [
          const Color(0xFFD6BEEA).withValues(alpha: 0.28),
          Colors.transparent,
        ],
        stops: const [0.0, 1.0],
      ).createShader(Rect.fromCircle(center: Offset.zero, radius: 0.9));
    canvas.drawCircle(Offset.zero, 0.9, lavPaint);
    canvas.restore();

    // 4. Translucent curved optical ribbons sweeping lower-left -> upper-right
    final ribbon1 = Path()
      ..moveTo(-w * 0.05, h * 0.56)
      ..cubicTo(w * 0.28, h * 0.30, w * 0.62, h * 0.14, w * 1.05, h * 0.06)
      ..lineTo(w * 1.05, h * 0.26)
      ..cubicTo(w * 0.64, h * 0.34, w * 0.32, h * 0.52, -w * 0.05, h * 0.78)
      ..close();
    canvas.drawPath(
      ribbon1,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.bottomLeft,
          end: Alignment.topRight,
          colors: [
            BbColors.white.withValues(alpha: 0.0),
            BbColors.white.withValues(alpha: 0.24),
            const Color(0xFFD4F1ED).withValues(alpha: 0.16),
          ],
        ).createShader(Offset.zero & size),
    );

    final arcStroke = Path()
      ..moveTo(w * 0.16, h * 0.64)
      ..cubicTo(w * 0.48, h * 0.36, w * 0.74, h * 0.22, w * 1.02, h * 0.18);
    canvas.drawPath(
      arcStroke,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..shader = LinearGradient(
          begin: Alignment.bottomLeft,
          end: Alignment.topRight,
          colors: [
            BbColors.white.withValues(alpha: 0.0),
            BbColors.white.withValues(alpha: 0.38),
            BbColors.white.withValues(alpha: 0.12),
          ],
        ).createShader(Offset.zero & size),
    );

    // 5. Subtle translucent circular optical motif near upper-right (non-interactive)
    final orbCenter = Offset(w * 0.84, h * 0.32);
    final orbRadius = math.min(w, h) * 0.125;
    canvas.drawCircle(
      orbCenter,
      orbRadius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            BbColors.white.withValues(alpha: 0.24),
            const Color(0xFFD4F1ED).withValues(alpha: 0.06),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCircle(center: orbCenter, radius: orbRadius)),
    );
    canvas.drawCircle(
      orbCenter,
      orbRadius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..color = BbColors.white.withValues(alpha: 0.42),
    );
  }

  @override
  bool shouldRepaint(covariant _LoginAtmospherePainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}

class _MorphingSceneContainer extends StatelessWidget {
  final double morph;
  final double collapsedHeight;
  final double cardsOpacity;
  final double cardsScale;
  final double registerOpacity;
  final bool isRegisterMode;
  final double convergence;
  final bool isDark;
  final Widget registerChild;

  const _MorphingSceneContainer({
    required this.morph,
    required this.collapsedHeight,
    required this.cardsOpacity,
    required this.cardsScale,
    required this.registerOpacity,
    required this.isRegisterMode,
    required this.convergence,
    required this.isDark,
    required this.registerChild,
  });

  @override
  Widget build(BuildContext context) {
    const radius = 24.0;
    final gradColors = isDark
        ? [
            BbColors.darkSurface,
            Color.lerp(const Color(0xFF1A2D26), BbColors.darkSurface, morph)!,
          ]
        : [
            Color.lerp(const Color(0xFFF5FCFC), BbColors.popupBg, morph)!,
            Color.lerp(const Color(0xFFD7EEEB), BbColors.popupBg, morph)!,
            Color.lerp(const Color(0xFFCCE5EA), BbColors.popupBg, morph)!,
            Color.lerp(const Color(0xFFE4DBF1), BbColors.popupBg, morph)!,
          ];

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: isDark ? const [] : BbShadows.card,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: gradColors,
              stops: isDark ? null : const [0.0, 0.38, 0.72, 1.0],
            ),
          ),
          child: Stack(
            children: [
              if (!isDark && cardsOpacity > 0.01)
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _PanelOpticalPainter(opacity: cardsOpacity),
                    ),
                  ),
                ),
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(radius),
                      border: Border.all(
                        color: isDark
                            ? BbColors.darkBorder
                            : BbColors.white.withValues(alpha: 0.85),
                        width: 1.15,
                      ),
                    ),
                  ),
                ),
              ),
              if (cardsOpacity > 0.01)
                SizedBox(
                  height: collapsedHeight,
                  width: double.infinity,
                  child: Opacity(
                    opacity: cardsOpacity,
                    child: Transform.scale(
                      scale: cardsScale,
                      child: FloatingFinancialCards(convergence: convergence),
                    ),
                  ),
                ),
              if (morph > 0.05)
                IgnorePointer(
                  ignoring: !isRegisterMode,
                  child: Align(
                    alignment: Alignment.topCenter,
                    heightFactor: morph.clamp(0.01, 1.0),
                    child: Opacity(
                      opacity: registerOpacity,
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: registerChild,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PanelOpticalPainter extends CustomPainter {
  final double opacity;
  const _PanelOpticalPainter({required this.opacity});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    // Upper-left luminous bloom
    canvas.save();
    canvas.translate(w * 0.08, h * 0.05);
    canvas.scale(w * 0.95, h * 0.95);
    canvas.drawCircle(
      Offset.zero,
      0.85,
      Paint()
        ..shader = RadialGradient(
          colors: [
            BbColors.white.withValues(alpha: 0.72 * opacity),
            BbColors.white.withValues(alpha: 0.14 * opacity),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: 0.85)),
    );
    canvas.restore();

    // Broad translucent curved highlight across panel
    final curve = Path()
      ..moveTo(0, h * 0.82)
      ..cubicTo(w * 0.34, h * 0.44, w * 0.68, h * 0.16, w, h * 0.08)
      ..lineTo(w, h * 0.34)
      ..cubicTo(w * 0.68, h * 0.42, w * 0.40, h * 0.68, w * 0.18, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      curve,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.bottomLeft,
          end: Alignment.topRight,
          colors: [
            BbColors.white.withValues(alpha: 0.0),
            BbColors.white.withValues(alpha: 0.24 * opacity),
          ],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(covariant _PanelOpticalPainter oldDelegate) =>
      oldDelegate.opacity != opacity;
}

class _GoogleLogoGlyph extends StatelessWidget {
  final double size;
  const _GoogleLogoGlyph({this.size = 16});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _GoogleGPainter()),
    );
  }
}

class _GoogleGPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    final center = Offset(r, r);
    final stroke = size.width * 0.20;
    final rect = Rect.fromCircle(center: center, radius: r - stroke / 2);

    Paint arcPaint(Color c) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    canvas.drawArc(rect, -0.05, 1.05, false, arcPaint(const Color(0xFF4285F4)));
    canvas.drawArc(rect, 1.00, 1.35, false, arcPaint(const Color(0xFF34A853)));
    canvas.drawArc(rect, 2.35, 1.45, false, arcPaint(const Color(0xFFFBBC05)));
    canvas.drawArc(rect, 3.80, 1.70, false, arcPaint(const Color(0xFFEA4335)));

    canvas.drawLine(
      Offset(center.dx, center.dy),
      Offset(size.width - stroke * 0.45, center.dy),
      Paint()
        ..color = const Color(0xFF4285F4)
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.butt,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
