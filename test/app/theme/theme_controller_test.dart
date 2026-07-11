import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:launchkit/app/providers.dart';
import 'package:launchkit/app/theme/theme_controller.dart';
import 'package:launchkit/core/analytics/analytics_events.dart';
import 'package:launchkit/core/analytics/fake_analytics_service.dart';
import 'package:launchkit/core/crash_reporting/fake_crash_reporter.dart';
import 'package:launchkit/core/logging/app_logger.dart';
import 'package:launchkit/core/storage/fake_key_value_storage.dart';
import 'package:launchkit/core/storage/key_value_storage.dart';
import 'package:launchkit/core/storage/memory_key_value_storage.dart';
import 'package:launchkit/core/storage/startup_settings.dart';
import 'package:launchkit/core/storage/storage_key.dart';
import 'package:launchkit/core/storage/storage_keys.dart';

void main() {
  group('ThemeController', () {
    test('restores the startup theme synchronously', () {
      final container = _createContainer(
        startupSettings: const StartupSettings(themeMode: 'dark'),
      );
      addTearDown(container.dispose);

      expect(container.read(themeControllerProvider), ThemeMode.dark);
    });

    test('uses system mode for an unknown startup value', () {
      final container = _createContainer(
        startupSettings: const StartupSettings(themeMode: 'sepia'),
      );
      addTearDown(container.dispose);

      expect(container.read(themeControllerProvider), ThemeMode.system);
    });

    test(
      'updates immediately and awaits persistence before completing',
      () async {
        final storage = _BlockingWriteStorage();
        final analytics = FakeAnalyticsService();
        final container = _createContainer(
          storage: storage,
          analytics: analytics,
        );
        addTearDown(container.dispose);
        final controller = container.read(themeControllerProvider.notifier);
        var commandCompleted = false;

        final command = controller
            .setThemeMode(ThemeMode.light)
            .whenComplete(() => commandCompleted = true);
        await storage.writeStarted.future;

        expect(container.read(themeControllerProvider), ThemeMode.light);
        expect(commandCompleted, isFalse);

        storage.releaseWrite();
        await command;

        expect(await storage.read(StorageKeys.themeMode), ThemeMode.light.name);
        expect(commandCompleted, isTrue);
        expect(analytics.events, hasLength(1));
        expect(analytics.events.single.name, AnalyticsEvents.themeChanged);
        expect(analytics.events.single.parameters, <String, Object>{
          AnalyticsParameters.themeMode: ThemeMode.light.name,
        });
      },
    );

    test('serializes rapid changes so the newest mode is persisted', () async {
      final storage = _ControllableWriteStorage();
      final container = _createContainer(storage: storage);
      addTearDown(container.dispose);
      final controller = container.read(themeControllerProvider.notifier);

      final firstChange = controller.setThemeMode(ThemeMode.light);
      await storage.firstWriteStarted.future;

      final secondChange = controller.setThemeMode(ThemeMode.dark);

      expect(container.read(themeControllerProvider), ThemeMode.dark);

      storage.releaseFirstWrite();
      await Future.wait(<Future<void>>[firstChange, secondChange]);

      expect(storage.maxConcurrentWrites, 1);
      expect(await storage.read(StorageKeys.themeMode), ThemeMode.dark.name);
    });

    test('continues queued changes after a persistence failure', () async {
      final failure = StateError('preferences unavailable');
      final storage = _ControllableWriteStorage(firstFailure: failure);
      final logger = _RecordingLogger();
      final crashReporter = FakeCrashReporter();
      final container = _createContainer(
        storage: storage,
        logger: logger,
        crashReporter: crashReporter,
      );
      addTearDown(container.dispose);
      final controller = container.read(themeControllerProvider.notifier);

      final failedChange = controller.setThemeMode(ThemeMode.dark);
      await storage.firstWriteStarted.future;
      final latestChange = controller.setThemeMode(ThemeMode.light);

      expect(container.read(themeControllerProvider), ThemeMode.light);

      storage.releaseFirstWrite();
      await Future.wait(<Future<void>>[failedChange, latestChange]);

      expect(storage.maxConcurrentWrites, 1);
      expect(await storage.read(StorageKeys.themeMode), ThemeMode.light.name);
      expect(logger.errors, <Object>[failure]);
      expect(crashReporter.errorRecords, hasLength(1));
      expect(crashReporter.errorRecords.single.error, same(failure));
      expect(
        crashReporter.errorRecords.single.reason,
        'theme_mode_persistence_failed',
      );
    });

    test(
      'does not repeat persistence or analytics for the active mode',
      () async {
        final storage = FakeKeyValueStorage();
        final analytics = FakeAnalyticsService();
        final container = _createContainer(
          storage: storage,
          analytics: analytics,
        );
        addTearDown(container.dispose);

        await container
            .read(themeControllerProvider.notifier)
            .setThemeMode(ThemeMode.system);

        expect(storage.writeHistory, isEmpty);
        expect(analytics.events, isEmpty);
      },
    );

    test('keeps the new mode and records a nonfatal storage failure', () async {
      final failure = StateError('preferences unavailable');
      final storage = _FailingWriteStorage(failure);
      final logger = _RecordingLogger();
      final crashReporter = FakeCrashReporter();
      final container = _createContainer(
        storage: storage,
        logger: logger,
        crashReporter: crashReporter,
      );
      addTearDown(container.dispose);

      await container
          .read(themeControllerProvider.notifier)
          .setThemeMode(ThemeMode.dark);

      expect(container.read(themeControllerProvider), ThemeMode.dark);
      expect(logger.errors, <Object>[failure]);
      expect(crashReporter.errorRecords, hasLength(1));
      expect(crashReporter.errorRecords.single.error, same(failure));
      expect(crashReporter.errorRecords.single.fatal, isFalse);
      expect(
        crashReporter.errorRecords.single.reason,
        'theme_mode_persistence_failed',
      );
    });
  });
}

