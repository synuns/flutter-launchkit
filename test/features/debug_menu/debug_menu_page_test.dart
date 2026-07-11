import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:launchkit/app/config/app_config.dart';
import 'package:launchkit/app/locale/locale_controller.dart';
import 'package:launchkit/app/providers.dart';
import 'package:launchkit/app/theme/theme_controller.dart';
import 'package:launchkit/core/ads/ad_providers.dart';
import 'package:launchkit/core/ads/fake_ad_service.dart';
import 'package:launchkit/core/analytics/analytics_events.dart';
import 'package:launchkit/core/analytics/fake_analytics_service.dart';
import 'package:launchkit/core/crash_reporting/fake_crash_reporter.dart';
import 'package:launchkit/core/platform/app_info.dart';
import 'package:launchkit/core/storage/fake_key_value_storage.dart';
import 'package:launchkit/core/storage/startup_settings.dart';
import 'package:launchkit/core/storage/storage_keys.dart';
import 'package:launchkit/features/debug_menu/debug_menu_page.dart';
import 'package:launchkit/features/home/home_controller.dart';
import 'package:launchkit/features/onboarding/onboarding_controller.dart';
import 'package:launchkit/features/premium/premium_controller.dart';
import 'package:launchkit/l10n/generated/app_localizations.dart';

