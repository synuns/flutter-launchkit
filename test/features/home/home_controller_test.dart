import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:launchkit/app/config/app_config.dart';
import 'package:launchkit/app/providers.dart';
import 'package:launchkit/core/ads/ad_models.dart';
import 'package:launchkit/core/ads/ad_providers.dart';
import 'package:launchkit/core/ads/ad_service.dart';
import 'package:launchkit/core/ads/fake_ad_service.dart';
import 'package:launchkit/core/ads/no_op_ad_service.dart';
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
import 'package:launchkit/features/home/home_controller.dart';
import 'package:launchkit/features/home/home_state.dart';
import 'package:launchkit/features/premium/premium_controller.dart';

void main() {
  final now = DateTime.utc(2026, 7, 10, 12);

  test('ad service provider defaults to the disabled no-op service', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final ads = container.read(adServiceProvider);

    expect(ads, isA<NoOpAdService>());
    expect(ads.isEnabled, isFalse);
  });

  group('HomeController', () {
    test('restores the completion count from startup settings', () {
      final container = _createContainer(
        startupSettings: const StartupSettings(completionCount: 7),
        now: now,
      );
      addTearDown(container.dispose);

      expect(
        container.read(homeControllerProvider),
        const HomeState(completedCount: 7),
      );
    });

    test('persists and logs each completed action with its count', () async {
      final storage = FakeKeyValueStorage();
      final analytics = FakeAnalyticsService();
      final container = _createContainer(
        storage: storage,
        analytics: analytics,
        now: now,
      );
      addTearDown(container.dispose);

      await container.read(homeControllerProvider.notifier).completeAction();

      expect(
        container.read(homeControllerProvider),
        const HomeState(completedCount: 1),
      );
      expect(await storage.read(StorageKeys.completionCount), 1);
      expect(storage.writeHistory, hasLength(1));
      expect(analytics.events, hasLength(1));
      expect(
        analytics.events.single.name,
        AnalyticsEvents.exampleActionCompleted,
      );
      expect(analytics.events.single.parameters, <String, Object>{
        AnalyticsParameters.completionCount: 1,
      });
    });

    test('ignores another completion while persistence is in flight', () async {
      final storage = _BlockingCompletionStorage();
      final analytics = FakeAnalyticsService();
      final container = _createContainer(
        storage: storage,
        analytics: analytics,
        now: now,
      );
      addTearDown(container.dispose);
      final controller = container.read(homeControllerProvider.notifier);

      final first = controller.completeAction();
      await storage.writeStarted.future;
      final second = controller.completeAction();

      expect(
        container.read(homeControllerProvider),
        const HomeState(completedCount: 1, isBusy: true),
      );

      storage.releaseWrite();
      await Future.wait(<Future<void>>[first, second]);

      expect(await storage.read(StorageKeys.completionCount), 1);
      expect(analytics.events, hasLength(1));
    });

    test('never shows an interstitial on the first completion', () async {
      final ads = FakeAdService();
      await ads.preloadInterstitial();
      final container = _createContainer(ads: ads, now: now);
      addTearDown(container.dispose);
      addTearDown(ads.dispose);

      await container.read(homeControllerProvider.notifier).completeAction();
      await pumpEventQueue();

      expect(ads.interstitialShowCount, 0);
      expect(ads.interstitialLoadCount, 1);
    });

    test('does not show before the configured every-N interval', () async {
      final ads = FakeAdService();
      await ads.preloadInterstitial();
      final storage = FakeKeyValueStorage();
      final container = _createContainer(
        startupSettings: const StartupSettings(completionCount: 1),
        storage: storage,
        ads: ads,
        config: AppConfig.development(interstitialInterval: 3),
        now: now,
      );
      addTearDown(container.dispose);
      addTearDown(ads.dispose);

      await container.read(homeControllerProvider.notifier).completeAction();
      await pumpEventQueue();

      expect(ads.interstitialShowCount, 0);
      expect(await storage.read(StorageKeys.lastInterstitialAt), isNull);
    });

    test('shows on every-N and preloads the next ad', () async {
      final ads = FakeAdService();
      await ads.preloadInterstitial();
      final storage = FakeKeyValueStorage();
      final container = _createContainer(
        startupSettings: const StartupSettings(completionCount: 2),
        storage: storage,
        ads: ads,
        config: AppConfig.development(interstitialInterval: 3),
        now: now,
      );
      addTearDown(container.dispose);
      addTearDown(ads.dispose);

      await container.read(homeControllerProvider.notifier).completeAction();
      await pumpEventQueue();

      expect(ads.interstitialShowCount, 1);
      expect(await storage.read(StorageKeys.lastInterstitialAt), now);
      expect(ads.interstitialLoadCount, 2);
    });

    test('suppresses an otherwise eligible ad during cooldown', () async {
      final lastShownAt = now.subtract(const Duration(minutes: 2));
      final ads = FakeAdService();
      await ads.preloadInterstitial();
      final storage = FakeKeyValueStorage(
        initialValues: <String, Object?>{
          StorageKeys.lastInterstitialAt.name: lastShownAt.toIso8601String(),
        },
      );
      final container = _createContainer(
        startupSettings: StartupSettings(
          completionCount: 2,
          lastInterstitialAt: lastShownAt,
        ),
        storage: storage,
        ads: ads,
        config: AppConfig.development(
          interstitialInterval: 3,
          interstitialCooldown: const Duration(minutes: 5),
        ),
        now: now,
      );
      addTearDown(container.dispose);
      addTearDown(ads.dispose);

      await container.read(homeControllerProvider.notifier).completeAction();
      await pumpEventQueue();

      expect(ads.interstitialShowCount, 0);
      expect(await storage.read(StorageKeys.lastInterstitialAt), lastShownAt);
    });

    test('preloads without showing when an eligible ad is not ready', () async {
      final ads = FakeAdService();
      final container = _createContainer(
        startupSettings: const StartupSettings(completionCount: 2),
        ads: ads,
        config: AppConfig.development(interstitialInterval: 3),
        now: now,
      );
      addTearDown(container.dispose);
      addTearDown(ads.dispose);

      await container.read(homeControllerProvider.notifier).completeAction();
      await pumpEventQueue();

      expect(ads.interstitialShowCount, 0);
      expect(ads.interstitialLoadCount, 1);
      expect(ads.isInterstitialReady, isTrue);
    });

    for (final result in <AdShowResult>[
      AdShowResult.notReady,
      AdShowResult.disabled,
    ]) {
      test(
        'does not timestamp a post-readiness ${result.name} result and reloads',
        () async {
          final ads = _ControlledAdService();
          final storage = FakeKeyValueStorage();
          final container = _createContainer(
            startupSettings: const StartupSettings(completionCount: 2),
            storage: storage,
            ads: ads,
            config: AppConfig.development(interstitialInterval: 3),
            now: now,
          );
          addTearDown(container.dispose);

          final completion = container
              .read(homeControllerProvider.notifier)
              .completeAction();
          await ads.showStarted.future;

          await completion.timeout(const Duration(seconds: 1));
          expect(await storage.read(StorageKeys.lastInterstitialAt), isNull);
          expect(ads.preloadCount, 0);

          ads.finishShow(result);
          await pumpEventQueue();

          expect(await storage.read(StorageKeys.lastInterstitialAt), isNull);
          expect(ads.preloadCount, 1);
        },
      );
    }

    test('does not save a timestamp after show failure and reloads', () async {
      final ads = FakeAdService();
      await ads.preloadInterstitial();
      ads.queueInterstitialShowFailure();
      final storage = FakeKeyValueStorage();
      final container = _createContainer(
        startupSettings: const StartupSettings(completionCount: 2),
        storage: storage,
        ads: ads,
        config: AppConfig.development(interstitialInterval: 3),
        now: now,
      );
      addTearDown(container.dispose);
      addTearDown(ads.dispose);

      await container.read(homeControllerProvider.notifier).completeAction();
      await pumpEventQueue();

      expect(ads.interstitialShowFailureCount, 1);
      expect(await storage.read(StorageKeys.lastInterstitialAt), isNull);
      expect(ads.interstitialLoadCount, 2);
      expect(ads.isInterstitialReady, isTrue);
    });

    test('suppresses ads for effective premium users', () async {
      final ads = FakeAdService();
      await ads.preloadInterstitial();
      final container = _createContainer(
        startupSettings: const StartupSettings(completionCount: 2),
        ads: ads,
        config: AppConfig.development(interstitialInterval: 3),
        isPremium: true,
        now: now,
      );
      addTearDown(container.dispose);
      addTearDown(ads.dispose);

      await container.read(homeControllerProvider.notifier).completeAction();
      await pumpEventQueue();

      expect(ads.interstitialShowCount, 0);
      expect(ads.interstitialLoadCount, 1);
    });

    test(
      'does not await ad presentation and timestamps when actually shown',
      () async {
        var clockValue = now;
        final ads = _ControlledAdService();
        final storage = FakeKeyValueStorage();
        final container = _createContainer(
          startupSettings: const StartupSettings(completionCount: 2),
          storage: storage,
          ads: ads,
          config: AppConfig.development(interstitialInterval: 3),
          clock: () => clockValue,
        );
        addTearDown(container.dispose);

        var commandCompleted = false;
        await container
            .read(homeControllerProvider.notifier)
            .completeAction()
            .whenComplete(() => commandCompleted = true);
        await ads.showStarted.future;

        expect(commandCompleted, isTrue);
        expect(await storage.read(StorageKeys.lastInterstitialAt), isNull);

        clockValue = now.add(const Duration(seconds: 45));
        ads.finishShow(AdShowResult.shown);
        await pumpEventQueue();

        expect(await storage.read(StorageKeys.lastInterstitialAt), clockValue);
        expect(ads.preloadCount, 1);
      },
    );

    test('contains thrown ad failures and still preloads', () async {
      final ads = _ThrowingAdService();
      final container = _createContainer(
        startupSettings: const StartupSettings(completionCount: 2),
        ads: ads,
        config: AppConfig.development(interstitialInterval: 3),
        now: now,
      );
      addTearDown(container.dispose);

      await expectLater(
        container.read(homeControllerProvider.notifier).completeAction(),
        completes,
      );
      await pumpEventQueue();

      expect(ads.showCount, 1);
      expect(ads.preloadCount, 1);
      expect(container.read(homeControllerProvider).completedCount, 3);
    });

    test('keeps the session completion and exposes save failure', () async {
      final failure = StateError('preferences unavailable');
      final analytics = FakeAnalyticsService();
      final logger = _RecordingLogger();
      final crashReporter = FakeCrashReporter();
      final container = _createContainer(
        storage: _FailingCompletionStorage(failure),
        analytics: analytics,
        logger: logger,
        crashReporter: crashReporter,
        now: now,
      );
      addTearDown(container.dispose);

      await container.read(homeControllerProvider.notifier).completeAction();

      expect(
        container.read(homeControllerProvider),
        const HomeState(completedCount: 1, error: HomeActionError.persistence),
      );
      expect(analytics.events, hasLength(1));
      expect(logger.errors, contains(failure));
      expect(crashReporter.errorRecords, hasLength(1));
      expect(
        crashReporter.errorRecords.single.reason,
        'home_completion_persistence_failed',
      );
    });
  });
}

