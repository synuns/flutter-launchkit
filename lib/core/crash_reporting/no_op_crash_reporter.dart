import 'package:flutter/foundation.dart';
import 'package:launchkit/core/crash_reporting/crash_reporter.dart';

final class NoOpCrashReporter implements CrashReporter {
  const NoOpCrashReporter();

  @override
  Future<void> initialize() async {}

  @override
  Future<void> recordError(
    Object error,
    StackTrace stackTrace, {
    required bool fatal,
    String? reason,
  }) async {}

  @override
  Future<void> recordFlutterError(
    FlutterErrorDetails details, {
    required bool fatal,
  }) async {}

  @override
  Future<void> crash() async {}
}
