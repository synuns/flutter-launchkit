import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:launchkit/app/bootstrap.dart';
import 'package:launchkit/app/config/app_config.dart';
import 'package:launchkit/app/providers.dart';
import 'package:launchkit/core/ads/ad_models.dart';
import 'package:launchkit/core/ads/ad_providers.dart';
import 'package:launchkit/core/ads/ad_service.dart';
import 'package:launchkit/core/ads/fake_ad_service.dart';
import 'package:launchkit/core/ads/google_mobile_ads_service.dart';
import 'package:launchkit/core/ads/no_op_ad_service.dart';
import 'package:launchkit/core/analytics/analytics_events.dart';
import 'package:launchkit/core/analytics/fake_analytics_service.dart';
import 'package:launchkit/core/analytics/no_op_analytics_service.dart';
import 'package:launchkit/core/crash_reporting/fake_crash_reporter.dart';
import 'package:launchkit/core/crash_reporting/no_op_crash_reporter.dart';
import 'package:launchkit/core/logging/app_logger.dart';
import 'package:launchkit/core/logging/console_app_logger.dart';
import 'package:launchkit/core/logging/no_op_app_logger.dart';
import 'package:launchkit/core/platform/app_info.dart';
import 'package:launchkit/core/storage/key_value_storage.dart';
import 'package:launchkit/core/storage/memory_key_value_storage.dart';
import 'package:launchkit/core/storage/startup_settings.dart';
import 'package:launchkit/core/storage/storage_keys.dart';

