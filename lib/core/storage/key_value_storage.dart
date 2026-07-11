import 'package:launchkit/core/storage/storage_key.dart';

abstract interface class KeyValueStorage {
  Future<T?> read<T>(StorageKey<T> key);

  Future<void> write<T>(StorageKey<T> key, T value);

  Future<void> remove<T>(StorageKey<T> key);

  Future<void> clear();
}
