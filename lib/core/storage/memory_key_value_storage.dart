import 'package:launchkit/core/storage/key_value_storage.dart';
import 'package:launchkit/core/storage/storage_key.dart';
import 'package:launchkit/core/storage/storage_keys.dart';

class MemoryKeyValueStorage implements KeyValueStorage {
  MemoryKeyValueStorage({Map<String, Object?> initialValues = const {}})
    : _values = Map<String, Object?>.of(initialValues);

  final Map<String, Object?> _values;

  Map<String, Object?> get values => Map<String, Object?>.unmodifiable(_values);

  @override
  Future<T?> read<T>(StorageKey<T> key) async {
    return key.decode(_values[key.name]);
  }

  @override
  Future<void> write<T>(StorageKey<T> key, T value) async {
    _values[key.name] = key.encode(value);
  }

  @override
  Future<void> remove<T>(StorageKey<T> key) async {
    _values.remove(key.name);
  }

  @override
  Future<void> clear() async {
    for (final name in StorageKeys.allowList) {
      _values.remove(name);
    }
  }
}
