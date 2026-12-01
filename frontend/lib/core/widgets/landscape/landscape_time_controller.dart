import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'landscape_config.dart';
import 'landscape_time.dart';

/// Synchronizes the time-adaptive landscape with device local time without
/// triggering rebuilds on unrelated dashboard financial widgets.
///
/// Refreshes on:
/// - Initial mount / page reload
/// - Explicit [refreshNow] calls (e.g., user login)
/// - App resuming from background ([AppLifecycleState.resumed])
/// - Every [refreshInterval] (default 300 seconds) while active
class LandscapeTimeController extends ChangeNotifier
    with WidgetsBindingObserver {
  static const Duration defaultRefreshInterval = Duration(seconds: 300);

  final Duration refreshInterval;
  final DateTime Function() _clock;

  Timer? _periodicTimer;
  DateTime _currentTime;
  DateTime? _debugTimeOverride;
  bool _isDisposed = false;

  LandscapeTimeController({
    this.refreshInterval = defaultRefreshInterval,
    DateTime Function()? clock,
    bool autoStart = true,
  }) : _clock = clock ?? DateTime.now,
       _currentTime = (clock ?? DateTime.now)() {
    if (autoStart) {
      WidgetsBinding.instance.addObserver(this);
      _startTimer();
    }
  }

  /// Effective local time (or development override when set in debug mode).
  DateTime get currentTime => _debugTimeOverride ?? _currentTime;

  /// Active development-only time override, if any.
  DateTime? get debugTimeOverride => _debugTimeOverride;

  /// Current resolved visual configuration for [currentTime].
  LandscapeConfig get config => LandscapeConfigResolver.resolve(currentTime);

  /// Current phase label.
  LandscapePhase get phase => config.phase;

  /// Current normalized sun progress (`null` at night).
  double? get sunProgress => LandscapeTimeCalculator.sunProgress(currentTime);

  /// Current normalized moon progress.
  double get moonProgress => LandscapeTimeCalculator.moonProgress(currentTime);

  void _startTimer() {
    _periodicTimer?.cancel();
    _periodicTimer = Timer.periodic(refreshInterval, (_) {
      refreshNow();
    });
  }

  /// Immediately synchronizes with device local time and notifies listeners.
  void refreshNow() {
    if (_isDisposed) return;
    _currentTime = _clock();
    notifyListeners();
  }

  /// Development-only override to inspect any phase (`null` restores device time).
  void setDebugTimeOverride(DateTime? overrideTime) {
    if (_isDisposed) return;
    if (!kDebugMode && overrideTime != null) return;
    _debugTimeOverride = overrideTime;
    notifyListeners();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      refreshNow();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _periodicTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}

