import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:launchkit/app/providers.dart';
import 'package:launchkit/core/storage/storage_keys.dart';

final NotifierProvider<LocaleController, Locale?> localeControllerProvider =
    NotifierProvider<LocaleController, Locale?>(LocaleController.new);

final class LocaleController extends Notifier<Locale?> {
  static const Set<String> supportedLanguageCodes = <String>{'en', 'ko'};
  Future<void> _persistenceQueue = Future<void>.value();

  @override
  Locale? build() {
    final storedCode = ref.watch(startupSettingsProvider).localeCode;
    return supportedLanguageCodes.contains(storedCode)
        ? Locale(storedCode!)
        : null;
  }

  Future<void> setLocale(Locale? locale) async {
    final languageCode = locale?.languageCode;
    if (languageCode != null &&
        !supportedLanguageCodes.contains(languageCode)) {
      throw ArgumentError.value(locale, 'locale', 'Unsupported locale');
    }

    final normalizedLocale = languageCode == null ? null : Locale(languageCode);
    if (state == normalizedLocale) {
      return;
    }

    state = normalizedLocale;

    final previousPersistence = _persistenceQueue;
    final persistence = _persistAfter(previousPersistence, languageCode);
    _persistenceQueue = persistence;
    await persistence;
  }

  Future<void> _persistAfter(
    Future<void> previousPersistence,
    String? languageCode,
  ) async {
    try {
      await previousPersistence;
    } on Object {
      // The prior caller receives its error; later persistence must continue.
    }

    try {
      final storage = ref.read(keyValueStorageProvider);
      if (languageCode == null) {
        await storage.remove(StorageKeys.locale);
      } else {
        await storage.write(StorageKeys.locale, languageCode);
      }
    } catch (error, stackTrace) {
      await _recordFailure(error, stackTrace);
    }
  }

  Future<void> _recordFailure(Object error, StackTrace stackTrace) async {
    final logger = ref.read(appLoggerProvider);
    logger.error(
      'Failed to persist the selected locale.',
      error: error,
      stackTrace: stackTrace,
    );

    try {
      await ref
          .read(crashReporterProvider)
          .recordError(
            error,
            stackTrace,
            fatal: false,
            reason: 'locale_persistence_failed',
          );
    } catch (reportingError, reportingStackTrace) {
      logger.error(
        'Failed to record a nonfatal locale controller error.',
        error: reportingError,
        stackTrace: reportingStackTrace,
      );
    }
  }
}
