import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:launchkit/core/crash_reporting/fake_crash_reporter.dart';
import 'package:launchkit/core/crash_reporting/firebase_crash_reporter.dart';
import 'package:launchkit/core/crash_reporting/no_op_crash_reporter.dart';

void main() {
  group('FakeCrashReporter', () {
    test('counts initialization and explicit crash requests', () async {
      final reporter = FakeCrashReporter();

      await reporter.initialize();
      await reporter.initialize();
      await reporter.crash();
      await reporter.crash();

      expect(reporter.initializationCount, 2);
      expect(reporter.crashRequestCount, 2);
    });

    test('captures immutable fatal and nonfatal error records', () async {
      final reporter = FakeCrashReporter();
      final nonfatalError = StateError('recoverable');
      final fatalError = ArgumentError('fatal');
      final nonfatalStack = StackTrace.current;
      final fatalStack = StackTrace.current;

      await reporter.recordError(
        nonfatalError,
        nonfatalStack,
        fatal: false,
        reason: 'storage write failed',
      );
      await reporter.recordError(fatalError, fatalStack, fatal: true);

      expect(reporter.errorRecords, hasLength(2));
      expect(reporter.errorRecords.first.error, same(nonfatalError));
      expect(reporter.errorRecords.first.stackTrace, same(nonfatalStack));
      expect(reporter.errorRecords.first.fatal, isFalse);
      expect(reporter.errorRecords.first.reason, 'storage write failed');
      expect(reporter.errorRecords.last.error, same(fatalError));
      expect(reporter.errorRecords.last.stackTrace, same(fatalStack));
      expect(reporter.errorRecords.last.fatal, isTrue);
      expect(reporter.errorRecords.last.reason, isNull);
      expect(
        () => reporter.errorRecords.add(reporter.errorRecords.first),
        throwsUnsupportedError,
      );
    });

    test('captures immutable Flutter error detail records', () async {
      final reporter = FakeCrashReporter();
      final details = FlutterErrorDetails(
        exception: StateError('framework failure'),
        stack: StackTrace.current,
        context: ErrorDescription('building test widget'),
      );

      await reporter.recordFlutterError(details, fatal: true);

      expect(reporter.flutterErrorRecords, hasLength(1));
      expect(reporter.flutterErrorRecords.single.details, same(details));
      expect(reporter.flutterErrorRecords.single.fatal, isTrue);
      expect(
        () => reporter.flutterErrorRecords.add(
          reporter.flutterErrorRecords.single,
        ),
        throwsUnsupportedError,
      );
    });
  });

  test('NoOpCrashReporter completes every operation', () async {
    const reporter = NoOpCrashReporter();
    final details = FlutterErrorDetails(exception: StateError('ignored'));

    await reporter.initialize();
    await reporter.recordError(
      StateError('ignored'),
      StackTrace.current,
      fatal: false,
      reason: 'ignored',
    );
    await reporter.recordFlutterError(details, fatal: true);
    await reporter.crash();
  });

  group('FirebaseCrashReporter', () {
    test('does not delegate reports after initialization fails', () async {
      final failure = StateError('crash reporting unavailable');
      final backend = _FakeFirebaseCrashBackend(initializationFailure: failure);
      final reporter = FirebaseCrashReporter(backend: backend);

      await expectLater(reporter.initialize(), throwsA(same(failure)));
      await expectLater(
        reporter.recordError(
          StateError('not delegated'),
          StackTrace.current,
          fatal: false,
        ),
        throwsStateError,
      );
      await expectLater(reporter.crash(), throwsStateError);

      expect(backend.initializationCount, 1);
      expect(backend.errorCount, 0);
      expect(backend.crashCount, 0);
    });

    test('delegates reports only after successful initialization', () async {
      final backend = _FakeFirebaseCrashBackend();
      final reporter = FirebaseCrashReporter(backend: backend);
      final error = StateError('delegated');
      final stackTrace = StackTrace.current;
      final details = FlutterErrorDetails(exception: error, stack: stackTrace);

      await reporter.initialize();
      await reporter.initialize();
      await reporter.recordError(
        error,
        stackTrace,
        fatal: false,
        reason: 'explicit test',
      );
      await reporter.recordFlutterError(details, fatal: true);
      await reporter.crash();

      expect(backend.initializationCount, 1);
      expect(backend.errorCount, 1);
      expect(backend.flutterErrorCount, 1);
      expect(backend.crashCount, 1);
    });
  });
}

final class _FakeFirebaseCrashBackend implements FirebaseCrashReporterBackend {
  _FakeFirebaseCrashBackend({this.initializationFailure});

  final Object? initializationFailure;
  int initializationCount = 0;
  int errorCount = 0;
  int flutterErrorCount = 0;
  int crashCount = 0;

  @override
  Future<void> initialize() async {
    initializationCount += 1;
    final failure = initializationFailure;
    if (failure != null) {
      throw failure;
    }
  }

  @override
  Future<void> recordError(
    Object error,
    StackTrace stackTrace, {
    required bool fatal,
    String? reason,
  }) async {
    errorCount += 1;
  }

  @override
  Future<void> recordFlutterError(
    FlutterErrorDetails details, {
    required bool fatal,
  }) async {
    flutterErrorCount += 1;
  }

  @override
  Future<void> crash() async {
    crashCount += 1;
  }
}
