import 'package:flutter_test/flutter_test.dart';
import 'package:launchkit/app/config/app_log_level.dart';
import 'package:launchkit/core/logging/console_app_logger.dart';
import 'package:launchkit/core/logging/no_op_app_logger.dart';

void main() {
  test(
    'ConsoleAppLogger sends enabled levels and diagnostic values to sink',
    () {
      final entries = <_LogEntry>[];
      final error = StateError('development diagnostic');
      final stackTrace = StackTrace.current;
      final logger = ConsoleAppLogger(
        name: 'LaunchKitTest',
        minimumLevel: AppLogLevel.info,
        writer:
            (
              String message, {
              required int level,
              required String name,
              Object? error,
              StackTrace? stackTrace,
            }) {
              entries.add(
                _LogEntry(
                  message: message,
                  level: level,
                  name: name,
                  error: error,
                  stackTrace: stackTrace,
                ),
              );
            },
      );

      logger.debug('filtered debug');
      logger.info('started');
      logger.warning('degraded');
      logger.error('failed', error: error, stackTrace: stackTrace);

      expect(entries.map((_LogEntry entry) => entry.message), <String>[
        'started',
        'degraded',
        'failed',
      ]);
      expect(entries.map((_LogEntry entry) => entry.level), <int>[
        ConsoleAppLogger.infoLevel,
        ConsoleAppLogger.warningLevel,
        ConsoleAppLogger.errorLevel,
      ]);
      expect(entries.last.name, 'LaunchKitTest');
      expect(entries.last.error, same(error));
      expect(entries.last.stackTrace, same(stackTrace));
    },
  );

  test('NoOpAppLogger silently drops messages and diagnostic values', () {
    const logger = NoOpAppLogger();
    final error = StateError('sensitive diagnostic');
    final stackTrace = StackTrace.current;

    logger.debug('debug', error: error, stackTrace: stackTrace);
    logger.info('info', error: error, stackTrace: stackTrace);
    logger.warning('warning', error: error, stackTrace: stackTrace);
    logger.error('error', error: error, stackTrace: stackTrace);
  });
}

final class _LogEntry {
  const _LogEntry({
    required this.message,
    required this.level,
    required this.name,
    required this.error,
    required this.stackTrace,
  });

  final String message;
  final int level;
  final String name;
  final Object? error;
  final StackTrace? stackTrace;
}
