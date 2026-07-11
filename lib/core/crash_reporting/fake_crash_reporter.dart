import 'package:flutter/foundation.dart';
import 'package:launchkit/core/crash_reporting/crash_reporter.dart';

final class CrashErrorRecord {
  const CrashErrorRecord({
    required this.error,
    required this.stackTrace,
    required this.fatal,
    required this.reason,
  });

  final Object error;
  final StackTrace stackTrace;
  final bool fatal;
  final String? reason;
}

final class FlutterCrashErrorRecord {
  const FlutterCrashErrorRecord({required this.details, required this.fatal});

  final FlutterErrorDetails details;
  final bool fatal;
}

final class FakeCrashReporter implements CrashReporter {
  int _initializationCount = 0;
  int _crashRequestCount = 0;
  final List<CrashErrorRecord> _errorRecords = <CrashErrorRecord>[];
  final List<FlutterCrashErrorRecord> _flutterErrorRecords =
      <FlutterCrashErrorRecord>[];

  int get initializationCount => _initializationCount;
  int get crashRequestCount => _crashRequestCount;
  List<CrashErrorRecord> get errorRecords =>
      List<CrashErrorRecord>.unmodifiable(_errorRecords);
  List<FlutterCrashErrorRecord> get flutterErrorRecords =>
      List<FlutterCrashErrorRecord>.unmodifiable(_flutterErrorRecords);

  @override
  Future<void> initialize() async {
    _initializationCount += 1;
  }

  @override
  Future<void> recordError(
    Object error,
    StackTrace stackTrace, {
    required bool fatal,
    String? reason,
  }) async {
    _errorRecords.add(
      CrashErrorRecord(
        error: error,
        stackTrace: stackTrace,
        fatal: fatal,
        reason: reason,
      ),
    );
  }

  @override
  Future<void> recordFlutterError(
    FlutterErrorDetails details, {
    required bool fatal,
  }) async {
    _flutterErrorRecords.add(
      FlutterCrashErrorRecord(details: details, fatal: fatal),
    );
  }

  @override
  Future<void> crash() async {
    _crashRequestCount += 1;
  }
}
