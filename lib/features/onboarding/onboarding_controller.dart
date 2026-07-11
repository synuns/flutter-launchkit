import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:launchkit/app/providers.dart';
import 'package:launchkit/core/analytics/analytics_events.dart';
import 'package:launchkit/core/crash_reporting/crash_reporter.dart';
import 'package:launchkit/core/logging/app_logger.dart';
import 'package:launchkit/core/storage/storage_keys.dart';

final NotifierProvider<OnboardingController, bool>
onboardingControllerProvider = NotifierProvider<OnboardingController, bool>(
  OnboardingController.new,
);

final class OnboardingController extends Notifier<bool> {
  @override
  bool build() {
    return ref.watch(startupSettingsProvider).onboardingCompleted;
  }

  Future<void> complete() async {
    final storage = ref.read(keyValueStorageProvider);
    final analytics = ref.read(analyticsServiceProvider);
    final logger = ref.read(appLoggerProvider);
    final crashReporter = ref.read(crashReporterProvider);
    state = true;

    try {
      await storage.write(StorageKeys.onboardingCompleted, true);
    } catch (error, stackTrace) {
      await _recordFailure(
        logger: logger,
        crashReporter: crashReporter,
        message: 'Failed to persist onboarding completion.',
        error: error,
        stackTrace: stackTrace,
        reason: 'onboarding_persistence_failed',
      );
    }

    try {
      await analytics.logEvent(AnalyticsEvents.onboardingCompleted);
    } catch (error, stackTrace) {
      await _recordFailure(
        logger: logger,
        crashReporter: crashReporter,
        message: 'Failed to record onboarding completion analytics.',
        error: error,
        stackTrace: stackTrace,
        reason: 'onboarding_analytics_failed',
      );
    }
  }

  Future<void> reset() async {
    final storage = ref.read(keyValueStorageProvider);
    final logger = ref.read(appLoggerProvider);
    final crashReporter = ref.read(crashReporterProvider);
    state = false;

    try {
      await storage.write(StorageKeys.onboardingCompleted, false);
    } catch (error, stackTrace) {
      await _recordFailure(
        logger: logger,
        crashReporter: crashReporter,
        message: 'Failed to persist the onboarding reset.',
        error: error,
        stackTrace: stackTrace,
        reason: 'onboarding_persistence_failed',
      );
    }
  }

  Future<void> _recordFailure({
    required AppLogger logger,
    required CrashReporter crashReporter,
    required String message,
    required Object error,
    required StackTrace stackTrace,
    required String reason,
  }) async {
    logger.error(message, error: error, stackTrace: stackTrace);

    try {
      await crashReporter.recordError(
        error,
        stackTrace,
        fatal: false,
        reason: reason,
      );
    } catch (reportingError, reportingStackTrace) {
      logger.error(
        'Failed to record a nonfatal onboarding controller error.',
        error: reportingError,
        stackTrace: reportingStackTrace,
      );
    }
  }
}
