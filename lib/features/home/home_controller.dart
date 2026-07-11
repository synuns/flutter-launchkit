import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:launchkit/app/providers.dart';
import 'package:launchkit/core/ads/ad_display_policy.dart';
import 'package:launchkit/core/ads/ad_models.dart';
import 'package:launchkit/core/ads/ad_providers.dart';
import 'package:launchkit/core/ads/ad_service.dart';
import 'package:launchkit/core/analytics/analytics_events.dart';
import 'package:launchkit/core/crash_reporting/crash_reporter.dart';
import 'package:launchkit/core/logging/app_logger.dart';
import 'package:launchkit/core/storage/key_value_storage.dart';
import 'package:launchkit/core/storage/storage_keys.dart';
import 'package:launchkit/features/home/home_state.dart';
import 'package:launchkit/features/premium/premium_controller.dart';

typedef HomeClock = DateTime Function();

final Provider<HomeClock> homeClockProvider = Provider<HomeClock>(
  (Ref ref) => DateTime.now,
);

final NotifierProvider<HomeController, HomeState> homeControllerProvider =
    NotifierProvider<HomeController, HomeState>(HomeController.new);

final class HomeController extends Notifier<HomeState> {
  static const String interstitialPlacement = 'home_completion';

  DateTime? _lastInterstitialAt;
  Future<void>? _completionCommand;

  @override
  HomeState build() {
    final startupSettings = ref.watch(startupSettingsProvider);
    _lastInterstitialAt = startupSettings.lastInterstitialAt;
    return HomeState(
      completedCount: startupSettings.completionCount < 0
          ? 0
          : startupSettings.completionCount,
    );
  }

  Future<void> completeAction() {
    final activeCommand = _completionCommand;
    if (activeCommand != null) {
      return activeCommand;
    }

    final command = _completeAction();
    _completionCommand = command;
    return command;
  }

  Future<void> _completeAction() async {
    final storage = ref.read(keyValueStorageProvider);
    final analytics = ref.read(analyticsServiceProvider);
    final ads = ref.read(adServiceProvider);
    final config = ref.read(appConfigProvider);
    final isPremium = ref.read(effectivePremiumProvider);
    final clock = ref.read(homeClockProvider);
    final logger = ref.read(appLoggerProvider);
    final crashReporter = ref.read(crashReporterProvider);
    final completedCount = state.completedCount + 1;

    state = state.copyWith(
      completedCount: completedCount,
      isBusy: true,
      clearError: true,
    );

    try {
      try {
        await storage.write(StorageKeys.completionCount, completedCount);
      } catch (error, stackTrace) {
        state = state.copyWith(error: HomeActionError.persistence);
        await _recordFailure(
          logger: logger,
          crashReporter: crashReporter,
          message: 'Failed to persist the home completion count.',
          error: error,
          stackTrace: stackTrace,
          reason: 'home_completion_persistence_failed',
        );
      }

      try {
        await analytics.logEvent(
          AnalyticsEvents.exampleActionCompleted,
          parameters: <String, Object>{
            AnalyticsParameters.completionCount: completedCount,
          },
        );
      } catch (error, stackTrace) {
        await _recordFailure(
          logger: logger,
          crashReporter: crashReporter,
          message: 'Failed to record home completion analytics.',
          error: error,
          stackTrace: stackTrace,
          reason: 'home_completion_analytics_failed',
        );
      }
    } finally {
      state = state.copyWith(isBusy: false);
      _completionCommand = null;
    }

    _requestInterstitialIfEligible(
      storage: storage,
      ads: ads,
      isPremium: isPremium,
      completedCount: completedCount,
      now: clock(),
      interval: config.interstitialInterval,
      cooldown: config.interstitialCooldown,
      clock: clock,
      logger: logger,
      crashReporter: crashReporter,
    );
  }

  void _requestInterstitialIfEligible({
    required KeyValueStorage storage,
    required AdService ads,
    required bool isPremium,
    required int completedCount,
    required DateTime now,
    required int interval,
    required Duration cooldown,
    required HomeClock clock,
    required AppLogger logger,
    required CrashReporter crashReporter,
  }) {
    final AdDisplayDecision decision;
    try {
      decision = AdDisplayPolicy.evaluate(
        isPremium: isPremium,
        completedCount: completedCount,
        lastShownAt: _lastInterstitialAt,
        now: now,
        interval: interval,
        cooldown: cooldown,
        isReady: ads.isInterstitialReady,
      );
    } catch (error, stackTrace) {
      unawaited(
        _recordFailure(
          logger: logger,
          crashReporter: crashReporter,
          message: 'Failed to evaluate home interstitial readiness.',
          error: error,
          stackTrace: stackTrace,
          reason: 'home_interstitial_readiness_failed',
        ),
      );
      return;
    }

    if (decision.shouldShow) {
      unawaited(
        _showAndReloadInterstitial(
          storage: storage,
          ads: ads,
          clock: clock,
          logger: logger,
          crashReporter: crashReporter,
        ),
      );
      return;
    }

    if (decision.reason == AdDisplayReason.notReady) {
      unawaited(
        _preloadInterstitial(
          ads: ads,
          logger: logger,
          crashReporter: crashReporter,
        ),
      );
    }
  }

  Future<void> _showAndReloadInterstitial({
    required KeyValueStorage storage,
    required AdService ads,
    required HomeClock clock,
    required AppLogger logger,
    required CrashReporter crashReporter,
  }) async {
    try {
      final result = await ads.showInterstitial(
        placement: interstitialPlacement,
      );
      if (result == AdShowResult.shown) {
        final shownAt = clock();
        _lastInterstitialAt = shownAt;
        try {
          await storage.write(StorageKeys.lastInterstitialAt, shownAt);
        } catch (error, stackTrace) {
          await _recordFailure(
            logger: logger,
            crashReporter: crashReporter,
            message: 'Failed to persist the home interstitial timestamp.',
            error: error,
            stackTrace: stackTrace,
            reason: 'home_interstitial_timestamp_persistence_failed',
          );
        }
      } else if (result == AdShowResult.failed) {
        logger.warning('The home interstitial could not be shown.');
      }
    } catch (error, stackTrace) {
      await _recordFailure(
        logger: logger,
        crashReporter: crashReporter,
        message: 'The home interstitial request failed.',
        error: error,
        stackTrace: stackTrace,
        reason: 'home_interstitial_show_failed',
      );
    } finally {
      await _preloadInterstitial(
        ads: ads,
        logger: logger,
        crashReporter: crashReporter,
      );
    }
  }

  Future<void> _preloadInterstitial({
    required AdService ads,
    required AppLogger logger,
    required CrashReporter crashReporter,
  }) async {
    try {
      await ads.preloadInterstitial();
    } catch (error, stackTrace) {
      await _recordFailure(
        logger: logger,
        crashReporter: crashReporter,
        message: 'The next home interstitial could not be preloaded.',
        error: error,
        stackTrace: stackTrace,
        reason: 'home_interstitial_preload_failed',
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
        'Failed to record a nonfatal home controller error.',
        error: reportingError,
        stackTrace: reportingStackTrace,
      );
    }
  }
}
