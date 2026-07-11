import 'package:flutter/foundation.dart';

abstract interface class CrashReporter {
  Future<void> initialize();

  Future<void> recordError(
    Object error,
    StackTrace stackTrace, {
    required bool fatal,
    String? reason,
  });

  Future<void> recordFlutterError(
    FlutterErrorDetails details, {
    required bool fatal,
  });

  Future<void> crash();
}
