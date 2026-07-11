import 'package:launchkit/core/storage/storage_key.dart';

abstract final class StorageKeys {
  static const BoolStorageKey onboardingCompleted = BoolStorageKey(
    'launchkit.onboarding_completed',
  );
  static const StringStorageKey themeMode = StringStorageKey(
    'launchkit.theme_mode',
  );
  static const StringStorageKey locale = StringStorageKey('launchkit.locale');
  static const IntStorageKey completionCount = IntStorageKey(
    'launchkit.completion_count',
  );
  static const DateTimeStorageKey lastInterstitialAt = DateTimeStorageKey(
    'launchkit.last_interstitial_at',
  );
  static const BoolStorageKey cachedPremium = BoolStorageKey(
    'launchkit.cached_premium',
  );
  static const BoolStorageKey developmentPremiumOverride = BoolStorageKey(
    'launchkit.development_premium_override',
  );

  static final Set<String> names = Set<String>.unmodifiable(<String>{
    onboardingCompleted.name,
    themeMode.name,
    locale.name,
    completionCount.name,
    lastInterstitialAt.name,
    cachedPremium.name,
    developmentPremiumOverride.name,
  });

  static final Set<String> allowList = names;
}
