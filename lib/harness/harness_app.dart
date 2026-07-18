import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:launchkit/app/app.dart';
import 'package:launchkit/app/config/app_config.dart';
import 'package:launchkit/app/providers.dart';
import 'package:launchkit/app/router/app_router.dart';
import 'package:launchkit/core/ads/ad_providers.dart';
import 'package:launchkit/core/ads/fake_ad_service.dart';
import 'package:launchkit/core/analytics/fake_analytics_service.dart';
import 'package:launchkit/core/billing/billing_providers.dart';
import 'package:launchkit/core/billing/fake_billing_service.dart';
import 'package:launchkit/core/crash_reporting/fake_crash_reporter.dart';
import 'package:launchkit/core/platform/app_info.dart';
import 'package:launchkit/core/platform/external_link_providers.dart';
import 'package:launchkit/core/platform/fake_external_link_service.dart';
import 'package:launchkit/core/storage/fake_key_value_storage.dart';
import 'package:launchkit/core/storage/startup_settings.dart';
import 'package:launchkit/core/storage/storage_keys.dart';
import 'package:launchkit/harness/harness_scenario.dart';

final class LaunchKitHarnessApp extends StatefulWidget {
  const LaunchKitHarnessApp({required this.scenario, super.key});

  final HarnessScenario scenario;

  @override
  State<LaunchKitHarnessApp> createState() => _LaunchKitHarnessAppState();
}

final class _LaunchKitHarnessAppState extends State<LaunchKitHarnessApp> {
  late final ProviderContainer _container;
  late final FakeAdService _ads;
  late final FakeBillingService _billing;

  @override
  void initState() {
    super.initState();
    final definition = widget.scenario.definition;
    final analytics = FakeAnalyticsService();
    _ads = FakeAdService(analytics: analytics);
    _billing = FakeBillingService(initialSnapshot: definition.billing);
    if (definition.queueInterstitialShowFailure) {
      _ads.queueInterstitialShowFailure();
      unawaited(_ads.preloadInterstitial());
    }
    final config = AppConfig.development(
      firebaseEnabled: true,
      analyticsEnabled: true,
      crashReportingEnabled: true,
      adsEnabled: true,
      billingEnabled: true,
      premiumProductId: 'launchkit_premium',
      privacyPolicyUrl: Uri.parse('https://example.com/privacy'),
      termsOfServiceUrl: Uri.parse('https://example.com/terms'),
      supportEmail: 'support@example.com',
    );
    _container = ProviderContainer(
      overrides: [
        appConfigProvider.overrideWithValue(config),
        firebaseInitializedProvider.overrideWithValue(true),
        initialStartupSettingsProvider.overrideWithValue(definition.startup),
        keyValueStorageProvider.overrideWithValue(
          FakeKeyValueStorage(
            initialValues: _storageValues(definition.startup),
          ),
        ),
        analyticsServiceProvider.overrideWithValue(analytics),
        crashReporterProvider.overrideWithValue(FakeCrashReporter()),
        adServiceProvider.overrideWithValue(_ads),
        billingServiceProvider.overrideWithValue(_billing),
        externalLinkServiceProvider.overrideWithValue(
          FakeExternalLinkService(),
        ),
        appInfoLoaderProvider.overrideWithValue(const _HarnessAppInfoLoader()),
      ],
    );
  }

  @override
  void dispose() {
    _container.dispose();
    unawaited(_billing.dispose());
    unawaited(_ads.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return UncontrolledProviderScope(
      container: _container,
      child: LaunchKitApp(routerConfig: _container.read(appRouterProvider)),
    );
  }
}

Map<String, Object?> _storageValues(StartupSettings settings) {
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

final class _HarnessAppInfoLoader implements AppInfoLoader {
  const _HarnessAppInfoLoader();

  @override
  Future<AppInfo> load() async => const AppInfo(
    appName: 'LaunchKit Harness',
    packageName: 'com.example.launchkit.harness',
    version: '0.0.0',
    buildNumber: '0',
  );
}
