import 'package:flutter/foundation.dart';

/// Debug-only logger that never emits output in release builds.
/// Callers must never pass URLs, room IDs, cryptographic keys, or passcodes.
class AppLogger {
  static void debug(String message) {
    if (kDebugMode) {
      debugPrint('[Encline] $message');
    }
  }

  static void warn(String message) {
    if (kDebugMode) {
      debugPrint('[Encline][WARN] $message');
    }
  }

  static void error(String message, [Object? error]) {
    if (kDebugMode) {
      final typeSuffix = error != null ? ' (${error.runtimeType})' : '';
      debugPrint('[Encline][ERR] $message$typeSuffix');
    }
  }
}
