// Test-only SharedPreferences backing store whose writes can be held, failed
// and inspected, so tests can control storage-completion order.
//
// shared_preferences_platform_interface is a transitive dependency of
// shared_preferences; it is the documented way to replace the legacy store.
// ignore_for_file: depend_on_referenced_packages
import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

/// One storage write/removal that has been started on the backing store.
class StoreCall {
  final String kind; // 'set' | 'remove'
  final String key; // without the "flutter." prefix
  final Completer<void> _gate = Completer<void>();
  StoreCall(this.kind, this.key);

  /// Lets the held operation proceed.
  void release() {
    if (!_gate.isCompleted) _gate.complete();
  }

  @override
  String toString() => '$kind:$key';
}

class ControlledPrefsStore extends InMemorySharedPreferencesStore {
  ControlledPrefsStore._(super.data) : super.withData();

  /// Hold every write/removal whose key satisfies this predicate (null = none).
  bool Function(String key)? holdWhere;

  /// When true, writes report failure (and store nothing).
  bool failWrites = false;

  /// Every operation that reached the backing store, in the order started.
  final List<StoreCall> started = [];

  static const _prefix = 'flutter.';
  static String _bare(String k) =>
      k.startsWith(_prefix) ? k.substring(_prefix.length) : k;

  /// Installs a fresh controlled store (after resetting the legacy cache).
  static ControlledPrefsStore install([
    Map<String, Object> initial = const {},
  ]) {
    SharedPreferences.setMockInitialValues(initial);
    final store = ControlledPrefsStore._({
      for (final e in initial.entries)
        e.key.startsWith(_prefix) ? e.key : '$_prefix${e.key}': e.value,
    });
    SharedPreferencesStorePlatform.instance = store;
    return store;
  }

  Future<void> _maybeHold(StoreCall call) async {
    started.add(call);
    final hold = holdWhere;
    if (hold != null && hold(call.key)) await call._gate.future;
  }

  @override
  Future<bool> setValue(String valueType, String key, Object value) async {
    await _maybeHold(StoreCall('set', _bare(key)));
    if (failWrites) return false;
    return super.setValue(valueType, key, value);
  }

  @override
  Future<bool> remove(String key) async {
    await _maybeHold(StoreCall('remove', _bare(key)));
    if (failWrites) return false;
    return super.remove(key);
  }

  /// The value durably stored under [key] right now (null if none).
  Future<Object?> stored(String key) async => (await getAll())['$_prefix$key'];

  /// Operations started on [key] so far.
  List<StoreCall> callsFor(String key) =>
      started.where((c) => c.key == key).toList();

  /// Releases every currently held operation and any started later.
  void releaseAll() {
    holdWhere = null;
    for (final c in started) {
      c.release();
    }
  }
}
