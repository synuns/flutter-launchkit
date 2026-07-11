import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:launchkit/app/providers.dart';
import 'package:launchkit/core/analytics/analytics_events.dart';
import 'package:launchkit/core/analytics/analytics_service.dart';
import 'package:launchkit/core/analytics/fake_analytics_service.dart';
import 'package:launchkit/core/crash_reporting/fake_crash_reporter.dart';
import 'package:launchkit/core/logging/app_logger.dart';
import 'package:launchkit/core/storage/fake_key_value_storage.dart';
import 'package:launchkit/core/storage/key_value_storage.dart';
import 'package:launchkit/core/storage/memory_key_value_storage.dart';
import 'package:launchkit/core/storage/startup_settings.dart';
import 'package:launchkit/core/storage/storage_key.dart';
import 'package:launchkit/core/storage/storage_keys.dart';
import 'package:launchkit/features/onboarding/onboarding_controller.dart';

void main() {
  group('OnboardingController', () {
    test('restores completion from the startup snapshot', () {
      final incompleteContainer = _createContainer();
      final completeContainer = _createContainer(
        startupSettings: const StartupSettings(onboardingCompleted: true),
      );
      addTearDown(incompleteContainer.dispose);
      addTearDown(completeContainer.dispose);

      expect(incompleteContainer.read(onboardingControllerProvider), isFalse);
      expect(completeContainer.read(onboardingControllerProvider), isTrue);
    });

    test(
      'persists and logs exactly once for each completion command',
      () async {
        final storage = FakeKeyValueStorage();
        final analytics = FakeAnalyticsService();
        final container = _createContainer(
          storage: storage,
          analytics: analytics,
        );
        addTearDown(container.dispose);
        final controller = container.read(
          onboardingControllerProvider.notifier,
        );

        await controller.complete();

        expect(container.read(onboardingControllerProvider), isTrue);
        expect(await storage.read(StorageKeys.onboardingCompleted), isTrue);
        expect(storage.writeHistory, hasLength(1));
        expect(analytics.events, hasLength(1));
        expect(
          analytics.events.single.name,
          AnalyticsEvents.onboardingCompleted,
        );
        expect(analytics.events.single.parameters, isEmpty);

        await controller.complete();

        expect(storage.writeHistory, hasLength(2));
        expect(analytics.events, hasLength(2));
        expect(
          analytics.events.map((event) => event.name),
          everyElement(AnalyticsEvents.onboardingCompleted),
        );
      },
    );

    test('completed state is restored after an app restart', () async {
      final storage = FakeKeyValueStorage();
      final firstContainer = _createContainer(storage: storage);

      await firstContainer
          .read(onboardingControllerProvider.notifier)
          .complete();
      firstContainer.dispose();

      final reloadedSettings = await StartupSettings.load(storage);
      final restartedContainer = _createContainer(
        startupSettings: reloadedSettings,
        storage: storage,
      );
      addTearDown(restartedContainer.dispose);

      expect(restartedContainer.read(onboardingControllerProvider), isTrue);
    });

    test(
      'reset persists incomplete state without completion analytics',
      () async {
        final storage = FakeKeyValueStorage(
          initialValues: <String, Object?>{
            StorageKeys.onboardingCompleted.name: true,
          },
        );
        final analytics = FakeAnalyticsService();
        final container = _createContainer(
          startupSettings: const StartupSettings(onboardingCompleted: true),
          storage: storage,
          analytics: analytics,
        );
        addTearDown(container.dispose);

        await container.read(onboardingControllerProvider.notifier).reset();

        expect(container.read(onboardingControllerProvider), isFalse);
        expect(await storage.read(StorageKeys.onboardingCompleted), isFalse);
        expect(analytics.events, isEmpty);
        expect(
          (await StartupSettings.load(storage)).onboardingCompleted,
          isFalse,
        );
      },
    );

    test('keeps completion and records a persistence failure', () async {
      final failure = StateError('preferences unavailable');
      final analytics = FakeAnalyticsService();
      final logger = _RecordingLogger();
      final crashReporter = FakeCrashReporter();
      final container = _createContainer(
        storage: _FailingWriteStorage(failure),
        analytics: analytics,
        logger: logger,
        crashReporter: crashReporter,
      );
      addTearDown(container.dispose);

      await container.read(onboardingControllerProvider.notifier).complete();

      expect(container.read(onboardingControllerProvider), isTrue);
      expect(analytics.events, hasLength(1));
      expect(logger.errors, <Object>[failure]);
      expect(crashReporter.errorRecords, hasLength(1));
      expect(crashReporter.errorRecords.single.error, same(failure));
      expect(crashReporter.errorRecords.single.fatal, isFalse);
      expect(
        crashReporter.errorRecords.single.reason,
        'onboarding_persistence_failed',
      );
    });

    test('records analytics failure after persisting completion', () async {
      final failure = StateError('analytics unavailable');
      final storage = FakeKeyValueStorage();
      final analytics = _FailingAnalyticsService(failure);
      final logger = _RecordingLogger();
      final crashReporter = FakeCrashReporter();
      final container = _createContainer(
        storage: storage,
        analytics: analytics,
        logger: logger,
        crashReporter: crashReporter,
      );
      addTearDown(container.dispose);

      await container.read(onboardingControllerProvider.notifier).complete();

      expect(await storage.read(StorageKeys.onboardingCompleted), isTrue);
      expect(analytics.logAttempts, 1);
      expect(logger.errors, <Object>[failure]);
      expect(crashReporter.errorRecords, hasLength(1));
      expect(
        crashReporter.errorRecords.single.reason,
        'onboarding_analytics_failed',
      );
    });

    test('keeps reset state and records a persistence failure', () async {
      final failure = StateError('preferences unavailable');
      final logger = _RecordingLogger();
      final crashReporter = FakeCrashReporter();
      final container = _createContainer(
        startupSettings: const StartupSettings(onboardingCompleted: true),
        storage: _FailingWriteStorage(failure),
        logger: logger,
        crashReporter: crashReporter,
      );
      addTearDown(container.dispose);

      await container.read(onboardingControllerProvider.notifier).reset();

      expect(container.read(onboardingControllerProvider), isFalse);
      expect(logger.errors, <Object>[failure]);
      expect(crashReporter.errorRecords, hasLength(1));
      expect(
        crashReporter.errorRecords.single.reason,
        'onboarding_persistence_failed',
      );
    });
  });
}

