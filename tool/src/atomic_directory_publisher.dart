import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

final class AtomicDirectoryPublishException implements Exception {
  const AtomicDirectoryPublishException({
    required this.message,
    required this.errorCode,
    required this.targetExists,
  });

  final String message;
  final int errorCode;
  final bool targetExists;

  @override
  String toString() => message;
}

/// Atomically renames [source] to [target] without replacing any entity at
/// [target]. Both paths must be on the same filesystem.
void atomicRenameDirectoryNoReplace(Directory source, Directory target) {
  if (Platform.isMacOS) {
    _renameOnMacOs(source.path, target.path);
    return;
  }
  if (Platform.isLinux) {
    _renameOnLinux(source.path, target.path);
    return;
  }
  if (Platform.isWindows) {
    _renameOnWindows(source.path, target.path);
    return;
  }
  throw AtomicDirectoryPublishException(
    message:
        'Atomic no-replace directory publication is unsupported on '
        '${Platform.operatingSystem}.',
    errorCode: -1,
    targetExists: false,
  );
}

typedef _RenamexNpNative =
    Int32 Function(Pointer<Utf8> source, Pointer<Utf8> target, Uint32 flags);
typedef _RenamexNpDart =
    int Function(Pointer<Utf8> source, Pointer<Utf8> target, int flags);
typedef _ErrnoPointerNative = Pointer<Int32> Function();
typedef _ErrnoPointerDart = Pointer<Int32> Function();

void _renameOnMacOs(String source, String target) {
  const renameExclusive = 0x00000004;
  final library = DynamicLibrary.process();
  late final _RenamexNpDart renameExclusiveDirectory;
  late final _ErrnoPointerDart errnoPointer;
  try {
    renameExclusiveDirectory = library
        .lookupFunction<_RenamexNpNative, _RenamexNpDart>('renamex_np');
    errnoPointer = library
        .lookupFunction<_ErrnoPointerNative, _ErrnoPointerDart>('__error');
  } on ArgumentError catch (error) {
    throw AtomicDirectoryPublishException(
      message: 'macOS atomic rename primitive is unavailable: $error',
      errorCode: -1,
      targetExists: false,
    );
  }

  final sourcePointer = source.toNativeUtf8();
  final targetPointer = target.toNativeUtf8();
  try {
    if (renameExclusiveDirectory(
          sourcePointer,
          targetPointer,
          renameExclusive,
        ) ==
        0) {
      return;
    }
    final errorCode = errnoPointer().value;
    throw AtomicDirectoryPublishException(
      message: 'renamex_np failed with errno $errorCode.',
      errorCode: errorCode,
      targetExists: errorCode == 17,
    );
  } finally {
    malloc.free(sourcePointer);
    malloc.free(targetPointer);
  }
}

typedef _RenameAt2Native =
    Int32 Function(
      Int32 oldDirectory,
      Pointer<Utf8> source,
      Int32 newDirectory,
      Pointer<Utf8> target,
      Uint32 flags,
    );
typedef _RenameAt2Dart =
    int Function(
      int oldDirectory,
      Pointer<Utf8> source,
      int newDirectory,
      Pointer<Utf8> target,
      int flags,
    );

void _renameOnLinux(String source, String target) {
  const atCurrentWorkingDirectory = -100;
  const renameNoReplace = 1;
  final library = DynamicLibrary.process();
  late final _RenameAt2Dart renameNoReplaceDirectory;
  late final _ErrnoPointerDart errnoPointer;
  try {
    renameNoReplaceDirectory = library
        .lookupFunction<_RenameAt2Native, _RenameAt2Dart>('renameat2');
    errnoPointer = library
        .lookupFunction<_ErrnoPointerNative, _ErrnoPointerDart>(
          '__errno_location',
        );
  } on ArgumentError catch (error) {
    throw AtomicDirectoryPublishException(
      message: 'Linux atomic rename primitive is unavailable: $error',
      errorCode: -1,
      targetExists: false,
    );
  }

  final sourcePointer = source.toNativeUtf8();
  final targetPointer = target.toNativeUtf8();
  try {
    if (renameNoReplaceDirectory(
          atCurrentWorkingDirectory,
          sourcePointer,
          atCurrentWorkingDirectory,
          targetPointer,
          renameNoReplace,
        ) ==
        0) {
      return;
    }
    final errorCode = errnoPointer().value;
    throw AtomicDirectoryPublishException(
      message: 'renameat2 failed with errno $errorCode.',
      errorCode: errorCode,
      targetExists: errorCode == 17,
    );
  } finally {
    malloc.free(sourcePointer);
    malloc.free(targetPointer);
  }
}

typedef _MoveFileExWNative =
    Int32 Function(Pointer<Utf16> source, Pointer<Utf16> target, Uint32 flags);
typedef _MoveFileExWDart =
    int Function(Pointer<Utf16> source, Pointer<Utf16> target, int flags);
typedef _GetLastErrorNative = Uint32 Function();
typedef _GetLastErrorDart = int Function();

void _renameOnWindows(String source, String target) {
  late final _MoveFileExWDart moveFile;
  late final _GetLastErrorDart getLastError;
  try {
    final kernel32 = DynamicLibrary.open('kernel32.dll');
    moveFile = kernel32.lookupFunction<_MoveFileExWNative, _MoveFileExWDart>(
      'MoveFileExW',
    );
    getLastError = kernel32
        .lookupFunction<_GetLastErrorNative, _GetLastErrorDart>('GetLastError');
  } on ArgumentError catch (error) {
    throw AtomicDirectoryPublishException(
      message: 'Windows atomic move primitive is unavailable: $error',
      errorCode: -1,
      targetExists: false,
    );
  }
  final sourcePointer = source.toNativeUtf16();
  final targetPointer = target.toNativeUtf16();
  try {
    if (moveFile(sourcePointer, targetPointer, 0) != 0) {
      return;
    }
    final errorCode = getLastError();
    throw AtomicDirectoryPublishException(
      message: 'MoveFileExW failed with Win32 error $errorCode.',
      errorCode: errorCode,
      targetExists: errorCode == 80 || errorCode == 183,
    );
  } finally {
    malloc.free(sourcePointer);
    malloc.free(targetPointer);
  }
}