ProviderContainer _createContainer({
  StartupSettings startupSettings = StartupSettings.defaults,
  KeyValueStorage? storage,
  AnalyticsService? analytics,
  AdService? ads,
  AppConfig? config,
  AppLogger? logger,
  FakeCrashReporter? crashReporter,
  bool isPremium = false,
  DateTime? now,
  HomeClock? clock,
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
      adServiceProvider.overrideWithValue(ads ?? FakeAdService(enabled: false)),
      appConfigProvider.overrideWithValue(config ?? AppConfig.development()),
      effectivePremiumProvider.overrideWithValue(isPremium),
      appLoggerProvider.overrideWithValue(logger ?? _RecordingLogger()),
      crashReporterProvider.overrideWithValue(
        crashReporter ?? FakeCrashReporter(),
      ),
      homeClockProvider.overrideWithValue(
        clock ?? () => now ?? DateTime.utc(2026, 7, 10),
      ),
    ],
  );
}

final class _BlockingCompletionStorage extends MemoryKeyValueStorage {
  final Completer<void> writeStarted = Completer<void>();
  final Completer<void> _writeRelease = Completer<void>();

  void releaseWrite() => _writeRelease.complete();

  @override
  Future<void> write<T>(StorageKey<T> key, T value) async {
    if (key.name == StorageKeys.completionCount.name) {
      if (!writeStarted.isCompleted) {
        writeStarted.complete();
      }
      await _writeRelease.future;
    }
    await super.write(key, value);
  }
}

