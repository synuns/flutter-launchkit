import 'package:launchkit/core/storage/key_value_storage.dart';
import 'package:launchkit/core/storage/storage_keys.dart';

final class StartupSettings {
  const StartupSettings({
    this.onboardingCompleted = false,
    this.themeMode = systemThemeMode,
    this.localeCode,
    this.completionCount = 0,
    this.lastInterstitialAt,
    this.cachedPremium = false,
    this.developmentPremiumOverride,
  });

  static const String systemThemeMode = 'system';
  static const Set<String> supportedThemeModes = <String>{
    systemThemeMode,
    'light',
    'dark',
  };
  static const Set<String> supportedLocaleCodes = <String>{'en', 'ko'};
  static const StartupSettings defaults = StartupSettings();

  final bool onboardingCompleted;
  final String themeMode;
  final String? localeCode;
  final int completionCount;
  final DateTime? lastInterstitialAt;
  final bool cachedPremium;
  final bool? developmentPremiumOverride;

  static Future<StartupSettings> load(KeyValueStorage storage) async {
    final (
      onboardingCompleted,
      storedThemeMode,
      storedLocaleCode,
      storedCompletionCount,
      lastInterstitialAt,
      cachedPremium,
      developmentPremiumOverride,
    ) = await (
      storage.read(StorageKeys.onboardingCompleted),
      storage.read(StorageKeys.themeMode),
      storage.read(StorageKeys.locale),
      storage.read(StorageKeys.completionCount),
      storage.read(StorageKeys.lastInterstitialAt),
      storage.read(StorageKeys.cachedPremium),
      storage.read(StorageKeys.developmentPremiumOverride),
    ).wait;

    return StartupSettings(
      onboardingCompleted: onboardingCompleted ?? false,
      themeMode: supportedThemeModes.contains(storedThemeMode)
          ? storedThemeMode!
          : systemThemeMode,
      localeCode: supportedLocaleCodes.contains(storedLocaleCode)
          ? storedLocaleCode
          : null,
      completionCount:
          storedCompletionCount != null && storedCompletionCount >= 0
          ? storedCompletionCount
          : 0,
      lastInterstitialAt: lastInterstitialAt,
      cachedPremium: cachedPremium ?? false,
      developmentPremiumOverride: developmentPremiumOverride,
    );
  }

  static Future<StartupSettings> reset(KeyValueStorage storage) async {
    await storage.clear();
    return load(storage);
  }
}
