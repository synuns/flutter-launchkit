import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:launchkit/app/config/app_config.dart';
import 'package:launchkit/core/analytics/analytics_service.dart';
import 'package:launchkit/core/analytics/no_op_analytics_service.dart';
import 'package:launchkit/core/crash_reporting/crash_reporter.dart';
import 'package:launchkit/core/crash_reporting/no_op_crash_reporter.dart';
import 'package:launchkit/core/logging/app_logger.dart';
import 'package:launchkit/core/logging/no_op_app_logger.dart';
import 'package:launchkit/core/storage/key_value_storage.dart';
import 'package:launchkit/core/storage/memory_key_value_storage.dart';
import 'package:launchkit/core/storage/startup_settings.dart';

final Provider<AppConfig> appConfigProvider = Provider<AppConfig>(
  (Ref ref) => AppConfig.development(),
);

final Provider<bool> firebaseInitializedProvider = Provider<bool>(
  (Ref ref) => false,
);

final Provider<KeyValueStorage> keyValueStorageProvider =
    Provider<KeyValueStorage>((Ref ref) => MemoryKeyValueStorage());

final Provider<StartupSettings> initialStartupSettingsProvider =
    Provider<StartupSettings>((Ref ref) => StartupSettings.defaults);

final NotifierProvider<StartupSettingsController, StartupSettings>
startupSettingsControllerProvider =
    NotifierProvider<StartupSettingsController, StartupSettings>(
      StartupSettingsController.new,
    );

final Provider<StartupSettings> startupSettingsProvider =
    Provider<StartupSettings>(
      (Ref ref) => ref.watch(startupSettingsControllerProvider),
    );

final Provider<AppLogger> appLoggerProvider = Provider<AppLogger>(
  (Ref ref) => const NoOpAppLogger(),
);

final Provider<AnalyticsService> analyticsServiceProvider =
    Provider<AnalyticsService>((Ref ref) => const NoOpAnalyticsService());

final Provider<CrashReporter> crashReporterProvider = Provider<CrashReporter>(
  (Ref ref) => const NoOpCrashReporter(),
);

final class StartupSettingsController extends Notifier<StartupSettings> {
  @override
  StartupSettings build() => ref.watch(initialStartupSettingsProvider);

  void resetToDefaults() {
    state = StartupSettings.defaults;
  }
}