final class _FailingCompletionStorage extends MemoryKeyValueStorage {
  _FailingCompletionStorage(this.failure);

  final Object failure;

  @override
  Future<void> write<T>(StorageKey<T> key, T value) async {
    if (key.name == StorageKeys.completionCount.name) {
      throw failure;
    }
    await super.write(key, value);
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

final class _ControlledAdService implements AdService {
  final Completer<void> showStarted = Completer<void>();
  final Completer<AdShowResult> _showResult = Completer<AdShowResult>();
  int preloadCount = 0;

  void finishShow(AdShowResult result) => _showResult.complete(result);

  @override
  bool get isEnabled => true;

  @override
  bool get isInterstitialReady => true;

  @override
  bool get isRewardedReady => false;

  @override
  Future<void> initialize() async {}

  @override
  BannerAdHandle? createBannerHandle({required String placement}) => null;

  @override
  Future<void> preloadInterstitial() async {
    preloadCount += 1;
  }

  @override
  Future<void> preloadRewarded() async {}

  @override
  Future<AdShowResult> showInterstitial({required String placement}) {
    if (!showStarted.isCompleted) {
      showStarted.complete();
    }
    return _showResult.future;
  }

  @override
  Future<AdShowResult> showRewarded({
    required String placement,
    required RewardEarnedCallback onReward,
  }) async => AdShowResult.disabled;

  @override
  Future<void> dispose() async {}
}

final class _ThrowingAdService implements AdService {
  int showCount = 0;
  int preloadCount = 0;

  @override
  bool get isEnabled => true;

  @override
  bool get isInterstitialReady => true;

  @override
  bool get isRewardedReady => false;

  @override
  Future<void> initialize() async {}

  @override
  BannerAdHandle? createBannerHandle({required String placement}) => null;

  @override
  Future<void> preloadInterstitial() async {
    preloadCount += 1;
  }

  @override
  Future<void> preloadRewarded() async {}

  @override
  Future<AdShowResult> showInterstitial({required String placement}) async {
    showCount += 1;
    throw StateError('ad SDK failed');
  }

  @override
  Future<AdShowResult> showRewarded({
    required String placement,
    required RewardEarnedCallback onReward,
  }) async => AdShowResult.disabled;

  @override
  Future<void> dispose() async {}
}
