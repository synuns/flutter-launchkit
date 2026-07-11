import 'package:flutter_test/flutter_test.dart';
import 'package:launchkit/app/config/app_config.dart';
import 'package:launchkit/app/config/app_environment.dart';
import 'package:launchkit/app/config/app_log_level.dart';

void main() {
  group('AppConfig.development', () {
    test('uses development identity and safe integration defaults', () {
      final config = AppConfig.development();

      expect(config.environment, AppEnvironment.development);
      expect(config.displayName, 'LaunchKit Dev');
      expect(config.applicationId, endsWith('.dev'));
      expect(config.logLevel, AppLogLevel.debug);
      expect(config.firebaseEnabled, isFalse);
      expect(config.analyticsEnabled, isFalse);
      expect(config.crashReportingEnabled, isFalse);
      expect(config.adsEnabled, isFalse);
      expect(config.billingEnabled, isFalse);
      expect(config.localizationEnabled, isTrue);
    });

    test('can explicitly disable user-selectable localization', () {
      final development = AppConfig.development(localizationEnabled: false);
      final production = AppConfig.production(localizationEnabled: false);

      expect(development.localizationEnabled, isFalse);
      expect(production.localizationEnabled, isFalse);
    });

    test('forces official Google test ad unit IDs when ads are enabled', () {
      final config = AppConfig.development(
        adsEnabled: true,
        androidBannerAdUnitId: 'real-android-banner',
        androidInterstitialAdUnitId: 'real-android-interstitial',
        androidRewardedAdUnitId: 'real-android-rewarded',
        iosBannerAdUnitId: 'real-ios-banner',
        iosInterstitialAdUnitId: 'real-ios-interstitial',
        iosRewardedAdUnitId: 'real-ios-rewarded',
      );

      expect(config.useTestAds, isTrue);
      expect(
        config.androidBannerAdUnitId,
        AppConfig.officialAndroidBannerTestAdUnitId,
      );
      expect(
        config.androidInterstitialAdUnitId,
        AppConfig.officialAndroidInterstitialTestAdUnitId,
      );
      expect(
        config.androidRewardedAdUnitId,
        AppConfig.officialAndroidRewardedTestAdUnitId,
      );
      expect(config.iosBannerAdUnitId, AppConfig.officialIosBannerTestAdUnitId);
      expect(
        config.iosInterstitialAdUnitId,
        AppConfig.officialIosInterstitialTestAdUnitId,
      );
      expect(
        config.iosRewardedAdUnitId,
        AppConfig.officialIosRewardedTestAdUnitId,
      );
    });

    test('defines all six official Google test ad IDs as literals', () {
      expect(
        AppConfig.officialAndroidBannerTestAdUnitId,
        'ca-app-pub-3940256099942544/6300978111',
      );
      expect(
        AppConfig.officialAndroidInterstitialTestAdUnitId,
        'ca-app-pub-3940256099942544/1033173712',
      );
      expect(
        AppConfig.officialAndroidRewardedTestAdUnitId,
        'ca-app-pub-3940256099942544/5224354917',
      );
      expect(
        AppConfig.officialIosBannerTestAdUnitId,
        'ca-app-pub-3940256099942544/2934735716',
      );
      expect(
        AppConfig.officialIosInterstitialTestAdUnitId,
        'ca-app-pub-3940256099942544/4411468910',
      );
      expect(
        AppConfig.officialIosRewardedTestAdUnitId,
        'ca-app-pub-3940256099942544/1712485313',
      );
    });

    test('retains optional targets and ad policy values', () {
      final apiBaseUrl = Uri.parse('https://api.example.com');
      final privacyPolicyUrl = Uri.parse('https://example.com/privacy');
      final termsOfServiceUrl = Uri.parse('https://example.com/terms');
      final playStoreUrl = Uri.parse('https://play.google.com/store/apps');
      final appStoreUrl = Uri.parse('https://apps.apple.com/app/example');

      final config = AppConfig.development(
        apiBaseUrl: apiBaseUrl,
        privacyPolicyUrl: privacyPolicyUrl,
        termsOfServiceUrl: termsOfServiceUrl,
        supportEmail: 'support@example.com',
        playStoreUrl: playStoreUrl,
        appStoreUrl: appStoreUrl,
        premiumProductId: 'premium_lifetime',
        interstitialInterval: 7,
        interstitialCooldown: const Duration(minutes: 12),
      );

      expect(config.apiBaseUrl, apiBaseUrl);
      expect(config.privacyPolicyUrl, privacyPolicyUrl);
      expect(config.termsOfServiceUrl, termsOfServiceUrl);
      expect(config.supportEmail, 'support@example.com');
      expect(config.playStoreUrl, playStoreUrl);
      expect(config.appStoreUrl, appStoreUrl);
      expect(config.premiumProductId, 'premium_lifetime');
      expect(config.interstitialInterval, 7);
      expect(config.interstitialCooldown, const Duration(minutes: 12));
    });
  });

  group('AppConfig.production', () {
    test('uses production identity and keeps optional integrations off', () {
      final config = AppConfig.production();

      expect(config.environment, AppEnvironment.production);
      expect(config.displayName, 'LaunchKit');
      expect(config.applicationId, 'com.example.launchkit');
      expect(config.logLevel, AppLogLevel.info);
      expect(config.firebaseEnabled, isFalse);
      expect(config.adsEnabled, isFalse);
      expect(config.billingEnabled, isFalse);
      expect(config.useTestAds, isFalse);
    });

    test('rejects test-ad mode', () {
      expect(() => AppConfig.production(useTestAds: true), throwsArgumentError);
    });

    test('rejects every official Google test ad unit ID', () {
      final officialTestIds = <String>[
        AppConfig.officialAndroidBannerTestAdUnitId,
        AppConfig.officialAndroidInterstitialTestAdUnitId,
        AppConfig.officialAndroidRewardedTestAdUnitId,
        AppConfig.officialIosBannerTestAdUnitId,
        AppConfig.officialIosInterstitialTestAdUnitId,
        AppConfig.officialIosRewardedTestAdUnitId,
      ];

      for (final testId in officialTestIds) {
        expect(
          () => AppConfig.production(
            adsEnabled: true,
            androidBannerAdUnitId: testId,
            androidInterstitialAdUnitId: 'production-android-interstitial',
            androidRewardedAdUnitId: 'production-android-rewarded',
            iosBannerAdUnitId: 'production-ios-banner',
            iosInterstitialAdUnitId: 'production-ios-interstitial',
            iosRewardedAdUnitId: 'production-ios-rewarded',
          ),
          throwsArgumentError,
          reason: 'production accepted official test ID $testId',
        );
      }
    });

    test('accepts a complete Android-only production ad configuration', () {
      final config = AppConfig.production(
        adsEnabled: true,
        androidBannerAdUnitId: 'production-android-banner',
        androidInterstitialAdUnitId: 'production-android-interstitial',
        androidRewardedAdUnitId: 'production-android-rewarded',
      );

      expect(config.androidBannerAdUnitId, 'production-android-banner');
      expect(
        config.androidInterstitialAdUnitId,
        'production-android-interstitial',
      );
      expect(config.androidRewardedAdUnitId, 'production-android-rewarded');
      expect(config.iosBannerAdUnitId, isNull);
      expect(config.iosInterstitialAdUnitId, isNull);
      expect(config.iosRewardedAdUnitId, isNull);
    });

    test('accepts a complete iOS-only production ad configuration', () {
      final config = AppConfig.production(
        adsEnabled: true,
        iosBannerAdUnitId: 'production-ios-banner',
        iosInterstitialAdUnitId: 'production-ios-interstitial',
        iosRewardedAdUnitId: 'production-ios-rewarded',
      );

      expect(config.androidBannerAdUnitId, isNull);
      expect(config.androidInterstitialAdUnitId, isNull);
      expect(config.androidRewardedAdUnitId, isNull);
      expect(config.iosBannerAdUnitId, 'production-ios-banner');
      expect(config.iosInterstitialAdUnitId, 'production-ios-interstitial');
      expect(config.iosRewardedAdUnitId, 'production-ios-rewarded');
    });

    test('accepts complete production ad configuration for both platforms', () {
      final config = AppConfig.production(
        adsEnabled: true,
        androidBannerAdUnitId: 'production-android-banner',
        androidInterstitialAdUnitId: 'production-android-interstitial',
        androidRewardedAdUnitId: 'production-android-rewarded',
        iosBannerAdUnitId: 'production-ios-banner',
        iosInterstitialAdUnitId: 'production-ios-interstitial',
        iosRewardedAdUnitId: 'production-ios-rewarded',
      );

      expect(config.androidBannerAdUnitId, isNotNull);
      expect(config.iosBannerAdUnitId, isNotNull);
    });

    test('rejects every partial platform ad-unit triplet', () {
      final partialConfigurations = <Map<String, String?>>[
        <String, String?>{
          'androidBanner': 'production-android-banner',
          'androidInterstitial': null,
          'androidRewarded': null,
          'iosBanner': null,
          'iosInterstitial': null,
          'iosRewarded': null,
        },
        <String, String?>{
          'androidBanner': null,
          'androidInterstitial': 'production-android-interstitial',
          'androidRewarded': 'production-android-rewarded',
          'iosBanner': null,
          'iosInterstitial': null,
          'iosRewarded': null,
        },
        <String, String?>{
          'androidBanner': 'production-android-banner',
          'androidInterstitial': 'production-android-interstitial',
          'androidRewarded': 'production-android-rewarded',
          'iosBanner': 'production-ios-banner',
          'iosInterstitial': null,
          'iosRewarded': null,
        },
        <String, String?>{
          'androidBanner': 'production-android-banner',
          'androidInterstitial': 'production-android-interstitial',
          'androidRewarded': 'production-android-rewarded',
          'iosBanner': null,
          'iosInterstitial': 'production-ios-interstitial',
          'iosRewarded': 'production-ios-rewarded',
        },
      ];

      for (final configuration in partialConfigurations) {
        expect(
          () => AppConfig.production(
            adsEnabled: true,
            androidBannerAdUnitId: configuration['androidBanner'],
            androidInterstitialAdUnitId: configuration['androidInterstitial'],
            androidRewardedAdUnitId: configuration['androidRewarded'],
            iosBannerAdUnitId: configuration['iosBanner'],
            iosInterstitialAdUnitId: configuration['iosInterstitial'],
            iosRewardedAdUnitId: configuration['iosRewarded'],
          ),
          throwsA(
            isA<ArgumentError>().having(
              (error) => error.message,
              'message',
              contains('triplet'),
            ),
          ),
        );
      }
    });
  });

  group('AppConfig validation', () {
    test('rejects an empty application identifier', () {
      expect(
        () => AppConfig.development(applicationId: '   '),
        throwsArgumentError,
      );
    });

    test('requires a development identifier suffix', () {
      expect(
        () => AppConfig.development(applicationId: 'com.example.launchkit'),
        throwsArgumentError,
      );
    });

    test('rejects an empty configured product identifier', () {
      expect(
        () => AppConfig.production(premiumProductId: ''),
        throwsArgumentError,
      );
    });

    test('requires at least one production ad-unit triplet when enabled', () {
      expect(
        () => AppConfig.production(adsEnabled: true),
        throwsA(
          isA<ArgumentError>().having(
            (error) => error.message,
            'message',
            contains('at least one complete'),
          ),
        ),
      );
    });

    test('rejects non-positive ad intervals and negative cooldowns', () {
      expect(
        () => AppConfig.development(interstitialInterval: 0),
        throwsArgumentError,
      );
      expect(
        () => AppConfig.development(
          interstitialCooldown: const Duration(seconds: -1),
        ),
        throwsArgumentError,
      );
    });
  });
}
