import 'dart:ui' show Color, lerpDouble;

import 'landscape_time.dart';

/// Immutable visual configuration for a specific moment in the 24-hour cycle.
class LandscapeConfig {
  final LandscapePhase phase;
  final double fractionalHour;
  final Color skyTopColor;
  final Color skyHorizonColor;
  final Color sunTopColor;
  final Color sunBottomColor;
  final Color glowInnerColor;
  final Color glowOuterColor;
  final double sunIntensity;
  final double sunVisibility;
  final double moonVisibility;
  final double starOpacity;
  final Color moonColor;
  final Color hillBackColor;
  final Color hillMidColor;
  final Color hillFrontColor;

  const LandscapeConfig({
    required this.phase,
    required this.fractionalHour,
    required this.skyTopColor,
    required this.skyHorizonColor,
    required this.sunTopColor,
    required this.sunBottomColor,
    required this.glowInnerColor,
    required this.glowOuterColor,
    required this.sunIntensity,
    required this.sunVisibility,
    required this.moonVisibility,
    required this.starOpacity,
    required this.moonColor,
    required this.hillBackColor,
    required this.hillMidColor,
    required this.hillFrontColor,
  });

  static LandscapeConfig lerp(
    LandscapeConfig a,
    LandscapeConfig b,
    double t,
    LandscapePhase resolvedPhase,
    double resolvedHour,
  ) {
    final clamped = t.clamp(0.0, 1.0);
    return LandscapeConfig(
      phase: resolvedPhase,
      fractionalHour: resolvedHour,
      skyTopColor: Color.lerp(a.skyTopColor, b.skyTopColor, clamped)!,
      skyHorizonColor: Color.lerp(
        a.skyHorizonColor,
        b.skyHorizonColor,
        clamped,
      )!,
      sunTopColor: Color.lerp(a.sunTopColor, b.sunTopColor, clamped)!,
      sunBottomColor: Color.lerp(a.sunBottomColor, b.sunBottomColor, clamped)!,
      glowInnerColor: Color.lerp(a.glowInnerColor, b.glowInnerColor, clamped)!,
      glowOuterColor: Color.lerp(a.glowOuterColor, b.glowOuterColor, clamped)!,
      sunIntensity: lerpDouble(a.sunIntensity, b.sunIntensity, clamped)!,
      sunVisibility: lerpDouble(a.sunVisibility, b.sunVisibility, clamped)!,
      moonVisibility: lerpDouble(a.moonVisibility, b.moonVisibility, clamped)!,
      starOpacity: lerpDouble(a.starOpacity, b.starOpacity, clamped)!,
      moonColor: Color.lerp(a.moonColor, b.moonColor, clamped)!,
      hillBackColor: Color.lerp(a.hillBackColor, b.hillBackColor, clamped)!,
      hillMidColor: Color.lerp(a.hillMidColor, b.hillMidColor, clamped)!,
      hillFrontColor: Color.lerp(a.hillFrontColor, b.hillFrontColor, clamped)!,
    );
  }
}

class _KeyframeStop {
  final double hour;
  final LandscapeConfig config;
  const _KeyframeStop(this.hour, this.config);
}

/// Resolves smoothly interpolated [LandscapeConfig] across the 24-hour cycle.
///
/// All palettes preserve Morning Ivory readability on the left headline region
/// while giving the right horizon a distinct editorial atmosphere per phase.
class LandscapeConfigResolver {
  const LandscapeConfigResolver._();

  static const _nightConfig = LandscapeConfig(
    phase: LandscapePhase.night,
    fractionalHour: 0.0,
    skyTopColor: Color(0xFFD5DEE9),
    skyHorizonColor: Color(0xFFEAEEF3),
    sunTopColor: Color(0xFFFFB284),
    sunBottomColor: Color(0xFFFFD6A8),
    glowInnerColor: Color(0xFFCAD6E8),
    glowOuterColor: Color(0xFFE5EAF2),
    sunIntensity: 0.25,
    sunVisibility: 0.0,
    moonVisibility: 1.0,
    starOpacity: 1.0,
    moonColor: Color(0xFFFDFBF2),
    hillBackColor: Color(0xFF9AAABB),
    hillMidColor: Color(0xFF607687),
    hillFrontColor: Color(0xFF2B4152),
  );

  static const _dawnConfig = LandscapeConfig(
    phase: LandscapePhase.dawn,
    fractionalHour: 6.0,
    skyTopColor: Color(0xFFF7E4D8),
    skyHorizonColor: Color(0xFFFCEFE2),
    sunTopColor: Color(0xFFFFA97A),
    sunBottomColor: Color(0xFFFFD8AC),
    glowInnerColor: Color(0xFFFFB98E),
    glowOuterColor: Color(0xFFF7D59C),
    sunIntensity: 0.72,
    sunVisibility: 1.0,
    moonVisibility: 0.0,
    starOpacity: 0.0,
    moonColor: Color(0xFFFDFBF2),
    hillBackColor: Color(0xFFD7D2C6),
    hillMidColor: Color(0xFF9AB29D),
    hillFrontColor: Color(0xFF4C7660),
  );

