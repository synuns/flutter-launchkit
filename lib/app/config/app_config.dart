import 'package:firebase_core/firebase_core.dart';
import 'package:launchkit/app/config/app_environment.dart';
import 'package:launchkit/app/config/app_log_level.dart';

final class AppConfig {
  const AppConfig._({
    required this.environment,
    required this.displayName,
    required this.applicationId,
    required this.logLevel,
    required this.firebaseEnabled,
    required this.firebaseOptions,
    required this.analyticsEnabled,
    required this.crashReportingEnabled,
    required this.adsEnabled,
    required this.billingEnabled,
    required this.localizationEnabled,
    required this.useTestAds,
    required this.apiBaseUrl,
    required this.privacyPolicyUrl,
    required this.termsOfServiceUrl,
    required this.supportEmail,
    required this.playStoreUrl,
    required this.appStoreUrl,
    required this.premiumProductId,
    required this.androidBannerAdUnitId,
    required this.androidInterstitialAdUnitId,
    required this.androidRewardedAdUnitId,
    required this.iosBannerAdUnitId,
    required this.iosInterstitialAdUnitId,
    required this.iosRewardedAdUnitId,
    required this.interstitialInterval,
    required this.interstitialCooldown,
  });

  factory AppConfig.development({
    String displayName = 'LaunchKit Dev',
    String applicationId = 'com.example.launchkit.dev',
    AppLogLevel logLevel = AppLogLevel.debug,
    bool firebaseEnabled = false,
    FirebaseOptions? firebaseOptions,
    bool analyticsEnabled = false,
    bool crashReportingEnabled = false,
    bool adsEnabled = false,
    bool billingEnabled = false,
    bool localizationEnabled = true,
    Uri? apiBaseUrl,
    Uri? privacyPolicyUrl,
    Uri? termsOfServiceUrl,
    String? supportEmail,
    Uri? playStoreUrl,
    Uri? appStoreUrl,
    String? premiumProductId,
    String? androidBannerAdUnitId,
    String? androidInterstitialAdUnitId,
    String? androidRewardedAdUnitId,
    String? iosBannerAdUnitId,
    String? iosInterstitialAdUnitId,
    String? iosRewardedAdUnitId,
    int interstitialInterval = 3,
    Duration interstitialCooldown = const Duration(minutes: 5),
  }) {
    _validateCommon(
      displayName: displayName,
      applicationId: applicationId,
      premiumProductId: premiumProductId,
      billingEnabled: billingEnabled,
      interstitialInterval: interstitialInterval,
      interstitialCooldown: interstitialCooldown,
    );
    if (!applicationId.trim().endsWith('.dev')) {
      throw ArgumentError.value(
        applicationId,
        'applicationId',
        'A development application identifier must end with .dev.',
      );
    }

    return AppConfig._(
      environment: AppEnvironment.development,
      displayName: displayName,
      applicationId: applicationId,
      logLevel: logLevel,
      firebaseEnabled: firebaseEnabled,
      firebaseOptions: firebaseOptions,
      analyticsEnabled: analyticsEnabled,
      crashReportingEnabled: crashReportingEnabled,
      adsEnabled: adsEnabled,
      billingEnabled: billingEnabled,
      localizationEnabled: localizationEnabled,
      useTestAds: true,
      apiBaseUrl: apiBaseUrl,
      privacyPolicyUrl: privacyPolicyUrl,
      termsOfServiceUrl: termsOfServiceUrl,
      supportEmail: supportEmail,
      playStoreUrl: playStoreUrl,
      appStoreUrl: appStoreUrl,
      premiumProductId: premiumProductId,
      androidBannerAdUnitId: adsEnabled
          ? officialAndroidBannerTestAdUnitId
          : null,
      androidInterstitialAdUnitId: adsEnabled
          ? officialAndroidInterstitialTestAdUnitId
          : null,
      androidRewardedAdUnitId: adsEnabled
          ? officialAndroidRewardedTestAdUnitId
          : null,
      iosBannerAdUnitId: adsEnabled ? officialIosBannerTestAdUnitId : null,
      iosInterstitialAdUnitId: adsEnabled
          ? officialIosInterstitialTestAdUnitId
          : null,
      iosRewardedAdUnitId: adsEnabled ? officialIosRewardedTestAdUnitId : null,
      interstitialInterval: interstitialInterval,
      interstitialCooldown: interstitialCooldown,
    );
  }

