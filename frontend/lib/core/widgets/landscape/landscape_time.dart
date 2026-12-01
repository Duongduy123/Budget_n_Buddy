import 'dart:math' as math;

/// Six editorial time phases for the Morning Ivory Living Landscape.
enum LandscapePhase {
  dawn('Bình minh'),
  morning('Buổi sáng'),
  noon('Buổi trưa'),
  afternoon('Buổi chiều'),
  sunset('Hoàng hôn'),
  night('Ban đêm');

  final String label;
  const LandscapePhase(this.label);
}

/// Pure time-to-celestial-position and phase calculator.
///
/// Decouples device local time math from Flutter rendering and state.
class LandscapeTimeCalculator {
  const LandscapeTimeCalculator._();

  /// Returns fractional hour in `[0.0, 24.0)`.
  static double fractionalHour(DateTime time) {
    return time.hour + (time.minute / 60.0) + (time.second / 3600.0);
  }

  /// Classifies [time] into one of the six visual phases.
  static LandscapePhase phaseForTime(DateTime time) {
    final h = fractionalHour(time);
    if (h >= 5.0 && h < 7.5) return LandscapePhase.dawn;
    if (h >= 7.5 && h < 11.0) return LandscapePhase.morning;
    if (h >= 11.0 && h < 14.0) return LandscapePhase.noon;
    if (h >= 14.0 && h < 17.0) return LandscapePhase.afternoon;
    if (h >= 17.0 && h < 19.25) return LandscapePhase.sunset;
    return LandscapePhase.night;
  }

  /// Normalized daytime progress in `[0.0, 1.0]` from 05:00 to 19:15.
  /// Returns `null` when the sun is below the horizon.
  static double? sunProgress(DateTime time) {
    final h = fractionalHour(time);
    const sunrise = 5.0;
    const sunset = 19.25;
    if (h < sunrise || h > sunset) return null;
    return ((h - sunrise) / (sunset - sunrise)).clamp(0.0, 1.0);
  }

  /// Normalized nighttime progress in `[0.0, 1.0]` from 19:00 through 05:15.
  static double moonProgress(DateTime time) {
    final h = fractionalHour(time);
    const moonrise = 19.0;
    const moonset = 5.25;
    const totalNightHours = (24.0 - moonrise) + moonset; // 10.25h
    final elapsed = h >= moonrise ? (h - moonrise) : (h + (24.0 - moonrise));
    return (elapsed / totalNightHours).clamp(0.0, 1.0);
  }

  /// Normalized `(x, y)` coordinates in `[0.0, 1.0]` along a smooth curved arc
  /// from left horizon `(0.14, 0.68)` through upper sky `(0.55, 0.17)` to
  /// right horizon `(0.90, 0.68)`.
  static ({double x, double y}) arcPosition(double t) {
    final clamped = t.clamp(0.0, 1.0);
    final x = 0.14 + (0.90 - 0.14) * clamped;
    // Smooth sinusoidal arch peaking at t = 0.5
    final arch = math.sin(clamped * math.pi);
    final y = 0.68 - arch * 0.51;
    return (x: x, y: y);
  }
}

