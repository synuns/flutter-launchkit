import 'dart:developer' as developer;

import 'package:launchkit/app/config/app_log_level.dart';
import 'package:launchkit/core/logging/app_logger.dart';

typedef AppLogWriter =
    void Function(
      String message, {
      required int level,
      required String name,
      Object? error,
      StackTrace? stackTrace,
    });

final class ConsoleAppLogger implements AppLogger {
  ConsoleAppLogger({
    this.minimumLevel = AppLogLevel.debug,
    this.name = 'LaunchKit',
    AppLogWriter? writer,
  }) : _writer = writer ?? _writeDeveloperLog;

  static const int debugLevel = 500;
  static const int infoLevel = 800;
  static const int warningLevel = 900;
  static const int errorLevel = 1000;

  final AppLogLevel minimumLevel;
  final String name;
  final AppLogWriter _writer;

  @override
  void debug(String message, {Object? error, StackTrace? stackTrace}) {
    _write(
      AppLogLevel.debug,
      debugLevel,
      message,
      error: error,
      stackTrace: stackTrace,
    );
  }

  @override
  void info(String message, {Object? error, StackTrace? stackTrace}) {
    _write(
      AppLogLevel.info,
      infoLevel,
      message,
      error: error,
      stackTrace: stackTrace,
    );
  }

  @override
  void warning(String message, {Object? error, StackTrace? stackTrace}) {
    _write(
      AppLogLevel.warning,
      warningLevel,
      message,
      error: error,
      stackTrace: stackTrace,
    );
  }

  @override
  void error(String message, {Object? error, StackTrace? stackTrace}) {
    _write(
      AppLogLevel.error,
      errorLevel,
      message,
      error: error,
      stackTrace: stackTrace,
    );
  }

  void _write(
    AppLogLevel messageLevel,
    int developerLevel,
    String message, {
    Object? error,
    StackTrace? stackTrace,
  }) {
    if (!_isEnabled(messageLevel)) {
      return;
    }
    _writer(
      message,
      level: developerLevel,
      name: name,
      error: error,
      stackTrace: stackTrace,
    );
  }

  bool _isEnabled(AppLogLevel messageLevel) {
    return minimumLevel != AppLogLevel.off &&
        messageLevel.index >= minimumLevel.index;
  }

  static void _writeDeveloperLog(
    String message, {
    required int level,
    required String name,
    Object? error,
    StackTrace? stackTrace,
  }) {
    developer.log(
      message,
      level: level,
      name: name,
      error: error,
      stackTrace: stackTrace,
    );
  }
}
