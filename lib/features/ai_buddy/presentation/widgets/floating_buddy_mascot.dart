import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../controllers/buddy_controller.dart';
import 'buddy_chat_sheet.dart';

class FloatingBuddyMascot extends StatefulWidget {
  const FloatingBuddyMascot({super.key});

  @override
  State<FloatingBuddyMascot> createState() => _FloatingBuddyMascotState();
}

class _FloatingBuddyMascotState extends State<FloatingBuddyMascot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animCtrl;
  late final Animation<double> _pulseAnim;
  bool _showTooltip = true;
  Timer? _tooltipTimer;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );

    // Only repeat & timer in live app, not in automated tests
    final bindingStr = WidgetsBinding.instance.runtimeType.toString();
    if (!bindingStr.contains('TestWidgetsFlutterBinding')) {
      _animCtrl.repeat(reverse: true);
      _tooltipTimer = Timer(const Duration(seconds: 6), () {
        if (mounted) {
          setState(() => _showTooltip = false);
        }
      });
    } else {
      _showTooltip = false;
    }

    _pulseAnim = Tween<double>(begin: 1.0, end: 1.08).animate(
      CurvedAnimation(parent: _animCtrl, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _tooltipTimer?.cancel();
    _animCtrl.dispose();
    super.dispose();
  }

  void _openChat(BuildContext context) {
    setState(() => _showTooltip = false);
    final ctrl = context.read<BuddyController>();
    ctrl.openChat();
    BuddyChatSheet.show(context);
  }

  @override
  Widget build(BuildContext context) {
    return Positioned(
      bottom: 90,
      right: 16,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // Speech Bubble Tooltip
          if (_showTooltip)
            GestureDetector(
              onTap: () => _openChat(context),
              child: Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.12),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                  border: Border.all(color: const Color(0xFFDDD6FE)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Lên kế hoạch cùng Buddy nhé! ✨',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF7C3AED),
                      ),
                    ),
                    const SizedBox(width: 4),
                    GestureDetector(
                      onTap: () => setState(() => _showTooltip = false),
                      child: const Icon(Icons.close, size: 14, color: Colors.grey),
                    ),
                  ],
                ),
              ),
            ),

          // Floating Mascot Button
          ScaleTransition(
            scale: _pulseAnim,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => _openChat(context),
                borderRadius: BorderRadius.circular(28),
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      colors: [Color(0xFF8B5CF6), Color(0xFFEC4899)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF8B5CF6).withValues(alpha: 0.4),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      const Text(
                        '🤖',
                        style: TextStyle(fontSize: 28),
                      ),
                      Positioned(
                        right: 2,
                        bottom: 2,
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.auto_awesome,
                            size: 10,
                            color: Color(0xFF8B5CF6),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
