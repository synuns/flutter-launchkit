import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:launchkit/app/locale/locale_controller.dart';
import 'package:launchkit/app/providers.dart';
import 'package:launchkit/core/crash_reporting/fake_crash_reporter.dart';
import 'package:launchkit/core/logging/app_logger.dart';
import 'package:launchkit/core/storage/fake_key_value_storage.dart';
import 'package:launchkit/core/storage/key_value_storage.dart';
import 'package:launchkit/core/storage/memory_key_value_storage.dart';
import 'package:launchkit/core/storage/startup_settings.dart';
import 'package:launchkit/core/storage/storage_key.dart';
import 'package:launchkit/core/storage/storage_keys.dart';

void main() {
  group('LocaleController', () {
    test('restores Korean from startup settings', () {
      final container = _createContainer(
        startupSettings: const StartupSettings(localeCode: 'ko'),
      );
      addTearDown(container.dispose);

      expect(container.read(localeControllerProvider), const Locale('ko'));
    });

    test('uses the system locale for null or unsupported startup codes', () {
      final systemContainer = _createContainer();
      final unsupportedContainer = _createContainer(
        startupSettings: const StartupSettings(localeCode: 'fr'),
      );
      addTearDown(systemContainer.dispose);
      addTearDown(unsupportedContainer.dispose);

      expect(systemContainer.read(localeControllerProvider), isNull);
      expect(unsupportedContainer.read(localeControllerProvider), isNull);
    });

    test('encodes English, Korean, and system locale selections', () async {
      final storage = FakeKeyValueStorage();
      final container = _createContainer(storage: storage);
      addTearDown(container.dispose);
      final controller = container.read(localeControllerProvider.notifier);

      await controller.setLocale(const Locale('en', 'US'));
      expect(container.read(localeControllerProvider), const Locale('en'));
      expect(await storage.read(StorageKeys.locale), 'en');

      await controller.setLocale(const Locale('ko'));
      expect(container.read(localeControllerProvider), const Locale('ko'));
      expect(await storage.read(StorageKeys.locale), 'ko');

      await controller.setLocale(null);
      expect(container.read(localeControllerProvider), isNull);
      expect(await storage.read(StorageKeys.locale), isNull);
    });

    test(
      'serializes rapid changes so the newest locale is persisted',
      () async {
        final storage = _ControllableMutationStorage();
        final container = _createContainer(storage: storage);
        addTearDown(container.dispose);
        final controller = container.read(localeControllerProvider.notifier);

        final firstChange = controller.setLocale(const Locale('en'));
        await storage.firstMutationStarted.future;

        final secondChange = controller.setLocale(null);

        expect(container.read(localeControllerProvider), isNull);

        storage.releaseFirstMutation();
        await Future.wait(<Future<void>>[firstChange, secondChange]);

        expect(storage.maxConcurrentMutations, 1);
        expect(await storage.read(StorageKeys.locale), isNull);
      },
    );

    test('continues queued changes after a persistence failure', () async {
      final failure = StateError('preferences unavailable');
      final storage = _ControllableMutationStorage(firstFailure: failure);
      final logger = _RecordingLogger();
      final crashReporter = FakeCrashReporter();
      final container = _createContainer(
        storage: storage,
        logger: logger,
        crashReporter: crashReporter,
      );
      addTearDown(container.dispose);
      final controller = container.read(localeControllerProvider.notifier);

      final failedChange = controller.setLocale(const Locale('ko'));
      await storage.firstMutationStarted.future;
      final latestChange = controller.setLocale(const Locale('en'));

      expect(container.read(localeControllerProvider), const Locale('en'));

      storage.releaseFirstMutation();
      await Future.wait(<Future<void>>[failedChange, latestChange]);

      expect(storage.maxConcurrentMutations, 1);
      expect(await storage.read(StorageKeys.locale), 'en');
      expect(logger.errors, <Object>[failure]);
      expect(crashReporter.errorRecords, hasLength(1));
      expect(crashReporter.errorRecords.single.error, same(failure));
      expect(
        crashReporter.errorRecords.single.reason,
        'locale_persistence_failed',
      );
    });

    test('rejects locales outside the generated catalog', () async {
      final container = _createContainer();
      addTearDown(container.dispose);
      final controller = container.read(localeControllerProvider.notifier);

      await expectLater(
        controller.setLocale(const Locale('fr')),
        throwsArgumentError,
      );

      expect(container.read(localeControllerProvider), isNull);
    });

    test(
      'keeps the new locale and records a nonfatal storage failure',
      () async {
        final failure = StateError('preferences unavailable');
        final logger = _RecordingLogger();
        final crashReporter = FakeCrashReporter();
        final container = _createContainer(
          storage: _FailingStorage(failure),
          logger: logger,
          crashReporter: crashReporter,
        );
        addTearDown(container.dispose);

        await container
            .read(localeControllerProvider.notifier)
            .setLocale(const Locale('ko'));

        expect(container.read(localeControllerProvider), const Locale('ko'));
        expect(logger.errors, <Object>[failure]);
        expect(crashReporter.errorRecords, hasLength(1));
        expect(crashReporter.errorRecords.single.error, same(failure));
        expect(crashReporter.errorRecords.single.fatal, isFalse);
        expect(
          crashReporter.errorRecords.single.reason,
          'locale_persistence_failed',
        );
      },
    );
  });
}

ProviderContainer _createContainer({
  StartupSettings startupSettings = StartupSettings.defaults,
  KeyValueStorage? storage,
  AppLogger? logger,
  FakeCrashReporter? crashReporter,
}) {
  return ProviderContainer(
    overrides: [
      startupSettingsProvider.overrideWithValue(startupSettings),
      keyValueStorageProvider.overrideWithValue(
        storage ?? FakeKeyValueStorage(),
      ),
      appLoggerProvider.overrideWithValue(logger ?? _RecordingLogger()),
      crashReporterProvider.overrideWithValue(
        crashReporter ?? FakeCrashReporter(),
      ),
    ],
  );
}

final class _FailingStorage extends MemoryKeyValueStorage {
  _FailingStorage(this.failure);

  final Object failure;

  @override
  Future<void> write<T>(StorageKey<T> key, T value) async {
    throw failure;
  }

  @override
  Future<void> remove<T>(StorageKey<T> key) async {
    throw failure;
  }
}

final class _ControllableMutationStorage extends MemoryKeyValueStorage {
  _ControllableMutationStorage({this.firstFailure});

  final Object? firstFailure;
  final Completer<void> firstMutationStarted = Completer<void>();
  final Completer<void> _firstMutationRelease = Completer<void>();

  var _startedMutations = 0;
  var _activeMutations = 0;
  var maxConcurrentMutations = 0;

  void releaseFirstMutation() {
    _firstMutationRelease.complete();
  }

  @override
  Future<void> write<T>(StorageKey<T> key, T value) async {
    await _runMutation(() => super.write(key, value));
  }

  @override
  Future<void> remove<T>(StorageKey<T> key) async {
    await _runMutation(() => super.remove(key));
  }

  Future<void> _runMutation(Future<void> Function() mutation) async {
    final isFirstMutation = _startedMutations == 0;
    _startedMutations += 1;
    _activeMutations += 1;
    if (_activeMutations > maxConcurrentMutations) {
      maxConcurrentMutations = _activeMutations;
    }

    try {
      if (isFirstMutation) {
        firstMutationStarted.complete();
        await _firstMutationRelease.future;
        if (firstFailure case final failure?) {
          throw failure;
        }
      }

      await mutation();
    } finally {
      _activeMutations -= 1;
    }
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
