import 'package:firebase_core/firebase_core.dart';
import 'package:launchkit/app/bootstrap.dart';
import 'package:launchkit/app/config/app_config.dart';

AppConfig productionAppConfig({
  bool firebaseEnabled = const bool.fromEnvironment(
    'LAUNCHKIT_FIREBASE_ENABLED',
  ),
  FirebaseOptions? firebaseOptions,
  String firebaseApiKey = const String.fromEnvironment(
    'LAUNCHKIT_FIREBASE_API_KEY',
  ),
  String firebaseAppId = const String.fromEnvironment(
    'LAUNCHKIT_FIREBASE_APP_ID',
  ),
  String firebaseMessagingSenderId = const String.fromEnvironment(
    'LAUNCHKIT_FIREBASE_MESSAGING_SENDER_ID',
  ),
  String firebaseProjectId = const String.fromEnvironment(
    'LAUNCHKIT_FIREBASE_PROJECT_ID',
  ),
  String firebaseStorageBucket = const String.fromEnvironment(
    'LAUNCHKIT_FIREBASE_STORAGE_BUCKET',
  ),
  String firebaseMeasurementId = const String.fromEnvironment(
    'LAUNCHKIT_FIREBASE_MEASUREMENT_ID',
  ),
  String firebaseIosBundleId = const String.fromEnvironment(
    'LAUNCHKIT_FIREBASE_IOS_BUNDLE_ID',
  ),
  bool analyticsEnabled = const bool.fromEnvironment(
    'LAUNCHKIT_ANALYTICS_ENABLED',
  ),
  bool crashReportingEnabled = const bool.fromEnvironment(
    'LAUNCHKIT_CRASH_REPORTING_ENABLED',
  ),
  bool adsEnabled = const bool.fromEnvironment('LAUNCHKIT_ADS_ENABLED'),
  bool billingEnabled = const bool.fromEnvironment('LAUNCHKIT_BILLING_ENABLED'),
  bool localizationEnabled = true,
  String premiumProductId = const String.fromEnvironment(
    'LAUNCHKIT_PREMIUM_PRODUCT_ID',
  ),
  String androidBannerAdUnitId = const String.fromEnvironment(
    'LAUNCHKIT_ANDROID_BANNER_AD_UNIT_ID',
  ),
  String androidInterstitialAdUnitId = const String.fromEnvironment(
    'LAUNCHKIT_ANDROID_INTERSTITIAL_AD_UNIT_ID',
  ),
  String androidRewardedAdUnitId = const String.fromEnvironment(
    'LAUNCHKIT_ANDROID_REWARDED_AD_UNIT_ID',
  ),
  String iosBannerAdUnitId = const String.fromEnvironment(
    'LAUNCHKIT_IOS_BANNER_AD_UNIT_ID',
  ),
  String iosInterstitialAdUnitId = const String.fromEnvironment(
    'LAUNCHKIT_IOS_INTERSTITIAL_AD_UNIT_ID',
  ),
  String iosRewardedAdUnitId = const String.fromEnvironment(
    'LAUNCHKIT_IOS_REWARDED_AD_UNIT_ID',
  ),
}) {
  return AppConfig.production(
    firebaseEnabled: firebaseEnabled,
    firebaseOptions:
        firebaseOptions ??
        _firebaseOptionsFromValues(
          apiKey: firebaseApiKey,
          appId: firebaseAppId,
          messagingSenderId: firebaseMessagingSenderId,
          projectId: firebaseProjectId,
          storageBucket: firebaseStorageBucket,
          measurementId: firebaseMeasurementId,
          iosBundleId: firebaseIosBundleId,
        ),
    analyticsEnabled: analyticsEnabled,
    crashReportingEnabled: crashReportingEnabled,
    adsEnabled: adsEnabled,
    billingEnabled: billingEnabled,
    localizationEnabled: localizationEnabled,
    premiumProductId: _optionalValue(premiumProductId),
    androidBannerAdUnitId: _optionalValue(androidBannerAdUnitId),
    androidInterstitialAdUnitId: _optionalValue(androidInterstitialAdUnitId),
    androidRewardedAdUnitId: _optionalValue(androidRewardedAdUnitId),
    iosBannerAdUnitId: _optionalValue(iosBannerAdUnitId),
    iosInterstitialAdUnitId: _optionalValue(iosInterstitialAdUnitId),
    iosRewardedAdUnitId: _optionalValue(iosRewardedAdUnitId),
  );
}

FirebaseOptions? _firebaseOptionsFromValues({
  required String apiKey,
  required String appId,
  required String messagingSenderId,
  required String projectId,
  required String storageBucket,
  required String measurementId,
  required String iosBundleId,
}) {
  final requiredValues = <String, String>{
    'LAUNCHKIT_FIREBASE_API_KEY': apiKey.trim(),
    'LAUNCHKIT_FIREBASE_APP_ID': appId.trim(),
    'LAUNCHKIT_FIREBASE_MESSAGING_SENDER_ID': messagingSenderId.trim(),
    'LAUNCHKIT_FIREBASE_PROJECT_ID': projectId.trim(),
  };
  final hasAnyOptionalValue = <String>[
    storageBucket,
    measurementId,
    iosBundleId,
  ].any((value) => value.trim().isNotEmpty);
  if (requiredValues.values.every((value) => value.isEmpty) &&
      !hasAnyOptionalValue) {
    return null;
  }
  final missing = requiredValues.entries
      .where((entry) => entry.value.isEmpty)
      .map((entry) => entry.key)
      .toList(growable: false);
  if (missing.isNotEmpty) {
    throw ArgumentError(
      'Firebase build configuration is incomplete. Missing: '
      '${missing.join(', ')}.',
    );
  }
  return FirebaseOptions(
    apiKey: requiredValues['LAUNCHKIT_FIREBASE_API_KEY']!,
    appId: requiredValues['LAUNCHKIT_FIREBASE_APP_ID']!,
    messagingSenderId:
        requiredValues['LAUNCHKIT_FIREBASE_MESSAGING_SENDER_ID']!,
    projectId: requiredValues['LAUNCHKIT_FIREBASE_PROJECT_ID']!,
    storageBucket: _optionalValue(storageBucket),
    measurementId: _optionalValue(measurementId),
    iosBundleId: _optionalValue(iosBundleId),
  );
}

String? _optionalValue(String value) {
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

Future<void> runProductionApp({
  BootstrapFactories factories = const BootstrapFactories(),
  FlutterBindingInitializer? initializeBinding,
  FlutterAppRunner? appRunner,
}) {
  return runLaunchKit(
    config: productionAppConfig(),
    factories: factories,
    initializeBinding: initializeBinding,
    appRunner: appRunner,
  );
}

Future<void> main() => runProductionApp();
