import 'dart:convert';

/// Reads the HTTP status and the GroupBudget error `code` out of an
/// [Exception] thrown for a non-2xx answer (`API Error [409]: {...}`), and
/// turns the contract codes into plain Vietnamese. It never decides whether a
/// write was applied: use `WriteOutcome` for that.
class GroupError {
  final int? status;
  final String? code;
  final String? message;
  const GroupError(this.status, this.code, this.message);

  static final RegExp _head = RegExp(r'API Error \[(\d{3})\]:?\s*(.*)$', dotAll: true);

  static GroupError of(Object e) {
    final m = _head.firstMatch(e.toString());
    if (m == null) return const GroupError(null, null, null);
    final status = int.parse(m.group(1)!);
    String? code;
    String? message;
    try {
      final body = jsonDecode(m.group(2)!.trim());
      if (body is Map) {
        code = body['code'] is String ? body['code'] as String : null;
        message = body['message'] is String ? body['message'] as String : null;
      }
    } catch (_) {
      // Non-JSON body: only the status is usable.
    }
    return GroupError(status, code, message);
  }

  bool get financeDisabled => code == 'GROUP_FINANCE_NOT_ENABLED';
  bool get hasDefinitiveAnswer => status != null;

  /// A user-facing sentence for a refused request.
  String describe(String fallback) {
    switch (code) {
      case 'GROUP_FINANCE_NOT_ENABLED':
        return 'Tính năng tài chính cho nhóm độc lập chưa được bật trên máy chủ này.';
      case 'GROUP_HAS_OUTSTANDING_DEBT':
        return 'Nhóm còn khoản nợ chưa tất toán nên chưa thể lưu trữ.';
      case 'GROUP_ARCHIVED':
        return 'Nhóm đã được lưu trữ; không thể ghi thêm.';
      case 'GROUP_ACCESS_DENIED':
        return 'Bạn không có quyền thực hiện thao tác này trong nhóm.';
      case 'GROUP_NOT_FOUND':
        return 'Không tìm thấy nhóm hoặc bạn không còn quyền truy cập.';
      case 'MEMBER_NOT_FOUND':
        return 'Không tìm thấy tài khoản của thành viên này.';
      case 'EVENT_ARCHIVE_REQUIRED':
        return 'Nhóm này thuộc một sự kiện; hãy lưu trữ từ sự kiện.';
      case 'INVALID_SCOPE':
        return 'Phạm vi chi tiêu không hợp lệ.';
    }
    if (status == 409 && (message ?? '').toLowerCase().contains('already')) {
      return 'Người này đã là thành viên.';
    }
    if (status == 409 && (message ?? '').toLowerCase().contains('owner')) {
      return 'Chủ nhóm cần chuyển quyền sở hữu trước khi rời nhóm.';
    }
    if (status == 403) return 'Bạn không có quyền thực hiện thao tác này.';
    return fallback;
  }
}
