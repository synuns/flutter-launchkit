import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:launchkit/app/config/app_environment.dart';
import 'package:launchkit/app/providers.dart';
import 'package:launchkit/core/storage/fake_key_value_storage.dart';
import 'package:launchkit/core/storage/memory_key_value_storage.dart';
import 'package:launchkit/core/storage/startup_settings.dart';
import 'package:launchkit/core/storage/storage_key.dart';
import 'package:launchkit/core/storage/storage_keys.dart';

void main() {
  group('StartupSettings.load', () {
    test('uses safe defaults when storage is empty', () async {
      final settings = await StartupSettings.load(MemoryKeyValueStorage());

      expect(settings.onboardingCompleted, isFalse);
      expect(settings.themeMode, StartupSettings.systemThemeMode);
      expect(settings.localeCode, isNull);
      expect(settings.completionCount, 0);
      expect(settings.lastInterstitialAt, isNull);
      expect(settings.cachedPremium, isFalse);
      expect(settings.developmentPremiumOverride, isNull);
    });

    test('restores every persisted startup value', () async {
      final storage = FakeKeyValueStorage();
      final lastInterstitialAt = DateTime.utc(2026, 7, 9, 21, 15);
      await storage.write(StorageKeys.onboardingCompleted, true);
      await storage.write(StorageKeys.themeMode, 'dark');
      await storage.write(StorageKeys.locale, 'ko');
      await storage.write(StorageKeys.completionCount, 9);
      await storage.write(StorageKeys.lastInterstitialAt, lastInterstitialAt);
      await storage.write(StorageKeys.cachedPremium, true);
      await storage.write(StorageKeys.developmentPremiumOverride, false);

      final settings = await StartupSettings.load(storage);

      expect(settings.onboardingCompleted, isTrue);
      expect(settings.themeMode, 'dark');
      expect(settings.localeCode, 'ko');
      expect(settings.completionCount, 9);
      expect(settings.lastInterstitialAt, lastInterstitialAt);
      expect(settings.cachedPremium, isTrue);
      expect(settings.developmentPremiumOverride, isFalse);
    });

    test('replaces invalid semantic values with safe defaults', () async {
      final storage = FakeKeyValueStorage();
      await storage.write(StorageKeys.themeMode, 'sepia');
      await storage.write(StorageKeys.locale, 'invalid');
      await storage.write(StorageKeys.completionCount, -4);

      final settings = await StartupSettings.load(storage);

      expect(settings.themeMode, StartupSettings.systemThemeMode);
      expect(settings.localeCode, isNull);
      expect(settings.completionCount, 0);
    });
  });

  group('StartupSettings.reset', () {
    test(
      'clears app settings, preserves unrelated data, and returns defaults',
      () async {
        const unrelatedKey = StringStorageKey('another_package.key');
        final storage = FakeKeyValueStorage();
        await storage.write(StorageKeys.onboardingCompleted, true);
        await storage.write(StorageKeys.themeMode, 'dark');
        await storage.write(unrelatedKey, 'keep me');

        final settings = await StartupSettings.reset(storage);

        expect(settings.onboardingCompleted, isFalse);
        expect(settings.themeMode, StartupSettings.systemThemeMode);
        expect(await storage.read(StorageKeys.onboardingCompleted), isNull);
        expect(await storage.read(unrelatedKey), 'keep me');
      },
    );
  });

  group('foundation providers', () {
    test('have safe readable defaults before bootstrap overrides them', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(
        container.read(appConfigProvider).environment,
        AppEnvironment.development,
      );
      expect(
        container.read(keyValueStorageProvider),
        isA<MemoryKeyValueStorage>(),
      );
      expect(
        container.read(startupSettingsProvider).onboardingCompleted,
        isFalse,
      );
    });
  });
}
