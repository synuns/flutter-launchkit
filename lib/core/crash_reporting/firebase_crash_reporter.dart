import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:launchkit/core/crash_reporting/crash_reporter.dart';

abstract interface class FirebaseCrashReporterBackend {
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

final class FirebaseCrashReporter implements CrashReporter {
  FirebaseCrashReporter({FirebaseCrashReporterBackend? backend})
    : _backend = backend ?? _PluginFirebaseCrashReporterBackend();

  final FirebaseCrashReporterBackend _backend;
  bool _initialized = false;

  @override
  Future<void> initialize() async {
    if (_initialized) {
      return;
    }
    await _backend.initialize();
    _initialized = true;
  }

  @override
  Future<void> recordError(
    Object error,
    StackTrace stackTrace, {
    required bool fatal,
    String? reason,
  }) async {
    _requireInitialized();
    await _backend.recordError(error, stackTrace, fatal: fatal, reason: reason);
  }

  @override
  Future<void> recordFlutterError(
    FlutterErrorDetails details, {
    required bool fatal,
  }) async {
    _requireInitialized();
    await _backend.recordFlutterError(details, fatal: fatal);
  }

  @override
  Future<void> crash() async {
    _requireInitialized();
    await _backend.crash();
  }

  void _requireInitialized() {
    if (!_initialized) {
      throw StateError('Firebase Crashlytics has not been initialized.');
    }
  }
}

final class _PluginFirebaseCrashReporterBackend
    implements FirebaseCrashReporterBackend {
  FirebaseCrashlytics? _crashlytics;

  @override
  Future<void> initialize() async {
    final crashlytics = FirebaseCrashlytics.instance;
    await crashlytics.setCrashlyticsCollectionEnabled(true);
    _crashlytics = crashlytics;
  }

  @override
  Future<void> recordError(
    Object error,
    StackTrace stackTrace, {
    required bool fatal,
    String? reason,
  }) async {
    await _requireCrashlytics().recordError(
      error,
      stackTrace,
      fatal: fatal,
      reason: reason,
    );
  }

  @override
  Future<void> recordFlutterError(
    FlutterErrorDetails details, {
    required bool fatal,
  }) async {
    await _requireCrashlytics().recordFlutterError(details, fatal: fatal);
  }

  @override
  Future<void> crash() async {
    _requireCrashlytics().crash();
  }

  FirebaseCrashlytics _requireCrashlytics() {
    final crashlytics = _crashlytics;
    if (crashlytics == null) {
      throw StateError('Firebase Crashlytics backend is not initialized.');
    }
    return crashlytics;
  }
}