ProviderContainer _createContainer({
  StartupSettings startupSettings = StartupSettings.defaults,
  KeyValueStorage? storage,
  FakeAnalyticsService? analytics,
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

final class _BlockingWriteStorage extends MemoryKeyValueStorage {
  final Completer<void> writeStarted = Completer<void>();
  final Completer<void> _writeRelease = Completer<void>();

  void releaseWrite() {
    _writeRelease.complete();
  }

  @override
  Future<void> write<T>(StorageKey<T> key, T value) async {
    if (!writeStarted.isCompleted) {
      writeStarted.complete();
    }
    await _writeRelease.future;
    await super.write(key, value);
  }
}

final class _ControllableWriteStorage extends MemoryKeyValueStorage {
  _ControllableWriteStorage({this.firstFailure});

  final Object? firstFailure;
  final Completer<void> firstWriteStarted = Completer<void>();
  final Completer<void> _firstWriteRelease = Completer<void>();

  var _startedWrites = 0;
  var _activeWrites = 0;
  var maxConcurrentWrites = 0;

  void releaseFirstWrite() {
    _firstWriteRelease.complete();
  }

  @override
  Future<void> write<T>(StorageKey<T> key, T value) async {
    final isFirstWrite = _startedWrites == 0;
    _startedWrites += 1;
    _activeWrites += 1;
    if (_activeWrites > maxConcurrentWrites) {
      maxConcurrentWrites = _activeWrites;
    }

    try {
      if (isFirstWrite) {
        firstWriteStarted.complete();
        await _firstWriteRelease.future;
        if (firstFailure case final failure?) {
          throw failure;
        }
      }

      await super.write(key, value);
    } finally {
      _activeWrites -= 1;
    }
  }
}

final class _FailingWriteStorage extends MemoryKeyValueStorage {
  _FailingWriteStorage(this.failure);

  final Object failure;

  @override
  Future<void> write<T>(StorageKey<T> key, T value) async {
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
