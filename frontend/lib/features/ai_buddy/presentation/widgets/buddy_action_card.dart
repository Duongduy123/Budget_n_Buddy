import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_colors.dart';
import '../../data/models/buddy_chat_message.dart';
import '../controllers/buddy_controller.dart';
import '../../../../core/services/api_client.dart';
import '../../../../core/constants/api_constants.dart';

import 'package:uuid/uuid.dart';

import '../../../auth/presentation/controllers/auth_controller.dart';

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class BuddyActionCard extends StatefulWidget {
  final BuddyActionData action;

  const BuddyActionCard({super.key, required this.action});

  @override
  State<BuddyActionCard> createState() => _BuddyActionCardState();
}

class _BuddyActionCardState extends State<BuddyActionCard> {
  bool _isLoading = false;

  Future<void> _handleConfirm() async {
    if (_isLoading) return;
    setState(() => _isLoading = true);
    final ctrl = context.read<BuddyController>();
    final actor = context.read<AuthController>().user?.id;
    try {
      if (widget.action.actionType == 'SAVE_PLAN') {
        final key = widget.action.payload['idempotencyKey'];
        final prefs = await SharedPreferences.getInstance();
        final saved = key == null
            ? null
            : prefs.getString('pending-plan-$actor-$key');
        // A model-provided key is not proof of user consent.
        if (saved == null) {
          if (!await _preparePlan()) return;
        } else {
          final journal = jsonDecode(saved) as Map<String, dynamic>;
          if (jsonEncode(journal['payload'] ?? journal) !=
              jsonEncode(widget.action.payload)) {
            throw StateError('Pending request payload changed');
          }
        }
      }
      if (!mounted || context.read<AuthController>().user?.id != actor) return;
      final success = await ctrl.executeAction(widget.action);
      if (mounted && !success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              ctrl.actionError ??
                  'Không thể thực hiện hành động. Vui lòng kiểm tra dữ liệu.',
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Không thể tải kế hoạch để xác nhận. Vui lòng thử lại.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<bool> _preparePlan() async {
    final body = widget.action.payload;
    final now = DateTime.now();
    final actor = context.read<AuthController>().user?.id;
    final date =
        body['planDate']?.toString() ??
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    Map<String, dynamic>? existing;
    try {
      existing = Map<String, dynamic>.from(
        await context.read<ApiClient>().get(
          '${ApiConstants.baseUrl}/ai/buddy/plans/day?date=${Uri.encodeQueryComponent(date)}',
        ) as Map,
      );
    } on ApiException catch (e) {
      if (e.statusCode != 404) rethrow;
    }
    if (!mounted || context.read<AuthController>().user?.id != actor) {
      return false;
    }
    String activities(dynamic value) => value is List
        ? value
              .map(
                (e) =>
                    '${e['timeSlot']} · ${e['activityTitle']} · ${e['estimatedAmount']}₫',
              )
              .join('\n')
        : 'Chưa có hoạt động hợp lệ';
    final mode = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          existing == null
              ? 'Lưu kế hoạch ngày $date'
              : 'Bạn đã có kế hoạch ngày $date',
        ),
        content: SingleChildScrollView(
          child: Text(
            'Hoạt động mới:\n${activities(body['items'])}\n'
            '${existing == null ? '' : 'Kế hoạch hiện có:\n${activities(existing['items'])}\n'}'
            'Ngân sách sau lưu: ${body['totalBudget']}₫. Thêm sẽ giữ hoạt động cũ; thay thế sẽ xóa danh sách hoạt động cũ.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Hủy'),
          ),
          if (existing == null)
            FilledButton(
              onPressed: () => Navigator.pop(ctx, 'CREATE'),
              child: const Text('Tạo kế hoạch'),
            ),
          if (existing != null) ...[
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'APPEND'),
              child: const Text('Thêm hoạt động'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'REPLACE'),
              child: const Text('Thay thế kế hoạch'),
            ),
          ],
        ],
      ),
    );
    if (mode == null ||
        !mounted ||
        context.read<AuthController>().user?.id != actor) {
      return false;
    }
    body['mode'] = mode;
    body['planDate'] = date;
    body['idempotencyKey'] = const Uuid().v4();
    if (existing != null) {
      body['expectedVersion'] = (existing['plan'] as Map)['version'];
    } else {
      body.remove('expectedVersion');
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final isDone = widget.action.isExecuted;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDone ? const Color(0xFFF0FDF4) : const Color(0xFFFAF5FF),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDone ? const Color(0xFFBBF7D0) : const Color(0xFFE9D5FF),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isDone
                    ? Icons.check_circle_rounded
                    : Icons.auto_awesome_rounded,
                size: 18,
                color: isDone
                    ? const Color(0xFF16A34A)
                    : const Color(0xFF8B5CF6),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  isDone
                      ? 'Đã hoàn tất hành động'
                      : 'Hành động đề xuất từ Buddy',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: isDone
                        ? const Color(0xFF15803D)
                        : const Color(0xFF7E22CE),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            widget.action.description,
            style: const TextStyle(fontSize: 12, color: AppColors.textPrimary),
          ),
          const SizedBox(height: 10),
          if (!isDone)
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _isLoading ? null : _handleConfirm,
                icon: _isLoading
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.check_rounded, size: 16),
                label: Text(
                  widget.action.actionType == 'SAVE_PLAN'
                      ? 'Xem và lưu kế hoạch'
                      : 'Xác nhận tạo chi tiêu ngay',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF8B5CF6),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
