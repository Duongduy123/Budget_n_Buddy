import 'dart:async';

import 'package:budget_buddy/data/local/auth_token_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SecureStoreCall {
  final String kind;
  final Completer<void> gate = Completer<void>();
  SecureStoreCall(this.kind);
  void release() {
    if (!gate.isCompleted) gate.complete();
  }
}

/// Test double for the secure boundary; preserves controllable write ordering.
class ControlledAuthTokenStore implements AuthTokenStore {
  String? value;
  bool Function(String operation)? holdWhere;
  final calls = <SecureStoreCall>[];
  ControlledAuthTokenStore({this.value});
  Future<void> _start(String kind) async {
    final call = SecureStoreCall(kind);
    calls.add(call);
    if (holdWhere?.call(kind) ?? false) await call.gate.future;
  }

  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String token) async {
    await _start('write');
    value = token;
  }

  @override
  Future<void> delete() async {
    await _start('delete');
    value = null;
  }

  @override
  Future<void> purgeLegacy() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('budgetbuddy_auth_token');
  }

  void releaseAll() {
    holdWhere = null;
    for (final call in calls) {
      call.release();
    }
  }
}
