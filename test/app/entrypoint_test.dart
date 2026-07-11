import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:launchkit/app/bootstrap.dart';
import 'package:launchkit/app/config/app_environment.dart';
import 'package:launchkit/core/ads/fake_ad_service.dart';
import 'package:launchkit/core/analytics/fake_analytics_service.dart';
import 'package:launchkit/core/billing/billing_providers.dart';
import 'package:launchkit/core/billing/no_op_billing_service.dart';
import 'package:launchkit/core/crash_reporting/fake_crash_reporter.dart';
import 'package:launchkit/core/platform/app_info.dart';
import 'package:launchkit/core/storage/memory_key_value_storage.dart';
import 'package:launchkit/main_development.dart' as development;
import 'package:launchkit/main_production.dart' as production;

void main() {
  test('entrypoints select their matching validated configurations', () {
    final developmentConfig = development.developmentAppConfig();
    final productionConfig = production.productionAppConfig();

    expect(developmentConfig.environment, AppEnvironment.development);
    expect(developmentConfig.applicationId, endsWith('.dev'));
    expect(productionConfig.environment, AppEnvironment.production);
    expect(productionConfig.applicationId, isNot(endsWith('.dev')));
  });

  test('production entrypoint accepts injected release integration values', () {
    final config = production.productionAppConfig(
      firebaseEnabled: true,
      analyticsEnabled: true,
      crashReportingEnabled: true,
      adsEnabled: true,
      billingEnabled: true,
      localizationEnabled: false,
      premiumProductId: 'premium_lifetime',
      androidBannerAdUnitId: 'production-android-banner',
      androidInterstitialAdUnitId: 'production-android-interstitial',
      androidRewardedAdUnitId: 'production-android-rewarded',
      iosBannerAdUnitId: 'production-ios-banner',
      iosInterstitialAdUnitId: 'production-ios-interstitial',
      iosRewardedAdUnitId: 'production-ios-rewarded',
    );

    expect(config.firebaseEnabled, isTrue);
    expect(config.analyticsEnabled, isTrue);
    expect(config.crashReportingEnabled, isTrue);
    expect(config.adsEnabled, isTrue);
    expect(config.billingEnabled, isTrue);
    expect(config.localizationEnabled, isFalse);
    expect(config.premiumProductId, 'premium_lifetime');
    expect(config.androidBannerAdUnitId, 'production-android-banner');
    expect(config.iosRewardedAdUnitId, 'production-ios-rewarded');
  });

  test(
    'production entrypoint builds Firebase options from injected values',
    () {
      final config = production.productionAppConfig(
        firebaseEnabled: true,
        firebaseApiKey: 'firebase-api-key',
        firebaseAppId: '1:123:ios:abc',
        firebaseMessagingSenderId: '123',
        firebaseProjectId: 'launchkit-prod',
        firebaseStorageBucket: 'launchkit-prod.appspot.com',
      );

      expect(config.firebaseOptions?.apiKey, 'firebase-api-key');
      expect(config.firebaseOptions?.appId, '1:123:ios:abc');
      expect(config.firebaseOptions?.messagingSenderId, '123');
      expect(config.firebaseOptions?.projectId, 'launchkit-prod');
      expect(
        config.firebaseOptions?.storageBucket,
        'launchkit-prod.appspot.com',
      );

      expect(
        () => production.productionAppConfig(
          firebaseEnabled: true,
          firebaseApiKey: 'only-one-value',
        ),
        throwsArgumentError,
      );
      expect(
        () => production.productionAppConfig(
          firebaseEnabled: true,
          firebaseStorageBucket: 'optional-without-required.appspot.com',
        ),
        throwsArgumentError,
      );
    },
  );

  testWidgets(
    'development entrypoint runs binding, bootstrap, root, and cleanup',
    (WidgetTester tester) async {
      final originalFlutterHandler = FlutterError.onError;
      final originalPlatformHandler = tester.binding.platformDispatcher.onError;
      final calls = <String>[];
      Widget? capturedRoot;

      await development.runDevelopmentApp(
        factories: BootstrapFactories(
          storage: () {
            calls.add('storage');
            return MemoryKeyValueStorage();
          },
          firebase: (_) async {},
          analytics: FakeAnalyticsService.new,
          crashReporter: FakeCrashReporter.new,
          ads: (_, analytics) => FakeAdService(analytics: analytics),
          appInfo: () {
            calls.add('app_info');
            return const AppInfo(
              appName: 'Entrypoint Test',
              packageName: 'com.example.entrypoint.dev',
              version: '1.0.0',
              buildNumber: '1',
            );
          },
        ),
        initializeBinding: () => calls.add('binding'),
        appRunner: (Widget root) {
          calls.add('app_runner');
          capturedRoot = root;
        },
      );

      expect(calls, <String>['binding', 'storage', 'app_info', 'app_runner']);
      expect(capturedRoot, isA<BootstrappedLaunchKitApp>());

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            billingServiceProvider.overrideWithValue(
              const NoOpBillingService(),
            ),
          ],
          child: capturedRoot!,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Welcome to LaunchKit'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      expect(FlutterError.onError, same(originalFlutterHandler));
      expect(
        tester.binding.platformDispatcher.onError,
        same(originalPlatformHandler),
      );
    },
  );

  test(
    'production entrypoint also delegates to the real runtime kernel',
    () async {
      Widget? capturedRoot;

      await production.runProductionApp(
        factories: BootstrapFactories(
          storage: MemoryKeyValueStorage.new,
          appInfo: () => const AppInfo(
            appName: 'Production Entrypoint Test',
            packageName: 'com.example.entrypoint',
            version: '1.0.0',
            buildNumber: '1',
          ),
        ),
        initializeBinding: () {},
        appRunner: (Widget root) => capturedRoot = root,
      );

      final bootstrappedRoot = capturedRoot! as BootstrappedLaunchKitApp;
      expect(
        bootstrappedRoot.result.config.environment,
        AppEnvironment.production,
      );
      await bootstrappedRoot.result.dispose();
    },
  );
}