void main() {
  testWidgets('shows development build and integration information', (
    WidgetTester tester,
  ) async {
    final harness = _DebugHarness();
    addTearDown(harness.dispose);

    await tester.pumpWidget(harness.widget());
    await tester.pumpAndSettle();

    expect(find.text('Debug menu'), findsOneWidget);
    expect(find.text('Environment: development'), findsOneWidget);
    expect(find.text('Firebase: Enabled'), findsOneWidget);
    expect(find.text('Test ads: Enabled'), findsOneWidget);
    expect(find.text('Version 9.8.7 (42)'), findsOneWidget);
  });

  testWidgets('reports degraded Firebase and disabled ads as disabled', (
    WidgetTester tester,
  ) async {
    final harness = _DebugHarness(
      config: AppConfig.development(firebaseEnabled: true),
      firebaseInitialized: false,
    );
    addTearDown(harness.dispose);

    await tester.pumpWidget(harness.widget());
    await tester.pumpAndSettle();

    expect(find.text('Firebase: Disabled'), findsOneWidget);
    expect(find.text('Test ads: Disabled'), findsOneWidget);
  });

  testWidgets('renders no debug UI for a production configuration', (
    WidgetTester tester,
  ) async {
    final harness = _DebugHarness(config: AppConfig.production());
    addTearDown(harness.dispose);

    await tester.pumpWidget(harness.widget());
    await tester.pumpAndSettle();

    expect(find.text('Debug menu'), findsNothing);
    expect(find.byKey(DebugMenuPage.triggerCrashKey), findsNothing);
  });

  testWidgets('forces premium on, off, and back to actual entitlement', (
    WidgetTester tester,
  ) async {
    final harness = _DebugHarness();
    addTearDown(harness.dispose);
    await tester.pumpWidget(harness.widget());
    await tester.pumpAndSettle();

    await _tapAction(tester, DebugMenuPage.premiumForceOnKey);
    expect(harness.container.read(premiumOverrideControllerProvider), isTrue);
    expect(
      await harness.storage.read(StorageKeys.developmentPremiumOverride),
      isTrue,
    );

    await _tapAction(tester, DebugMenuPage.premiumForceOffKey);
    expect(harness.container.read(premiumOverrideControllerProvider), isFalse);
    expect(
      await harness.storage.read(StorageKeys.developmentPremiumOverride),
      isFalse,
    );
    await _tapAction(
      tester,
      DebugMenuPage.premiumUseActualKey,
      scrollDelta: -160,
    );
    expect(harness.container.read(premiumOverrideControllerProvider), isNull);
    expect(
      await harness.storage.read(StorageKeys.developmentPremiumOverride),
      isNull,
    );
  });

  testWidgets('requires confirmation before resetting onboarding', (
    WidgetTester tester,
  ) async {
    final harness = _DebugHarness(
      startup: const StartupSettings(onboardingCompleted: true),
    );
    addTearDown(harness.dispose);
    await tester.pumpWidget(harness.widget());
    await tester.pumpAndSettle();
    expect(harness.container.read(onboardingControllerProvider), isTrue);

    await _tapAction(tester, DebugMenuPage.resetOnboardingKey);
    expect(find.text('Reset onboarding?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(harness.container.read(onboardingControllerProvider), isTrue);

    await _tapAction(tester, DebugMenuPage.resetOnboardingKey);
    await tester.tap(find.widgetWithText(FilledButton, 'Reset'));
    await tester.pumpAndSettle();

    expect(harness.container.read(onboardingControllerProvider), isFalse);
    expect(
      await harness.storage.read(StorageKeys.onboardingCompleted),
      isFalse,
    );
  });

  testWidgets('confirmed storage reset clears data and resets controllers', (
    WidgetTester tester,
  ) async {
    const startup = StartupSettings(
      onboardingCompleted: true,
      themeMode: 'dark',
      localeCode: 'ko',
      completionCount: 6,
      cachedPremium: true,
      developmentPremiumOverride: true,
    );
    final harness = _DebugHarness(startup: startup);
    addTearDown(harness.dispose);
    await tester.pumpWidget(harness.widget());
    await tester.pumpAndSettle();

    expect(harness.container.read(themeControllerProvider), ThemeMode.dark);
    expect(
      harness.container.read(localeControllerProvider),
      const Locale('ko'),
    );
    expect(harness.container.read(onboardingControllerProvider), isTrue);
    expect(harness.container.read(homeControllerProvider).completedCount, 6);

    await _tapAction(tester, DebugMenuPage.resetStorageKey);
    expect(find.text('Reset all app data?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Reset'));
    await tester.pumpAndSettle();

    expect(harness.storage.values, isEmpty);
    expect(
      harness.container.read(startupSettingsProvider),
      StartupSettings.defaults,
    );
    expect(harness.container.read(themeControllerProvider), ThemeMode.system);
    expect(harness.container.read(localeControllerProvider), isNull);
    expect(harness.container.read(onboardingControllerProvider), isFalse);
    expect(harness.container.read(premiumOverrideControllerProvider), isNull);
    expect(harness.container.read(homeControllerProvider).completedCount, 0);
  });

  testWidgets('preloads and shows interstitial and rewarded ads', (
    WidgetTester tester,
  ) async {
    final harness = _DebugHarness();
    addTearDown(harness.dispose);
    await tester.pumpWidget(harness.widget());
    await tester.pumpAndSettle();

    await _tapAction(tester, DebugMenuPage.preloadInterstitialKey);
    await _tapAction(tester, DebugMenuPage.showInterstitialKey);
    await _tapAction(tester, DebugMenuPage.preloadRewardedKey);
    await _tapAction(tester, DebugMenuPage.showRewardedKey);

    expect(harness.ads.interstitialLoadCount, 1);
    expect(harness.ads.interstitialShowCount, 1);
    expect(harness.ads.rewardedLoadCount, 1);
    expect(harness.ads.rewardedShowCount, 1);
  });

  testWidgets('sends analytics and records a nonfatal diagnostic', (
    WidgetTester tester,
  ) async {
    final harness = _DebugHarness();
    addTearDown(harness.dispose);
    await tester.pumpWidget(harness.widget());
    await tester.pumpAndSettle();

    await _tapAction(tester, DebugMenuPage.sendAnalyticsKey);
    await _tapAction(tester, DebugMenuPage.recordNonfatalKey);

    expect(
      harness.analytics.events.map((record) => record.name),
      contains(AnalyticsEvents.appOpened),
    );
    expect(harness.crashReporter.errorRecords, hasLength(1));
    expect(harness.crashReporter.errorRecords.single.fatal, isFalse);
    expect(
      harness.crashReporter.errorRecords.single.reason,
      'debug_menu_nonfatal_test',
    );
  });

  testWidgets('requires explicit confirmation before requesting a crash', (
    WidgetTester tester,
  ) async {
    final harness = _DebugHarness();
    addTearDown(harness.dispose);
    await tester.pumpWidget(harness.widget());
    await tester.pumpAndSettle();

    await _tapAction(tester, DebugMenuPage.triggerCrashKey);
    expect(find.text('Trigger a test crash?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(harness.crashReporter.crashRequestCount, 0);

    await _tapAction(tester, DebugMenuPage.triggerCrashKey);
    await tester.tap(find.widgetWithText(FilledButton, 'Trigger crash'));
    await tester.pumpAndSettle();
    expect(harness.crashReporter.crashRequestCount, 1);
  });
}

Future<void> _tapAction(
  WidgetTester tester,
  Key key, {
  double scrollDelta = 160,
}) async {
  final finder = find.byKey(key);
  await tester.scrollUntilVisible(
    finder,
    scrollDelta,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

final class _DebugHarness {
  _DebugHarness({
    AppConfig? config,
    StartupSettings? startup,
    bool firebaseInitialized = true,
  }) {
    this.config =
        config ??
        AppConfig.development(
          firebaseEnabled: true,
          analyticsEnabled: true,
          crashReportingEnabled: true,
          adsEnabled: true,
        );
    this.startup = startup ?? StartupSettings.defaults;
    storage = FakeKeyValueStorage(initialValues: _valuesFor(this.startup));
    analytics = FakeAnalyticsService();
    crashReporter = FakeCrashReporter();
    ads = FakeAdService();
    container = ProviderContainer(
      overrides: [
        appConfigProvider.overrideWithValue(this.config),
        firebaseInitializedProvider.overrideWithValue(firebaseInitialized),
        initialStartupSettingsProvider.overrideWithValue(this.startup),
        keyValueStorageProvider.overrideWithValue(storage),
        analyticsServiceProvider.overrideWithValue(analytics),
        crashReporterProvider.overrideWithValue(crashReporter),
        adServiceProvider.overrideWithValue(ads),
        appInfoLoaderProvider.overrideWithValue(
          const _FixedAppInfoLoader(
            AppInfo(
              appName: 'LaunchKit Test',
              packageName: 'com.example.test',
              version: '9.8.7',
              buildNumber: '42',
            ),
          ),
        ),
      ],
    );
  }

  late final AppConfig config;
  late final StartupSettings startup;
  late final FakeKeyValueStorage storage;
  late final FakeAnalyticsService analytics;
  late final FakeCrashReporter crashReporter;
  late final FakeAdService ads;
  late final ProviderContainer container;

  Widget widget() {
    return UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: const DebugMenuPage(),
      ),
    );
  }

  void dispose() {
    container.dispose();
  }

  static Map<String, Object?> _valuesFor(StartupSettings settings) {
    return <String, Object?>{
      StorageKeys.onboardingCompleted.name: settings.onboardingCompleted,
      StorageKeys.themeMode.name: settings.themeMode,
      if (settings.localeCode != null)
        StorageKeys.locale.name: settings.localeCode,
      StorageKeys.completionCount.name: settings.completionCount,
      StorageKeys.cachedPremium.name: settings.cachedPremium,
      if (settings.developmentPremiumOverride != null)
        StorageKeys.developmentPremiumOverride.name:
            settings.developmentPremiumOverride,
    };
  }
}

final class _FixedAppInfoLoader implements AppInfoLoader {
  const _FixedAppInfoLoader(this.info);

  final AppInfo info;

  @override
  Future<AppInfo> load() async => info;
}
