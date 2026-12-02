package com.budgetbuddy.budget_buddy

import io.flutter.embedding.android.FlutterFragmentActivity

// local_auth (biometric login) requires a FragmentActivity; FlutterFragmentActivity is a drop-in
// replacement for FlutterActivity.
class MainActivity : FlutterFragmentActivity()
