import 'package:flutter/material.dart';

/// Golden Horizon cover tone (`#E0EEE8`): base surface and fade colour.
const Color kEventCoverTone = Color(0xFFE0EEE8);

/// Picks the bundled cover photo for an event. Shared by the Event list and
/// Event Details so the same event always shows the same picture.
/// [index] is the event's position in the list (fallback rotation only).
String? eventCoverAsset(String name, int index) {
  final lower = name.toLowerCase();
  if (lower.contains('đà lạt') || lower.contains('da lat')) {
    return 'assets/images/dalat.jpg';
  }
  if (lower.contains('sinh nhật') ||
      lower.contains('tiệc') ||
      lower.contains('dinner')) {
    return 'assets/images/dinner.jpg';
  }
  if (lower.contains('kyoto') ||
      lower.contains('nhật') ||
      lower.contains('hà nội')) {
    return 'assets/images/kyoto.jpg';
  }
  const assets = [
    'assets/images/dalat.jpg',
    'assets/images/dinner.jpg',
    'assets/images/kyoto.jpg',
  ];
  return assets[(index < 0 ? 0 : index) % assets.length];
}

/// Cover photo faded into the tonal sage-aqua surface with the approved 90deg
/// overlay (no hard seam). A missing or failed image falls back to the plain
/// tonal surface. Fill a `Stack` with it.
class EventCoverBackdrop extends StatelessWidget {
  final String? asset;

  const EventCoverBackdrop({super.key, required this.asset});

  @override
  Widget build(BuildContext context) {
    final a = asset;
    if (a == null) return const ColoredBox(color: kEventCoverTone);
    return ExcludeSemantics(
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            a,
            fit: BoxFit.cover,
            alignment: Alignment.centerRight,
            errorBuilder: (_, _, _) => const ColoredBox(color: kEventCoverTone),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  Color(0xFFE0EEE8),
                  Color(0xF5E0EEE8),
                  Color(0x78E0EEE8),
                  Color(0x1CE0EEE8),
                ],
                stops: [0.0, 0.38, 0.72, 1.0],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