void main() {
  group('BootstrapStepRunner', () {
    test(
      'returns typed values and records successful steps in order',
      () async {
        final calls = <String>[];
        final runner = BootstrapStepRunner();

        final storage = await runner.initialize<KeyValueStorage>(
          name: BootstrapSteps.storage,
          initializer: () async {
            calls.add(BootstrapSteps.storage);
            return MemoryKeyValueStorage();
          },
          fallback: MemoryKeyValueStorage.new,
        );
        final metadata = await runner.initialize<String>(
          name: 'app_metadata',
          initializer: () async {
            calls.add('app_metadata');
            return '1.0.0+1';
          },
          fallback: () => 'unknown',
        );

        expect(storage, isA<MemoryKeyValueStorage>());
        expect(metadata, '1.0.0+1');
        expect(calls, <String>[BootstrapSteps.storage, 'app_metadata']);
        expect(
          runner.diagnostics.map(
            (BootstrapStepDiagnostic record) => record.name,
          ),
          <String>[BootstrapSteps.storage, 'app_metadata'],
        );
        expect(
          runner.diagnostics.map(
            (BootstrapStepDiagnostic record) => record.outcome,
          ),
          everyElement(BootstrapStepOutcome.succeeded),
        );
        expect(runner.degradations, isEmpty);
        expect(
          () => runner.diagnostics.add(runner.diagnostics.first),
          throwsUnsupportedError,
        );
      },
    );

    test(
      'disabled optional step skips initializer and uses fallback',
      () async {
        var initializerCalled = false;
        final runner = BootstrapStepRunner();

        final value = await runner.initialize<String>(
          name: 'optional_integration',
          enabled: false,
          initializer: () async {
            initializerCalled = true;
            return 'real';
          },
          fallback: () => 'no-op',
        );

        expect(value, 'no-op');
        expect(initializerCalled, isFalse);
        expect(
          runner.diagnostics.single.outcome,
          BootstrapStepOutcome.disabled,
        );
        expect(runner.degradations, isEmpty);
      },
    );

    test(
      'Firebase failure selects no-op analytics and crash reporting',
      () async {
        final firebaseFailure = StateError('missing native Firebase config');
        var analyticsFactoryCalled = false;
        var crashFactoryCalled = false;
        final runner = BootstrapStepRunner();

        final firebaseInitialized = await initializeFirebaseStep(
          runner: runner,
          enabled: true,
          initializer: (_) async => throw firebaseFailure,
        );
        final analytics = await initializeAnalyticsStep(
          runner: runner,
          enabled: true,
          firebaseInitialized: firebaseInitialized,
          factory: () {
            analyticsFactoryCalled = true;
            return FakeAnalyticsService();
          },
        );
        final crashReporter = await initializeCrashReportingStep(
          runner: runner,
          enabled: true,
          firebaseInitialized: firebaseInitialized,
          factory: () {
            crashFactoryCalled = true;
            return FakeCrashReporter();
          },
        );

        expect(firebaseInitialized, isFalse);
        expect(analytics, isA<NoOpAnalyticsService>());
        expect(crashReporter, isA<NoOpCrashReporter>());
        expect(analyticsFactoryCalled, isFalse);
        expect(crashFactoryCalled, isFalse);
        expect(
          runner.diagnostics.map(
            (BootstrapStepDiagnostic record) => record.outcome,
          ),
          <BootstrapStepOutcome>[
            BootstrapStepOutcome.degraded,
            BootstrapStepOutcome.disabled,
            BootstrapStepOutcome.disabled,
          ],
        );
        expect(runner.degradations.single.error, same(firebaseFailure));
      },
    );

    test(
      'storage failure selects memory storage and preserves diagnostics',
      () async {
        final logger = _RecordingLogger();
        final runner = BootstrapStepRunner(logger: logger);
        final failure = StateError('preferences unavailable');
        final originalStack = StackTrace.current;

        final storage = await runner.initialize<KeyValueStorage>(
          name: BootstrapSteps.storage,
          initializer: () async {
            Error.throwWithStackTrace(failure, originalStack);
          },
          fallback: MemoryKeyValueStorage.new,
        );

        expect(storage, isA<MemoryKeyValueStorage>());
        expect(runner.degradations, hasLength(1));
        expect(runner.degradations.single.error, same(failure));
        expect(runner.degradations.single.stackTrace, same(originalStack));
        expect(logger.warningErrors.single, same(failure));
        expect(logger.warningStacks.single, same(originalStack));
      },
    );

    test(
      'a later integration failure does not prevent subsequent steps',
      () async {
        final calls = <String>[];
        final runner = BootstrapStepRunner();

        final billing = await runner.initialize<String>(
          name: 'billing',
          initializer: () async {
            calls.add('billing');
            throw StateError('store unavailable');
          },
          fallback: () => 'no-op billing',
        );
        final ads = await runner.initialize<String>(
          name: 'ads',
          initializer: () async {
            calls.add('ads');
            return 'real ads';
          },
          fallback: () => 'no-op ads',
        );

        expect(billing, 'no-op billing');
        expect(ads, 'real ads');
        expect(calls, <String>['billing', 'ads']);
        expect(
          runner.diagnostics.map(
            (BootstrapStepDiagnostic record) => record.outcome,
          ),
          <BootstrapStepOutcome>[
            BootstrapStepOutcome.degraded,
            BootstrapStepOutcome.succeeded,
          ],
        );
      },
    );

    test(
      'successful observability steps initialize and activate services',
      () async {
        final calls = <String>[];
        final analytics = FakeAnalyticsService();
        final crashReporter = FakeCrashReporter();
        final activeCrashReporter = ActiveCrashReporter();
        final runner = BootstrapStepRunner();

        final firebaseInitialized = await initializeFirebaseStep(
          runner: runner,
          enabled: true,
          initializer: (_) async {
            calls.add(BootstrapSteps.firebase);
          },
        );
        final selectedAnalytics = await initializeAnalyticsStep(
          runner: runner,
          enabled: true,
          firebaseInitialized: firebaseInitialized,
          factory: () {
            calls.add(BootstrapSteps.analytics);
            return analytics;
          },
        );
        final selectedCrashReporter = await initializeCrashReportingStep(
          runner: runner,
          enabled: true,
          firebaseInitialized: firebaseInitialized,
          activeReporter: activeCrashReporter,
          factory: () {
            calls.add(BootstrapSteps.crashReporting);
            return crashReporter;
          },
        );

        expect(calls, <String>[
          BootstrapSteps.firebase,
          BootstrapSteps.analytics,
          BootstrapSteps.crashReporting,
        ]);
        expect(selectedAnalytics, same(analytics));
        expect(selectedCrashReporter, same(crashReporter));
        expect(analytics.initializationCount, 1);
        expect(crashReporter.initializationCount, 1);
        expect(activeCrashReporter.current, same(crashReporter));
        expect(runner.degradations, isEmpty);
      },
    );
  });

  group('GlobalErrorHandlerInstaller', () {
    test(
      'uses the active reporter for Flutter, platform, and zoned errors',
      () async {
        final originalFlutterHandler = FlutterError.onError;
        final originalPlatformHandler = PlatformDispatcher.instance.onError;
        FlutterError.onError = (_) {};
        PlatformDispatcher.instance.onError = null;
        final activeReporter = ActiveCrashReporter();
        final installer = GlobalErrorHandlerInstaller(activeReporter);
        expect(activeReporter.current, isA<NoOpCrashReporter>());
        installer.install();
        addTearDown(() {
          installer.restore();
          FlutterError.onError = originalFlutterHandler;
          PlatformDispatcher.instance.onError = originalPlatformHandler;
        });

        FlutterError.onError!(
          FlutterErrorDetails(exception: StateError('before activation')),
        );

        final reporter = FakeCrashReporter();
        activeReporter.activate(reporter);
        final flutterDetails = FlutterErrorDetails(
          exception: StateError('flutter failure'),
          stack: StackTrace.current,
        );
        final platformError = StateError('platform failure');
        final platformStack = StackTrace.current;
        final zonedError = StateError('zoned failure');
        final zonedStack = StackTrace.current;

        FlutterError.onError!(flutterDetails);
        final handled = PlatformDispatcher.instance.onError!(
          platformError,
          platformStack,
        );
        installer.handleZonedError(zonedError, zonedStack);
        await Future<void>.delayed(Duration.zero);

        expect(handled, isTrue);
        expect(
          reporter.flutterErrorRecords.single.details,
          same(flutterDetails),
        );
        expect(reporter.flutterErrorRecords.single.fatal, isTrue);
        expect(reporter.errorRecords, hasLength(2));
        expect(reporter.errorRecords.first.error, same(platformError));
        expect(reporter.errorRecords.first.stackTrace, same(platformStack));
        expect(reporter.errorRecords.first.fatal, isTrue);
        expect(
          reporter.errorRecords.first.reason,
          BootstrapErrorReasons.uncaughtPlatformError,
        );
        expect(reporter.errorRecords.last.error, same(zonedError));
        expect(reporter.errorRecords.last.stackTrace, same(zonedStack));
        expect(reporter.errorRecords.last.fatal, isTrue);
        expect(
          reporter.errorRecords.last.reason,
          BootstrapErrorReasons.uncaughtZonedError,
        );
      },
    );

    test('restore reinstates the handlers present before installation', () {
      final previousFlutterHandler = FlutterError.onError;
      final previousPlatformHandler = PlatformDispatcher.instance.onError;
      final installer = GlobalErrorHandlerInstaller(ActiveCrashReporter());

      installer.install();
      installer.restore();

      expect(FlutterError.onError, same(previousFlutterHandler));
      expect(
        PlatformDispatcher.instance.onError,
        same(previousPlatformHandler),
      );
    });

    test(
      'forwards each Flutter failure to the captured prior handler',
      () async {
        final originalHandler = FlutterError.onError;
        final forwarded = <FlutterErrorDetails>[];
        FlutterError.onError = forwarded.add;
        final installer = GlobalErrorHandlerInstaller(ActiveCrashReporter());
        installer.install();

        try {
          final details = FlutterErrorDetails(
            exception: StateError('visible Flutter failure'),
            stack: StackTrace.current,
          );

          FlutterError.onError!(details);
          await Future<void>.delayed(Duration.zero);

          expect(forwarded, <FlutterErrorDetails>[details]);
        } finally {
          installer.restore();
          FlutterError.onError = originalHandler;
        }
      },
    );

    test(
      'forwards the captured platform handler and marks error handled',
      () async {
        final originalHandler = PlatformDispatcher.instance.onError;
        var priorCallCount = 0;
        PlatformDispatcher.instance.onError = (Object _, StackTrace _) {
          priorCallCount += 1;
          return false;
        };
        final installer = GlobalErrorHandlerInstaller(ActiveCrashReporter());
        installer.install();

        try {
          final result = PlatformDispatcher.instance.onError!(
            StateError('visible platform failure'),
            StackTrace.current,
          );
          await Future<void>.delayed(Duration.zero);

          expect(result, isTrue);
          expect(priorCallCount, 1);
        } finally {
          installer.restore();
          PlatformDispatcher.instance.onError = originalHandler;
        }
      },
    );

    test('marks a reported platform error handled without a prior handler', () {
      final originalHandler = PlatformDispatcher.instance.onError;
      PlatformDispatcher.instance.onError = null;
      final installer = GlobalErrorHandlerInstaller(ActiveCrashReporter());
      installer.install();

      try {
        final result = PlatformDispatcher.instance.onError!(
          StateError('default-visible platform failure'),
          StackTrace.current,
        );

        expect(result, isTrue);
      } finally {
        installer.restore();
        PlatformDispatcher.instance.onError = originalHandler;
      }
    });

    test('contains failures thrown by a captured platform handler', () {
      final originalHandler = PlatformDispatcher.instance.onError;
      PlatformDispatcher.instance.onError = (Object _, StackTrace _) {
        throw StateError('prior handler failure');
      };
      final logger = _RecordingLogger();
      final installer = GlobalErrorHandlerInstaller(
        ActiveCrashReporter(),
        logger: logger,
      );
      installer.install();

      try {
        final result = PlatformDispatcher.instance.onError!(
          StateError('reported platform failure'),
          StackTrace.current,
        );

        expect(result, isTrue);
        expect(logger.errorMessages, <String>[
          'The previous platform error handler failed.',
        ]);
        expect(logger.errorErrors.single, isA<StateError>());
        expect(logger.errorStacks.single, isNotNull);
      } finally {
        installer.restore();
        PlatformDispatcher.instance.onError = originalHandler;
      }
    });

    test('logs zoned failures when the active reporter is a no-op', () async {
      final logger = _RecordingLogger();
      final installer = GlobalErrorHandlerInstaller(
        ActiveCrashReporter(),
        logger: logger,
      );
      final error = StateError('visible zoned failure');
      final stackTrace = StackTrace.current;

      installer.handleZonedError(error, stackTrace);
      await Future<void>.delayed(Duration.zero);

      expect(logger.errorMessages, <String>['Uncaught zoned error.']);
      expect(logger.errorErrors, <Object?>[error]);
      expect(logger.errorStacks, <StackTrace?>[stackTrace]);
    });
  });

  test('service providers have safe defaults before bootstrap overrides', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    expect(container.read(appLoggerProvider), isA<NoOpAppLogger>());
    expect(container.read(firebaseInitializedProvider), isFalse);
    expect(
      container.read(analyticsServiceProvider),
      isA<NoOpAnalyticsService>(),
    );
    expect(container.read(crashReporterProvider), isA<NoOpCrashReporter>());
    expect(
      container.read(keyValueStorageProvider),
      isA<MemoryKeyValueStorage>(),
    );
  });

  group('final bootstrap composition', () {
    test('forwards configured Firebase options to initialization', () async {
      const options = FirebaseOptions(
        apiKey: 'test-api-key',
        appId: '1:123:android:abc',
        messagingSenderId: '123',
        projectId: 'launchkit-test',
      );
      FirebaseOptions? receivedOptions;
      final result = await bootstrapApplication(
        config: AppConfig.development(
          firebaseEnabled: true,
          firebaseOptions: options,
        ),
        factories: BootstrapFactories(
          storage: MemoryKeyValueStorage.new,
          firebase: (received) async => receivedOptions = received,
          appInfo: () async => const AppInfo(
            appName: 'Development',
            packageName: 'com.example.launchkit.dev',
            version: '1.0.0',
            buildNumber: '1',
          ),
        ),
      );
      addTearDown(result.dispose);

      expect(receivedOptions, same(options));
      expect(result.firebaseInitialized, isTrue);
    });

    test(
      'initializes services, snapshot, overrides, and app-open event',
      () async {
        final config = AppConfig.development(
          firebaseEnabled: true,
          analyticsEnabled: true,
          crashReportingEnabled: true,
          adsEnabled: true,
        );
        final storage = MemoryKeyValueStorage(
          initialValues: <String, Object?>{
            StorageKeys.onboardingCompleted.name: true,
            StorageKeys.completionCount.name: 7,
          },
        );
        final analytics = FakeAnalyticsService();
        final crashReporter = FakeCrashReporter();
        final ads = FakeAdService();
        const appInfo = AppInfo(
          appName: 'Bootstrap Test',
          packageName: 'com.example.bootstrap',
          version: '2.3.4',
          buildNumber: '56',
        );
        var firebaseInitializationCount = 0;

        final result = await bootstrapApplication(
          config: config,
          factories: BootstrapFactories(
            storage: () async => storage,
            firebase: (_) async => firebaseInitializationCount += 1,
            analytics: () => analytics,
            crashReporter: () => crashReporter,
            appInfo: () async => appInfo,
            ads: (AppConfig _, _) => ads,
          ),
        );
        addTearDown(result.dispose);

        expect(result.logger, isA<ConsoleAppLogger>());
        expect(result.storage, same(storage));
        expect(result.startupSettings.onboardingCompleted, isTrue);
        expect(result.startupSettings.completionCount, 7);
        expect(result.firebaseInitialized, isTrue);
        expect(firebaseInitializationCount, 1);
        expect(result.analytics, same(analytics));
        expect(result.crashReporter, same(crashReporter));
        expect(result.ads, same(ads));
        expect(result.appInfo, appInfo);
        expect(analytics.initializationCount, 1);
        expect(crashReporter.initializationCount, 1);
        expect(ads.initializationCount, 1);
        expect(
          analytics.events.map((record) => record.name),
          contains(AnalyticsEvents.appOpened),
        );
        expect(result.degradations, isEmpty);

        final container = result.createProviderContainer();
        addTearDown(container.dispose);
        expect(container.read(appConfigProvider), same(config));
        expect(container.read(firebaseInitializedProvider), isTrue);
        expect(container.read(keyValueStorageProvider), same(storage));
        expect(
          container.read(startupSettingsProvider),
          same(result.startupSettings),
        );
        expect(container.read(analyticsServiceProvider), same(analytics));
        expect(container.read(crashReporterProvider), same(crashReporter));
        expect(container.read(adServiceProvider), same(ads));
        expect(await container.read(appInfoProvider.future), appInfo);
      },
    );

    test(
      'disabled integrations use no-ops without calling factories',
      () async {
        var firebaseCalled = false;
        var analyticsCalled = false;
        var crashCalled = false;
        var adsCalled = false;

        final result = await bootstrapApplication(
          config: AppConfig.production(),
          factories: BootstrapFactories(
            storage: MemoryKeyValueStorage.new,
            firebase: (_) async => firebaseCalled = true,
            analytics: () {
              analyticsCalled = true;
              return FakeAnalyticsService();
            },
            crashReporter: () {
              crashCalled = true;
              return FakeCrashReporter();
            },
            appInfo: () async => const AppInfo(
              appName: 'Production',
              packageName: 'com.example.launchkit',
              version: '1.0.0',
              buildNumber: '1',
            ),
            ads: (AppConfig _, _) {
              adsCalled = true;
              return FakeAdService();
            },
          ),
        );
        addTearDown(result.dispose);

        expect(result.logger, isA<NoOpAppLogger>());
        expect(result.firebaseInitialized, isFalse);
        expect(result.analytics, isA<NoOpAnalyticsService>());
        expect(result.crashReporter, isA<NoOpCrashReporter>());
        expect(result.ads, isA<NoOpAdService>());
        expect(firebaseCalled, isFalse);
        expect(analyticsCalled, isFalse);
        expect(crashCalled, isFalse);
        expect(adsCalled, isFalse);
        expect(
          result.diagnostics
              .where(
                (record) => <String>{
                  BootstrapSteps.firebase,
                  BootstrapSteps.analytics,
                  BootstrapSteps.crashReporting,
                  BootstrapSteps.ads,
                }.contains(record.name),
              )
              .map((record) => record.outcome),
          everyElement(BootstrapStepOutcome.disabled),
        );
      },
    );

    test(
      'independent failures degrade and subsequent steps still run',
      () async {
        var analyticsCalled = false;
        var crashCalled = false;
        var adsCalled = false;
        final storageFailure = StateError('preferences plugin unavailable');
        final metadataFailure = StateError('package info plugin unavailable');
        final firebaseFailure = StateError('Firebase config absent');

        final result = await bootstrapApplication(
          config: AppConfig.development(
            firebaseEnabled: true,
            analyticsEnabled: true,
            crashReportingEnabled: true,
            adsEnabled: true,
          ),
          factories: BootstrapFactories(
            storage: () async => throw storageFailure,
            firebase: (_) async => throw firebaseFailure,
            analytics: () {
              analyticsCalled = true;
              return FakeAnalyticsService();
            },
            crashReporter: () {
              crashCalled = true;
              return FakeCrashReporter();
            },
            appInfo: () async => throw metadataFailure,
            ads: (AppConfig _, _) {
              adsCalled = true;
              return const _FailingAdService();
            },
          ),
        );
        addTearDown(result.dispose);

        expect(result.storage, isA<MemoryKeyValueStorage>());
        expect(result.startupSettings, same(StartupSettings.defaults));
        expect(result.appInfo.appName, 'LaunchKit Dev');
        expect(result.appInfo.packageName, 'com.example.launchkit.dev');
        expect(result.firebaseInitialized, isFalse);
        expect(result.analytics, isA<NoOpAnalyticsService>());
        expect(result.crashReporter, isA<NoOpCrashReporter>());
        expect(result.ads, isA<NoOpAdService>());
        expect(analyticsCalled, isFalse);
        expect(crashCalled, isFalse);
        expect(adsCalled, isTrue);
        expect(
          result.degradations.map((record) => record.name),
          containsAll(<String>{
            BootstrapSteps.storage,
            BootstrapSteps.appInfo,
            BootstrapSteps.firebase,
            BootstrapSteps.ads,
          }),
        );
        expect(
          result.diagnostics.map((record) => record.name),
          contains(BootstrapSteps.crashReporting),
        );
      },
    );

    test(
      'real Google ads initialization failure degrades and disposes adapter',
      () async {
        final failure = StateError('native mobile ads unavailable');
        final backend = _ThrowingGoogleMobileAdsBackend(failure);
        late GoogleMobileAdsService attemptedService;

        final result = await bootstrapApplication(
          config: AppConfig.development(adsEnabled: true),
          factories: BootstrapFactories(
            storage: MemoryKeyValueStorage.new,
            appInfo: () async => const AppInfo(
              appName: 'Ads Bootstrap Test',
              packageName: 'com.example.ads.bootstrap',
              version: '1.0.0',
              buildNumber: '1',
            ),
            ads: (AppConfig config, analytics) {
              return attemptedService = GoogleMobileAdsService(
                config: config,
                analytics: analytics,
                backend: backend,
                targetPlatform: TargetPlatform.android,
              );
            },
          ),
        );
        addTearDown(result.dispose);

        final diagnostic = result.diagnostics.singleWhere(
          (record) => record.name == BootstrapSteps.ads,
        );
        expect(backend.initializationCount, 1);
        expect(diagnostic.outcome, BootstrapStepOutcome.degraded);
        expect(diagnostic.error, same(failure));
        expect(result.ads, isA<NoOpAdService>());
        expect(attemptedService.isEnabled, isFalse);
      },
    );

    testWidgets('root mounts the real router and releases runtime ads', (
      WidgetTester tester,
    ) async {
      final ads = FakeAdService();
      final result = await bootstrapApplication(
        config: AppConfig.development(adsEnabled: true),
        factories: BootstrapFactories(
          storage: MemoryKeyValueStorage.new,
          appInfo: () async => const AppInfo(
            appName: 'Root Test',
            packageName: 'com.example.root',
            version: '1.0.0',
            buildNumber: '1',
          ),
          ads: (AppConfig _, _) => ads,
        ),
      );

      await tester.pumpWidget(BootstrappedLaunchKitApp(result: result));
      await tester.pumpAndSettle();
      expect(find.text('Welcome to LaunchKit'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      expect(ads.disposalCount, 1);
    });
  });
}

final class _RecordingLogger implements AppLogger {
  final List<Object?> warningErrors = <Object?>[];
  final List<StackTrace?> warningStacks = <StackTrace?>[];
  final List<String> errorMessages = <String>[];
  final List<Object?> errorErrors = <Object?>[];
  final List<StackTrace?> errorStacks = <StackTrace?>[];

  @override
  void debug(String message, {Object? error, StackTrace? stackTrace}) {}

  @override
  void info(String message, {Object? error, StackTrace? stackTrace}) {}

  @override
  void warning(String message, {Object? error, StackTrace? stackTrace}) {
    warningErrors.add(error);
    warningStacks.add(stackTrace);
  }

  @override
  void error(String message, {Object? error, StackTrace? stackTrace}) {
    errorMessages.add(message);
    errorErrors.add(error);
    errorStacks.add(stackTrace);
  }
}

final class _FailingAdService implements AdService {
  const _FailingAdService();

  @override
  bool get isEnabled => true;

  @override
  bool get isInterstitialReady => false;

  @override
  bool get isRewardedReady => false;

  @override
  BannerAdHandle? createBannerHandle({required String placement}) => null;

  @override
  Future<void> dispose() async {}

  @override
  Future<void> initialize() async => throw StateError('ads unavailable');

  @override
  Future<void> preloadInterstitial() async {}

  @override
  Future<void> preloadRewarded() async {}

  @override
  Future<AdShowResult> showInterstitial({required String placement}) async {
    return AdShowResult.notReady;
  }

  @override
  Future<AdShowResult> showRewarded({
    required String placement,
    required RewardEarnedCallback onReward,
  }) async {
    return AdShowResult.notReady;
  }
}

final class _ThrowingGoogleMobileAdsBackend implements GoogleMobileAdsBackend {
  _ThrowingGoogleMobileAdsBackend(this.failure);

  final Object failure;
  int initializationCount = 0;

  @override
  Future<void> initialize() async {
    initializationCount += 1;
    throw failure;
  }

  @override
  BannerAdHandle createBanner({
    required String adUnitId,
    required VoidCallback onImpression,
  }) {
    throw StateError('Banner creation must not follow failed initialization.');
  }

  @override
  Future<GoogleInterstitialAdHandle> loadInterstitial({
    required String adUnitId,
  }) {
    return Future<GoogleInterstitialAdHandle>.error(
      StateError('Interstitial load must not follow failed initialization.'),
    );
  }

  @override
  Future<GoogleRewardedAdHandle> loadRewarded({required String adUnitId}) {
    return Future<GoogleRewardedAdHandle>.error(
      StateError('Rewarded load must not follow failed initialization.'),
    );
  }
}