  factory AppConfig.production({
    String displayName = 'LaunchKit',
    String applicationId = 'com.example.launchkit',
    AppLogLevel logLevel = AppLogLevel.info,
    bool firebaseEnabled = false,
    FirebaseOptions? firebaseOptions,
    bool analyticsEnabled = false,
    bool crashReportingEnabled = false,
    bool adsEnabled = false,
    bool billingEnabled = false,
    bool localizationEnabled = true,
    bool useTestAds = false,
    Uri? apiBaseUrl,
    Uri? privacyPolicyUrl,
    Uri? termsOfServiceUrl,
    String? supportEmail,
    Uri? playStoreUrl,
    Uri? appStoreUrl,
    String? premiumProductId,
    String? androidBannerAdUnitId,
    String? androidInterstitialAdUnitId,
    String? androidRewardedAdUnitId,
    String? iosBannerAdUnitId,
    String? iosInterstitialAdUnitId,
    String? iosRewardedAdUnitId,
    int interstitialInterval = 3,
    Duration interstitialCooldown = const Duration(minutes: 5),
  }) {
    _validateCommon(
      displayName: displayName,
      applicationId: applicationId,
      premiumProductId: premiumProductId,
      billingEnabled: billingEnabled,
      interstitialInterval: interstitialInterval,
      interstitialCooldown: interstitialCooldown,
    );
    if (useTestAds) {
      throw ArgumentError.value(
        useTestAds,
        'useTestAds',
        'Production cannot use Google test ad units.',
      );
    }

    final adUnitIds = <String, String?>{
      'androidBannerAdUnitId': androidBannerAdUnitId,
      'androidInterstitialAdUnitId': androidInterstitialAdUnitId,
      'androidRewardedAdUnitId': androidRewardedAdUnitId,
      'iosBannerAdUnitId': iosBannerAdUnitId,
      'iosInterstitialAdUnitId': iosInterstitialAdUnitId,
      'iosRewardedAdUnitId': iosRewardedAdUnitId,
    };
    for (final entry in adUnitIds.entries) {
      _validateOptionalId(entry.key, entry.value);
      if (_officialGoogleTestAdUnitIds.contains(entry.value)) {
        throw ArgumentError.value(
          entry.value,
          entry.key,
          'Production cannot use an official Google test ad unit ID.',
        );
      }
    }
    final hasAndroidAdUnits = _validateAdUnitTriplet(
      platformName: 'Android',
      values: <String?>[
        androidBannerAdUnitId,
        androidInterstitialAdUnitId,
        androidRewardedAdUnitId,
      ],
    );
    final hasIosAdUnits = _validateAdUnitTriplet(
      platformName: 'iOS',
      values: <String?>[
        iosBannerAdUnitId,
        iosInterstitialAdUnitId,
        iosRewardedAdUnitId,
      ],
    );
    if (adsEnabled && !hasAndroidAdUnits && !hasIosAdUnits) {
      throw ArgumentError(
        'adsEnabled requires at least one complete platform ad-unit triplet.',
      );
    }

    return AppConfig._(
      environment: AppEnvironment.production,
      displayName: displayName,
      applicationId: applicationId,
      logLevel: logLevel,
      firebaseEnabled: firebaseEnabled,
      firebaseOptions: firebaseOptions,
      analyticsEnabled: analyticsEnabled,
      crashReportingEnabled: crashReportingEnabled,
      adsEnabled: adsEnabled,
      billingEnabled: billingEnabled,
      localizationEnabled: localizationEnabled,
      useTestAds: false,
      apiBaseUrl: apiBaseUrl,
      privacyPolicyUrl: privacyPolicyUrl,
      termsOfServiceUrl: termsOfServiceUrl,
      supportEmail: supportEmail,
      playStoreUrl: playStoreUrl,
      appStoreUrl: appStoreUrl,
      premiumProductId: premiumProductId,
      androidBannerAdUnitId: androidBannerAdUnitId,
      androidInterstitialAdUnitId: androidInterstitialAdUnitId,
      androidRewardedAdUnitId: androidRewardedAdUnitId,
      iosBannerAdUnitId: iosBannerAdUnitId,
      iosInterstitialAdUnitId: iosInterstitialAdUnitId,
      iosRewardedAdUnitId: iosRewardedAdUnitId,
      interstitialInterval: interstitialInterval,
      interstitialCooldown: interstitialCooldown,
    );
  }