ProviderContainer _createContainer({
  StartupSettings startupSettings = StartupSettings.defaults,
  KeyValueStorage? storage,
  AnalyticsService? analytics,
  AppLogger? logger,
  FakeCrashReporter? crashReporter,
}) {
  return ProviderContainer(
    overrides: [
      startupSettingsProvider.overrideWithValue(startupSettings),
      keyValueStorageProvider.overrideWithValue(
        storage ?? FakeKeyValueStorage(),
      ),
      analyticsServiceProvider.overrideWithValue(
        analytics ?? FakeAnalyticsService(),
      ),
      appLoggerProvider.overrideWithValue(logger ?? _RecordingLogger()),
      crashReporterProvider.overrideWithValue(
        crashReporter ?? FakeCrashReporter(),
      ),
    ],
  );
}

final class _FailingWriteStorage extends MemoryKeyValueStorage {
  _FailingWriteStorage(this.failure);

  final Object failure;

  @override
  Future<void> write<T>(StorageKey<T> key, T value) async {
    throw failure;
  }
}

final class _FailingAnalyticsService implements AnalyticsService {
  _FailingAnalyticsService(this.failure);

  final Object failure;
  int logAttempts = 0;

  @override
  Future<void> initialize() async {}

  @override
  Future<void> logEvent(String name, {Map<String, Object>? parameters}) async {
    logAttempts += 1;
    throw failure;
  }
}

final class _RecordingLogger implements AppLogger {
  final List<Object> errors = <Object>[];

  @override
  void debug(String message, {Object? error, StackTrace? stackTrace}) {}

  @override
  void error(String message, {Object? error, StackTrace? stackTrace}) {
    if (error != null) {
      errors.add(error);
    }
  }

  @override
  void info(String message, {Object? error, StackTrace? stackTrace}) {}

  @override
  void warning(String message, {Object? error, StackTrace? stackTrace}) {}
}
