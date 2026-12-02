import 'package:flutter/foundation.dart' show kIsWeb, kReleaseMode;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app.dart';
import 'core/constants/api_constants.dart';
import 'data/repos/api_budget_repo.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Fail closed: a distributable native build must be configured with an explicit HTTPS
  // API base URL. Nothing is sent anywhere and no development address is used.
  if (kReleaseMode && !kIsWeb) {
    final problem = ApiConstants.releaseConfigurationProblem;
    if (problem != null) {
      runApp(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Bản dựng phát hành thiếu cấu hình API an toàn (HTTPS). '
                  'Vui lòng cài đặt phiên bản được cấu hình đúng.',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
        ),
      );
      return;
    }
  }
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );
  // Production only: share identical month-budget reads issued within one burst (Home and the
  // budget progress ask within milliseconds). Tests never run main(), so they stay cold.
  ApiBudgetRepo.burstWindow = const Duration(milliseconds: 500);
  // API-only runtime: every repository is the real API implementation.
  runApp(const BudgetBuddyApp());
}