  static const String officialAndroidBannerTestAdUnitId =
      'ca-app-pub-3940256099942544/6300978111';
  static const String officialAndroidInterstitialTestAdUnitId =
      'ca-app-pub-3940256099942544/1033173712';
  static const String officialAndroidRewardedTestAdUnitId =
      'ca-app-pub-3940256099942544/5224354917';
  static const String officialIosBannerTestAdUnitId =
      'ca-app-pub-3940256099942544/2934735716';
  static const String officialIosInterstitialTestAdUnitId =
      'ca-app-pub-3940256099942544/4411468910';
  static const String officialIosRewardedTestAdUnitId =
      'ca-app-pub-3940256099942544/1712485313';

  static const Set<String> _officialGoogleTestAdUnitIds = <String>{
    officialAndroidBannerTestAdUnitId,
    officialAndroidInterstitialTestAdUnitId,
    officialAndroidRewardedTestAdUnitId,
    officialIosBannerTestAdUnitId,
    officialIosInterstitialTestAdUnitId,
    officialIosRewardedTestAdUnitId,
  };

  final AppEnvironment environment;
  final String displayName;
  final String applicationId;
  final AppLogLevel logLevel;
  final bool firebaseEnabled;
  final FirebaseOptions? firebaseOptions;
  final bool analyticsEnabled;
  final bool crashReportingEnabled;
  final bool adsEnabled;
  final bool billingEnabled;
  final bool localizationEnabled;
  final bool useTestAds;
  final Uri? apiBaseUrl;
  final Uri? privacyPolicyUrl;
  final Uri? termsOfServiceUrl;
  final String? supportEmail;
  final Uri? playStoreUrl;
  final Uri? appStoreUrl;
  final String? premiumProductId;
  final String? androidBannerAdUnitId;
  final String? androidInterstitialAdUnitId;
  final String? androidRewardedAdUnitId;
  final String? iosBannerAdUnitId;
  final String? iosInterstitialAdUnitId;
  final String? iosRewardedAdUnitId;
  final int interstitialInterval;
  final Duration interstitialCooldown;

  bool get isDevelopment => environment.isDevelopment;

  static void _validateCommon({
    required String displayName,
    required String applicationId,
    required String? premiumProductId,
    required bool billingEnabled,
    required int interstitialInterval,
    required Duration interstitialCooldown,
  }) {
    _validateRequiredId('displayName', displayName);
    _validateRequiredId('applicationId', applicationId);
    _validateOptionalId('premiumProductId', premiumProductId);
    if (billingEnabled && premiumProductId == null) {
      throw ArgumentError.notNull('premiumProductId');
    }
    if (interstitialInterval <= 0) {
      throw ArgumentError.value(
        interstitialInterval,
        'interstitialInterval',
        'Must be greater than zero.',
      );
    }
    if (interstitialCooldown.isNegative) {
      throw ArgumentError.value(
        interstitialCooldown,
        'interstitialCooldown',
        'Cannot be negative.',
      );
    }
  }

  static void _validateRequiredId(String name, String value) {
    if (value.trim().isEmpty) {
      throw ArgumentError.value(value, name, 'Cannot be empty.');
    }
  }

  static void _validateOptionalId(String name, String? value) {
    if (value != null) {
      _validateRequiredId(name, value);
    }
  }

  static bool _validateAdUnitTriplet({
    required String platformName,
    required List<String?> values,
  }) {
    final configuredCount = values.where((value) => value != null).length;
    if (configuredCount == 0) {
      return false;
    }
    if (configuredCount != values.length) {
      throw ArgumentError(
        '$platformName ad unit IDs must be configured as a complete triplet.',
      );
    }
    return true;
  }
}
