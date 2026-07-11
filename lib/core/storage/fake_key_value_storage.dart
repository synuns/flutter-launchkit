import 'package:launchkit/core/storage/memory_key_value_storage.dart';
import 'package:launchkit/core/storage/storage_key.dart';

final class StorageWriteRecord {
  const StorageWriteRecord({required this.keyName, required this.value});

  final String keyName;
  final Object? value;
}

final class FakeKeyValueStorage extends MemoryKeyValueStorage {
  FakeKeyValueStorage({super.initialValues});

  final List<StorageWriteRecord> _writeHistory = <StorageWriteRecord>[];

  List<StorageWriteRecord> get writeHistory =>
      List<StorageWriteRecord>.unmodifiable(_writeHistory);

  @override
  Future<void> write<T>(StorageKey<T> key, T value) async {
    await super.write(key, value);
    _writeHistory.add(StorageWriteRecord(keyName: key.name, value: value));
  }
}
