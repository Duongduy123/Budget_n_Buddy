import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;

class ApiConstants {
  ApiConstants._();

  /// Default port for Spring Boot backend
  static const int port = 8080;

  /// Determine host based on running platform
  static String get defaultHost {
    if (kIsWeb) {
      return 'localhost';
    }
    try {
      if (Platform.isAndroid) {
        // Android emulator maps 10.0.2.2 to host's 127.0.0.1
        return '10.0.2.2';
      }
    } catch (_) {
      // Fallback if platform check is unsupported
    }
    return 'localhost';
  }

  /// Base URL of the Budget&Buddy Java Backend API
  static String get baseUrl => 'http://$defaultHost:$port/api';

  /// Endpoints
  static String get health => '$baseUrl/health';
  static String get authLogin => '$baseUrl/auth/login';
  static String get authRegister => '$baseUrl/auth/register';
  static String get transactions => '$baseUrl/transactions';
  static String get budgets => '$baseUrl/budgets';
  static String get parseExpenses => '$baseUrl/expenses/parse';
  static String get trips => '$baseUrl/trips';
  static String get savingsGoals => '$baseUrl/savings-goals';

  /// Network timeout
  static const Duration timeout = Duration(seconds: 5);
}

