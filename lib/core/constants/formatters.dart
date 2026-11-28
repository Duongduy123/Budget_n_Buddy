class Formatters {
  Formatters._();

  static const List<String> _weekdays = [
    'Thứ Hai',
    'Thứ Ba',
    'Thứ Tư',
    'Thứ Năm',
    'Thứ Sáu',
    'Thứ Bảy',
    'Chủ Nhật',
  ];

  /// Formats an integer amount as Vietnamese currency (e.g. "3.200.000 ₫").
  static String formatVND(int amount) {
    final isNegative = amount < 0;
    final digits = amount.abs().toString();
    final buffer = StringBuffer();

    for (int i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) {
        buffer.write('.');
      }
      buffer.write(digits[i]);
    }

    return '${isNegative ? '-' : ''}${buffer.toString()} ₫';
  }

  /// Formats date as dd/MM/yyyy (e.g. "26/10/2026").
  static String formatDate(DateTime date) {
    final d = date.day.toString().padLeft(2, '0');
    final m = date.month.toString().padLeft(2, '0');
    return '$d/$m/${date.year}';
  }

  /// Formats date as MM/yyyy (e.g. "10/2026").
  static String formatMonth(DateTime date) {
    final m = date.month.toString().padLeft(2, '0');
    return '$m/${date.year}';
  }

  /// Formats date as dd/MM (e.g. "26/10").
  static String formatDayMonth(DateTime date) {
    final d = date.day.toString().padLeft(2, '0');
    final m = date.month.toString().padLeft(2, '0');
    return '$d/$m';
  }

  /// Formats date as full date string (e.g. "Thứ Hai, 26/10/2026").
  static String formatFullDate(DateTime date) {
    final weekdayIndex = (date.weekday - 1).clamp(0, 6);
    final weekday = _weekdays[weekdayIndex];
    return '$weekday, ${formatDate(date)}';
  }

  /// Formats time as HH:mm (e.g. "14:30").
  static String formatTime(DateTime date) {
    final h = date.hour.toString().padLeft(2, '0');
    final min = date.minute.toString().padLeft(2, '0');
    return '$h:$min';
  }

  /// Formats month name (e.g. "Tháng 10/2026").
  static String formatMonthName(DateTime date) {
    return 'Tháng ${date.month}/${date.year}';
  }

  /// Formats short month name (e.g. "Thg 10").
  static String formatShortMonthName(DateTime date) {
    return 'Thg ${date.month}';
  }
}
