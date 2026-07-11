import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:launchkit/app/providers.dart';
import 'package:launchkit/core/analytics/analytics_events.dart';
import 'package:launchkit/core/storage/storage_keys.dart';

final NotifierProvider<ThemeController, ThemeMode> themeControllerProvider =
    NotifierProvider<ThemeController, ThemeMode>(ThemeController.new);

final class ThemeController extends Notifier<ThemeMode> {
  Future<void> _persistenceQueue = Future<void>.value();

  @override
  ThemeMode build() {
    final storedMode = ref.watch(startupSettingsProvider).themeMode;
    return switch (storedMode) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (state == mode) {
      return;
    }

    state = mode;

    final previousPersistence = _persistenceQueue;
    final persistence = _persistAfter(previousPersistence, mode);
    _persistenceQueue = persistence;
    await persistence;

    try {
      await ref
          .read(analyticsServiceProvider)
          .logEvent(
            AnalyticsEvents.themeChanged,
            parameters: <String, Object>{
              AnalyticsParameters.themeMode: mode.name,
            },
          );
    } catch (error, stackTrace) {
      await _recordFailure(
        message: 'Failed to record the theme change analytics event.',
        error: error,
        stackTrace: stackTrace,
        reason: 'theme_mode_analytics_failed',
      );
    }
  }

  Future<void> _persistAfter(
    Future<void> previousPersistence,
    ThemeMode mode,
  ) async {
    try {
      await previousPersistence;
    } on Object {
      // The prior caller receives its error; later persistence must continue.
    }

    try {
      await ref
          .read(keyValueStorageProvider)
          .write(StorageKeys.themeMode, mode.name);
    } catch (error, stackTrace) {
      await _recordFailure(
        message: 'Failed to persist the selected theme mode.',
        error: error,
        stackTrace: stackTrace,
        reason: 'theme_mode_persistence_failed',
      );
    }
  }

  Future<void> _recordFailure({
    required String message,
    required Object error,
    required StackTrace stackTrace,
    required String reason,
  }) async {
    final logger = ref.read(appLoggerProvider);
    logger.error(message, error: error, stackTrace: stackTrace);

    try {
      await ref
          .read(crashReporterProvider)
          .recordError(error, stackTrace, fatal: false, reason: reason);
    } catch (reportingError, reportingStackTrace) {
      logger.error(
        'Failed to record a nonfatal theme controller error.',
        error: reportingError,
        stackTrace: reportingStackTrace,
      );
    }
  }
}
