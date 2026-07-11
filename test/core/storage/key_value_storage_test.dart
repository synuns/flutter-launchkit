import 'package:flutter_test/flutter_test.dart';
import 'package:launchkit/core/storage/fake_key_value_storage.dart';
import 'package:launchkit/core/storage/key_value_storage.dart';
import 'package:launchkit/core/storage/memory_key_value_storage.dart';
import 'package:launchkit/core/storage/shared_preferences_key_value_storage.dart';
import 'package:launchkit/core/storage/storage_key.dart';
import 'package:launchkit/core/storage/storage_keys.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  group('MemoryKeyValueStorage', () {
    late KeyValueStorage storage;

    setUp(() {
      storage = MemoryKeyValueStorage();
    });

    test('round-trips each supported value kind', () async {
      final lastInterstitialAt = DateTime.utc(2026, 7, 10, 8, 30);

      await storage.write(StorageKeys.onboardingCompleted, true);
      await storage.write(StorageKeys.completionCount, 12);
      await storage.write(StorageKeys.themeMode, 'dark');
      await storage.write(StorageKeys.lastInterstitialAt, lastInterstitialAt);

      expect(await storage.read(StorageKeys.onboardingCompleted), isTrue);
      expect(await storage.read(StorageKeys.completionCount), 12);
      expect(await storage.read(StorageKeys.themeMode), 'dark');
      expect(
        await storage.read(StorageKeys.lastInterstitialAt),
        lastInterstitialAt,
      );
    });

    test('returns null for an absent key', () async {
      expect(await storage.read(StorageKeys.locale), isNull);
    });

    test('removes a single typed key', () async {
      await storage.write(StorageKeys.cachedPremium, true);

      await storage.remove(StorageKeys.cachedPremium);

      expect(await storage.read(StorageKeys.cachedPremium), isNull);
    });

    test('clear removes only centralized allow-listed keys', () async {
      const unrelatedKey = StringStorageKey('another_package.key');
      await storage.write(StorageKeys.themeMode, 'light');
      await storage.write(unrelatedKey, 'keep me');

      await storage.clear();

      expect(await storage.read(StorageKeys.themeMode), isNull);
      expect(await storage.read(unrelatedKey), 'keep me');
    });

    test('returns null instead of throwing for a wrong stored type', () async {
      const stringKey = StringStorageKey('same.key');
      const integerKey = IntStorageKey('same.key');
      await storage.write(stringKey, 'not an integer');

      expect(await storage.read(integerKey), isNull);
    });
  });

  group('StorageKey codecs', () {
    test('couple every codec to its value type', () {
      const StorageKey<bool> boolKey = BoolStorageKey('bool.key');
      const StorageKey<int> intKey = IntStorageKey('int.key');
      const StorageKey<String> stringKey = StringStorageKey('string.key');
      const StorageKey<DateTime> dateTimeKey = DateTimeStorageKey(
        'date_time.key',
      );
      final dateTime = DateTime.utc(2026, 7, 10, 10, 30);

      expect(boolKey.encode(true), true);
      expect(boolKey.decode(true), true);
      expect(intKey.encode(42), 42);
      expect(intKey.decode(42), 42);
      expect(stringKey.encode('value'), 'value');
      expect(stringKey.decode('value'), 'value');
      expect(dateTimeKey.decode(dateTimeKey.encode(dateTime)), dateTime);
    });

    test('invalid date-time text decodes to null', () {
      expect(StorageKeys.lastInterstitialAt.decode('not-a-date'), isNull);
    });
  });

  group('StorageKeys', () {
    test('has one unique allow-listed name for every startup value', () {
      expect(StorageKeys.names, hasLength(7));
      expect(StorageKeys.names.toSet(), hasLength(StorageKeys.names.length));
    });
  });

  group('SharedPreferencesKeyValueStorage', () {
    late SharedPreferencesAsync preferences;
    late SharedPreferencesKeyValueStorage storage;

    void initializeStorage([Map<String, Object> values = const {}]) {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.withData(values);
      preferences = SharedPreferencesAsync();
      storage = SharedPreferencesKeyValueStorage(preferences: preferences);
    }

    setUp(initializeStorage);

    test('round-trips bool, int, string, and date-time values', () async {
      final lastInterstitialAt = DateTime.utc(2026, 7, 10, 11, 45);

      await storage.write(StorageKeys.onboardingCompleted, true);
      await storage.write(StorageKeys.completionCount, 8);
      await storage.write(StorageKeys.themeMode, 'dark');
      await storage.write(StorageKeys.lastInterstitialAt, lastInterstitialAt);

      expect(
        await preferences.getBool(StorageKeys.onboardingCompleted.name),
        isTrue,
      );
      expect(await preferences.getInt(StorageKeys.completionCount.name), 8);
      expect(await preferences.getString(StorageKeys.themeMode.name), 'dark');
      expect(
        await preferences.getString(StorageKeys.lastInterstitialAt.name),
        lastInterstitialAt.toIso8601String(),
      );
      expect(await storage.read(StorageKeys.onboardingCompleted), isTrue);
      expect(await storage.read(StorageKeys.completionCount), 8);
      expect(await storage.read(StorageKeys.themeMode), 'dark');
      expect(
        await storage.read(StorageKeys.lastInterstitialAt),
        lastInterstitialAt,
      );
    });

    test('returns null for a corrupt stored type', () async {
      initializeStorage(<String, Object>{
        StorageKeys.completionCount.name: 'not-an-int',
      });

      expect(await storage.read(StorageKeys.completionCount), isNull);
    });

    test('removes the requested key', () async {
      await storage.write(StorageKeys.cachedPremium, true);

      await storage.remove(StorageKeys.cachedPremium);

      expect(await storage.read(StorageKeys.cachedPremium), isNull);
      expect(
        await preferences.containsKey(StorageKeys.cachedPremium.name),
        isFalse,
      );
    });

    test('clear removes exactly the centralized allow-list', () async {
      initializeStorage(<String, Object>{
        for (final name in StorageKeys.allowList) name: 'app-data',
        'another_package.key': 'keep me',
        'launchkit.not_registered': 'keep this too',
      });

      await storage.clear();

      expect(await preferences.getAll(), <String, Object>{
        'another_package.key': 'keep me',
        'launchkit.not_registered': 'keep this too',
      });
    });
  });

  group('FakeKeyValueStorage', () {
    test('records typed write history in order', () async {
      final storage = FakeKeyValueStorage();

      await storage.write(StorageKeys.themeMode, 'dark');
      await storage.write(StorageKeys.completionCount, 4);

      expect(storage.writeHistory, hasLength(2));
      expect(storage.writeHistory[0].keyName, StorageKeys.themeMode.name);
      expect(storage.writeHistory[0].value, 'dark');
      expect(storage.writeHistory[1].keyName, StorageKeys.completionCount.name);
      expect(storage.writeHistory[1].value, 4);
    });
  });
}