  static const _morningConfig = LandscapeConfig(
    phase: LandscapePhase.morning,
    fractionalHour: 9.0,
    skyTopColor: Color(0xFFEFF4EA),
    skyHorizonColor: Color(0xFFF8F5EA),
    sunTopColor: Color(0xFFFFC58A),
    sunBottomColor: Color(0xFFFFE5B8),
    glowInnerColor: Color(0xFFFFCCA0),
    glowOuterColor: Color(0xFFF7E2AE),
    sunIntensity: 0.85,
    sunVisibility: 1.0,
    moonVisibility: 0.0,
    starOpacity: 0.0,
    moonColor: Color(0xFFFDFBF2),
    hillBackColor: Color(0xFFCFE0C3),
    hillMidColor: Color(0xFF93B79A),
    hillFrontColor: Color(0xFF427A5D),
  );

  static const _noonConfig = LandscapeConfig(
    phase: LandscapePhase.noon,
    fractionalHour: 12.5,
    skyTopColor: Color(0xFFE7F0EA),
    skyHorizonColor: Color(0xFFF7F7EE),
    sunTopColor: Color(0xFFFFD778),
    sunBottomColor: Color(0xFFFFF0BC),
    glowInnerColor: Color(0xFFFFDF8E),
    glowOuterColor: Color(0xFFF5E9B8),
    sunIntensity: 1.0,
    sunVisibility: 1.0,
    moonVisibility: 0.0,
    starOpacity: 0.0,
    moonColor: Color(0xFFFDFBF2),
    hillBackColor: Color(0xFFC7DEC2),
    hillMidColor: Color(0xFF83B18E),
    hillFrontColor: Color(0xFF2D6E4E),
  );

  static const _afternoonConfig = LandscapeConfig(
    phase: LandscapePhase.afternoon,
    fractionalHour: 15.5,
    skyTopColor: Color(0xFFF4EFE0),
    skyHorizonColor: Color(0xFFFAF3E4),
    sunTopColor: Color(0xFFFFBF73),
    sunBottomColor: Color(0xFFFFE3A8),
    glowInnerColor: Color(0xFFFFCA82),
    glowOuterColor: Color(0xFFF2D69E),
    sunIntensity: 0.88,
    sunVisibility: 1.0,
    moonVisibility: 0.0,
    starOpacity: 0.0,
    moonColor: Color(0xFFFDFBF2),
    hillBackColor: Color(0xFFD5DFBC),
    hillMidColor: Color(0xFF8FAF88),
    hillFrontColor: Color(0xFF3E6F4E),
  );

  static const _sunsetConfig = LandscapeConfig(
    phase: LandscapePhase.sunset,
    fractionalHour: 18.0,
    skyTopColor: Color(0xFFF2D5C8),
    skyHorizonColor: Color(0xFFFAE6D3),
    sunTopColor: Color(0xFFFF8F6B),
    sunBottomColor: Color(0xFFFFC98A),
    glowInnerColor: Color(0xFFFF9F75),
    glowOuterColor: Color(0xFFF5C18A),
    sunIntensity: 0.78,
    sunVisibility: 1.0,
    moonVisibility: 0.0,
    starOpacity: 0.0,
    moonColor: Color(0xFFFDFBF2),
    hillBackColor: Color(0xFFCBB9B3),
    hillMidColor: Color(0xFF8A8E7D),
    hillFrontColor: Color(0xFF3F5949),
  );

  static const List<_KeyframeStop> _stops = [
    _KeyframeStop(0.0, _nightConfig),
    _KeyframeStop(4.75, _nightConfig),
    _KeyframeStop(6.0, _dawnConfig),
    _KeyframeStop(9.0, _morningConfig),
    _KeyframeStop(12.5, _noonConfig),
    _KeyframeStop(15.5, _afternoonConfig),
    _KeyframeStop(18.0, _sunsetConfig),
    _KeyframeStop(19.5, _nightConfig),
    _KeyframeStop(24.0, _nightConfig),
  ];

  /// Continuously interpolates [LandscapeConfig] for [time].
  static LandscapeConfig resolve(DateTime time) {
    final hour = LandscapeTimeCalculator.fractionalHour(time);
    final phase = LandscapeTimeCalculator.phaseForTime(time);

    for (var i = 0; i < _stops.length - 1; i++) {
      final start = _stops[i];
      final end = _stops[i + 1];
      if (hour >= start.hour && hour <= end.hour) {
        final span = end.hour - start.hour;
        final t = span <= 0 ? 0.0 : (hour - start.hour) / span;
        return LandscapeConfig.lerp(start.config, end.config, t, phase, hour);
      }
    }
    return _nightConfig;
  }
}
