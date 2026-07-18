import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:launchkit/app/config/app_config.dart';
import 'package:launchkit/app/providers.dart';
import 'package:launchkit/core/ads/ad_providers.dart';
import 'package:launchkit/core/ads/fake_ad_service.dart';
import 'package:launchkit/core/analytics/fake_analytics_service.dart';
import 'package:launchkit/core/billing/billing_models.dart';
import 'package:launchkit/core/billing/billing_providers.dart';
import 'package:launchkit/core/billing/fake_billing_service.dart';
import 'package:launchkit/core/crash_reporting/fake_crash_reporter.dart';
import 'package:launchkit/core/platform/app_info.dart';
import 'package:launchkit/core/platform/external_link_providers.dart';
import 'package:launchkit/core/platform/fake_external_link_service.dart';
import 'package:launchkit/core/storage/fake_key_value_storage.dart';
import 'package:launchkit/core/storage/startup_settings.dart';
import 'package:launchkit/core/storage/storage_keys.dart';
import 'package:launchkit/l10n/generated/app_localizations.dart';

final class LaunchKitTestHarness {
  LaunchKitTestHarness({
    AppConfig? config,
    StartupSettings startup = StartupSettings.defaults,
    BillingSnapshot billingSnapshot = const BillingSnapshot.initial(),
    this.firebaseInitialized = true,
  }) : config =
           config ??
           AppConfig.development(
             firebaseEnabled: true,
             analyticsEnabled: true,
             crashReportingEnabled: true,
             adsEnabled: true,
             billingEnabled: true,
             premiumProductId: 'launchkit_premium',
           ),
       startup = startup,
       storage = FakeKeyValueStorage(initialValues: _valuesFor(startup)),
       analytics = FakeAnalyticsService(),
       crashReporter = FakeCrashReporter(),
       externalLinks = FakeExternalLinkService(),
       billing = FakeBillingService(initialSnapshot: billingSnapshot) {
    ads = FakeAdService(analytics: analytics);
    container = ProviderContainer(
      overrides: [
        appConfigProvider.overrideWithValue(this.config),
        firebaseInitializedProvider.overrideWithValue(firebaseInitialized),
        initialStartupSettingsProvider.overrideWithValue(startup),
        keyValueStorageProvider.overrideWithValue(storage),
        analyticsServiceProvider.overrideWithValue(analytics),
        crashReporterProvider.overrideWithValue(crashReporter),
        adServiceProvider.overrideWithValue(ads),
        billingServiceProvider.overrideWithValue(billing),
        externalLinkServiceProvider.overrideWithValue(externalLinks),
        appInfoLoaderProvider.overrideWithValue(const _TestAppInfoLoader()),
      ],
    );
  }

  final AppConfig config;
  final StartupSettings startup;
  final bool firebaseInitialized;
  final FakeKeyValueStorage storage;
  final FakeAnalyticsService analytics;
  final FakeCrashReporter crashReporter;
  final FakeExternalLinkService externalLinks;
  final FakeBillingService billing;
  late final FakeAdService ads;
  late final ProviderContainer container;

  Future<void> pump(WidgetTester tester, {required Widget home}) {
    return tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: home,
        ),
      ),
    );
  }

  Future<void> dispose() async {
    container.dispose();
    await (billing.dispose(), ads.dispose()).wait;
  }

  static Map<String, Object?> _valuesFor(StartupSettings settings) {
    return <String, Object?>{
      StorageKeys.onboardingCompleted.name: settings.onboardingCompleted,
      StorageKeys.themeMode.name: settings.themeMode,
      if (settings.localeCode != null)
        StorageKeys.locale.name: settings.localeCode,
      StorageKeys.completionCount.name: settings.completionCount,
      if (settings.lastInterstitialAt != null)
        StorageKeys.lastInterstitialAt.name: settings.lastInterstitialAt!
            .toIso8601String(),
      StorageKeys.cachedPremium.name: settings.cachedPremium,
      if (settings.developmentPremiumOverride != null)
        StorageKeys.developmentPremiumOverride.name:
            settings.developmentPremiumOverride,
    };
  }
}

final class _TestAppInfoLoader implements AppInfoLoader {
  const _TestAppInfoLoader();

  @override
  Future<AppInfo> load() async => const AppInfo(
    appName: 'LaunchKit Test',
    packageName: 'com.example.launchkit.test',
    version: '9.8.7',
    buildNumber: '42',
  );
}
