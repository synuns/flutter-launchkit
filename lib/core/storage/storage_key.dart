enum StorageValueKind { boolean, integer, string, dateTime }

sealed class StorageKey<T> {
  const StorageKey._(this.name);

  final String name;
  StorageValueKind get kind;
  Object encode(T value);
  T? decode(Object? storedValue);

  @override
  String toString() => 'StorageKey<$T>($name, $kind)';
}

final class BoolStorageKey extends StorageKey<bool> {
  const BoolStorageKey(super.name) : super._();

  @override
  StorageValueKind get kind => StorageValueKind.boolean;

  @override
  bool encode(bool value) => value;

  @override
  bool? decode(Object? storedValue) => storedValue is bool ? storedValue : null;
}

final class IntStorageKey extends StorageKey<int> {
  const IntStorageKey(super.name) : super._();

  @override
  StorageValueKind get kind => StorageValueKind.integer;

  @override
  int encode(int value) => value;

  @override
  int? decode(Object? storedValue) => storedValue is int ? storedValue : null;
}

final class StringStorageKey extends StorageKey<String> {
  const StringStorageKey(super.name) : super._();

  @override
  StorageValueKind get kind => StorageValueKind.string;

  @override
  String encode(String value) => value;

  @override
  String? decode(Object? storedValue) =>
      storedValue is String ? storedValue : null;
}

final class DateTimeStorageKey extends StorageKey<DateTime> {
  const DateTimeStorageKey(super.name) : super._();

  @override
  StorageValueKind get kind => StorageValueKind.dateTime;

  @override
  String encode(DateTime value) => value.toIso8601String();

  @override
  DateTime? decode(Object? storedValue) =>
      storedValue is String ? DateTime.tryParse(storedValue) : null;
}
