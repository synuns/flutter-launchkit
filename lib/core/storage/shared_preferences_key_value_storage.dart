import 'package:launchkit/core/storage/key_value_storage.dart';
import 'package:launchkit/core/storage/storage_key.dart';
import 'package:launchkit/core/storage/storage_keys.dart';
import 'package:shared_preferences/shared_preferences.dart';

final class SharedPreferencesKeyValueStorage implements KeyValueStorage {
  SharedPreferencesKeyValueStorage({SharedPreferencesAsync? preferences})
    : _preferences = preferences ?? SharedPreferencesAsync();

  final SharedPreferencesAsync _preferences;

  @override
  Future<T?> read<T>(StorageKey<T> key) async {
    final values = await _preferences.getAll(allowList: <String>{key.name});
    return key.decode(values[key.name]);
  }

  @override
  Future<void> write<T>(StorageKey<T> key, T value) async {
    final encodedValue = key.encode(value);
    switch (key.kind) {
      case StorageValueKind.boolean:
        await _preferences.setBool(key.name, encodedValue as bool);
      case StorageValueKind.integer:
        await _preferences.setInt(key.name, encodedValue as int);
      case StorageValueKind.string:
      case StorageValueKind.dateTime:
        await _preferences.setString(key.name, encodedValue as String);
    }
  }

  @override
  Future<void> remove<T>(StorageKey<T> key) async {
    await _preferences.remove(key.name);
  }

  @override
  Future<void> clear() async {
    await _preferences.clear(allowList: StorageKeys.allowList);
  }
}
