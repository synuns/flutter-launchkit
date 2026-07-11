import 'dart:async';
import 'dart:ui';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:launchkit/app/app.dart';
import 'package:launchkit/app/config/app_config.dart';
import 'package:launchkit/app/providers.dart';
import 'package:launchkit/app/router/app_router.dart';
import 'package:launchkit/core/ads/ad_providers.dart';
import 'package:launchkit/core/ads/ad_service.dart';
import 'package:launchkit/core/ads/google_mobile_ads_service.dart';
import 'package:launchkit/core/ads/no_op_ad_service.dart';
import 'package:launchkit/core/analytics/analytics_events.dart';
import 'package:launchkit/core/analytics/analytics_service.dart';
import 'package:launchkit/core/analytics/firebase_analytics_service.dart';
import 'package:launchkit/core/analytics/no_op_analytics_service.dart';
import 'package:launchkit/core/crash_reporting/crash_reporter.dart';
import 'package:launchkit/core/crash_reporting/firebase_crash_reporter.dart';
import 'package:launchkit/core/crash_reporting/no_op_crash_reporter.dart';
import 'package:launchkit/core/logging/app_logger.dart';
import 'package:launchkit/core/logging/console_app_logger.dart';
import 'package:launchkit/core/logging/no_op_app_logger.dart';
import 'package:launchkit/core/platform/app_info.dart';
import 'package:launchkit/core/storage/key_value_storage.dart';
import 'package:launchkit/core/storage/memory_key_value_storage.dart';
import 'package:launchkit/core/storage/shared_preferences_key_value_storage.dart';
import 'package:launchkit/core/storage/startup_settings.dart';

enum BootstrapStepOutcome { succeeded, disabled, degraded }

final class BootstrapStepDiagnostic {
  const BootstrapStepDiagnostic({
    required this.name,
    required this.outcome,
    this.error,
    this.stackTrace,
  });

  final String name;
  final BootstrapStepOutcome outcome;
  final Object? error;
  final StackTrace? stackTrace;
}

abstract final class BootstrapSteps {
  static const String storage = 'storage';
  static const String appInfo = 'app_info';
  static const String firebase = 'firebase';
  static const String analytics = 'analytics';
  static const String crashReporting = 'crash_reporting';
  static const String ads = 'ads';
}

final class BootstrapStepRunner {
  BootstrapStepRunner({this.logger = const NoOpAppLogger()});

  final AppLogger logger;
  final List<BootstrapStepDiagnostic> _diagnostics =
      <BootstrapStepDiagnostic>[];

  List<BootstrapStepDiagnostic> get diagnostics =>
      List<BootstrapStepDiagnostic>.unmodifiable(_diagnostics);

  List<BootstrapStepDiagnostic> get degradations =>
      List<BootstrapStepDiagnostic>.unmodifiable(
        _diagnostics.where(
          (BootstrapStepDiagnostic diagnostic) =>
              diagnostic.outcome == BootstrapStepOutcome.degraded,
        ),
      );

  Future<T> initialize<T>({
    required String name,
    required Future<T> Function() initializer,
    required T Function() fallback,
    bool enabled = true,
  }) async {
    if (!enabled) {
      final value = fallback();
      _diagnostics.add(
        BootstrapStepDiagnostic(
          name: name,
          outcome: BootstrapStepOutcome.disabled,
        ),
      );
      return value;
    }

    try {
      final value = await initializer();
      _diagnostics.add(
        BootstrapStepDiagnostic(
          name: name,
          outcome: BootstrapStepOutcome.succeeded,
        ),
      );
      return value;
    } on Object catch (error, stackTrace) {
      _diagnostics.add(
        BootstrapStepDiagnostic(
          name: name,
          outcome: BootstrapStepOutcome.degraded,
          error: error,
          stackTrace: stackTrace,
        ),
      );
      logger.warning(
        'Bootstrap step "$name" degraded.',
        error: error,
        stackTrace: stackTrace,
      );
      return fallback();
    }
  }
}

typedef FirebaseInitializer = Future<void> Function(FirebaseOptions? options);
typedef AnalyticsServiceFactory = AnalyticsService Function();
typedef CrashReporterFactory = CrashReporter Function();

Future<bool> initializeFirebaseStep({
  required BootstrapStepRunner runner,
  required bool enabled,
  FirebaseOptions? options,
  FirebaseInitializer? initializer,
}) {
  final initialize = initializer ?? _initializeDefaultFirebase;
  return runner.initialize<bool>(
    name: BootstrapSteps.firebase,
    enabled: enabled,
    initializer: () async {
      await initialize(options);
      return true;
    },
    fallback: () => false,
  );
}

Future<AnalyticsService> initializeAnalyticsStep({
  required BootstrapStepRunner runner,
  required bool enabled,
  required bool firebaseInitialized,
  AnalyticsServiceFactory? factory,
}) {
  final create = factory ?? () => FirebaseAnalyticsService();
  return runner.initialize<AnalyticsService>(
    name: BootstrapSteps.analytics,
    enabled: enabled && firebaseInitialized,
    initializer: () async {
      final service = create();
      await service.initialize();
      return service;
    },
    fallback: () => const NoOpAnalyticsService(),
  );
}

Future<CrashReporter> initializeCrashReportingStep({
  required BootstrapStepRunner runner,
  required bool enabled,
  required bool firebaseInitialized,
  ActiveCrashReporter? activeReporter,
  CrashReporterFactory? factory,
}) async {
  final create = factory ?? () => FirebaseCrashReporter();
  final reporter = await runner.initialize<CrashReporter>(
    name: BootstrapSteps.crashReporting,
    enabled: enabled && firebaseInitialized,
    initializer: () async {
      final service = create();
      await service.initialize();
      return service;
    },
    fallback: () => const NoOpCrashReporter(),
  );
  activeReporter?.activate(reporter);
  return reporter;
}

Future<void> _initializeDefaultFirebase(FirebaseOptions? options) async {
  await Firebase.initializeApp(options: options);
}

final class ActiveCrashReporter implements CrashReporter {
  ActiveCrashReporter([CrashReporter? initialReporter])
    : _current = initialReporter ?? const NoOpCrashReporter();

  CrashReporter _current;

  CrashReporter get current => _current;

  void activate(CrashReporter reporter) {
    _current = reporter;
  }

  @override
  Future<void> initialize() => _current.initialize();

  @override
  Future<void> recordError(
    Object error,
    StackTrace stackTrace, {
    required bool fatal,
    String? reason,
  }) {
    return _current.recordError(
      error,
      stackTrace,
      fatal: fatal,
      reason: reason,
    );
  }

  @override
  Future<void> recordFlutterError(
    FlutterErrorDetails details, {
    required bool fatal,
  }) {
    return _current.recordFlutterError(details, fatal: fatal);
  }

  @override
  Future<void> crash() => _current.crash();
}

abstract final class BootstrapErrorReasons {
  static const String uncaughtPlatformError = 'uncaught platform error';
  static const String uncaughtZonedError = 'uncaught zoned error';
}

final class GlobalErrorHandlerInstaller {
  GlobalErrorHandlerInstaller(
    this._crashReporter, {
    this._logger = const NoOpAppLogger(),
  });

  final ActiveCrashReporter _crashReporter;
  final AppLogger _logger;
  FlutterExceptionHandler? _previousFlutterHandler;
  ErrorCallback? _previousPlatformHandler;
  bool _installed = false;

  void install() {
    if (_installed) {
      return;
    }
    _previousFlutterHandler = FlutterError.onError;
    _previousPlatformHandler = PlatformDispatcher.instance.onError;
    FlutterError.onError = _handleFlutterError;
    PlatformDispatcher.instance.onError = _handlePlatformError;
    _installed = true;
  }

  void restore() {
    if (!_installed) {
      return;
    }
    FlutterError.onError = _previousFlutterHandler;
    PlatformDispatcher.instance.onError = _previousPlatformHandler;
    _previousFlutterHandler = null;
    _previousPlatformHandler = null;
    _installed = false;
  }

  void handleZonedError(Object error, StackTrace stackTrace) {
    try {
      _logger.error(
        'Uncaught zoned error.',
        error: error,
        stackTrace: stackTrace,
      );
    } on Object {
      // A logger failure must not prevent crash reporting.
    }
    unawaited(
      _recordErrorSafely(
        error,
        stackTrace,
        reason: BootstrapErrorReasons.uncaughtZonedError,
      ),
    );
  }

  void _handleFlutterError(FlutterErrorDetails details) {
    unawaited(_recordFlutterErrorSafely(details));
    final previousHandler = _previousFlutterHandler;
    if (previousHandler == null) {
      FlutterError.presentError(details);
      return;
    }
    previousHandler(details);
  }

  bool _handlePlatformError(Object error, StackTrace stackTrace) {
    unawaited(
      _recordErrorSafely(
        error,
        stackTrace,
        reason: BootstrapErrorReasons.uncaughtPlatformError,
      ),
    );
    final previousHandler = _previousPlatformHandler;
    if (previousHandler != null) {
      try {
        previousHandler(error, stackTrace);
      } on Object catch (handlerError, handlerStackTrace) {
        try {
          _logger.error(
            'The previous platform error handler failed.',
            error: handlerError,
            stackTrace: handlerStackTrace,
          );
        } on Object {
          // A logger failure must not escape the global error callback.
        }
      }
    }
    return true;
  }

  Future<void> _recordFlutterErrorSafely(FlutterErrorDetails details) async {
    try {
      await _crashReporter.recordFlutterError(details, fatal: true);
    } on Object {
      // Reporting failures must not recursively enter a global error handler.
    }
  }

  Future<void> _recordErrorSafely(
    Object error,
    StackTrace stackTrace, {
    required String reason,
  }) async {
    try {
      await _crashReporter.recordError(
        error,
        stackTrace,
        fatal: true,
        reason: reason,
      );
    } on Object {
      // Reporting failures must not recursively enter a global error handler.
    }
  }
}

typedef BootstrapStorageFactory = FutureOr<KeyValueStorage> Function();
typedef BootstrapStartupSettingsLoader =
    FutureOr<StartupSettings> Function(KeyValueStorage storage);
typedef BootstrapAppInfoFactory = FutureOr<AppInfo> Function();
typedef BootstrapAdServiceFactory =
    AdService Function(AppConfig config, AnalyticsService analytics);
typedef BootstrapLoggerFactory = AppLogger Function(AppConfig config);
typedef FlutterAppRunner = void Function(Widget app);
typedef FlutterBindingInitializer = void Function();

final class BootstrapFactories {
  const BootstrapFactories({
    this.storage,
    this.startupSettings,
    this.firebase,
    this.analytics,
    this.crashReporter,
    this.appInfo,
    this.ads,
    this.logger,
  });

  final BootstrapStorageFactory? storage;
  final BootstrapStartupSettingsLoader? startupSettings;
  final FirebaseInitializer? firebase;
  final AnalyticsServiceFactory? analytics;
  final CrashReporterFactory? crashReporter;
  final BootstrapAppInfoFactory? appInfo;
  final BootstrapAdServiceFactory? ads;
  final BootstrapLoggerFactory? logger;
}

final class BootstrapResult {
  BootstrapResult._({
    required this.config,
    required this.logger,
    required this.storage,
    required this.startupSettings,
    required this.firebaseInitialized,
    required this.analytics,
    required this.crashReporter,
    required this.ads,
    required this.appInfo,
    required this.activeCrashReporter,
    required List<BootstrapStepDiagnostic> diagnostics,
    this._errorHandlerInstaller,
  }) : diagnostics = List<BootstrapStepDiagnostic>.unmodifiable(diagnostics);

  final AppConfig config;
  final AppLogger logger;
  final KeyValueStorage storage;
  final StartupSettings startupSettings;
  final bool firebaseInitialized;
  final AnalyticsService analytics;
  final CrashReporter crashReporter;
  final AdService ads;
  final AppInfo appInfo;
  final ActiveCrashReporter activeCrashReporter;
  final List<BootstrapStepDiagnostic> diagnostics;
  final GlobalErrorHandlerInstaller? _errorHandlerInstaller;
  bool _disposed = false;

  List<BootstrapStepDiagnostic> get degradations =>
      List<BootstrapStepDiagnostic>.unmodifiable(
        diagnostics.where(
          (BootstrapStepDiagnostic diagnostic) =>
              diagnostic.outcome == BootstrapStepOutcome.degraded,
        ),
      );

  ProviderContainer createProviderContainer() {
    return ProviderContainer(
      overrides: [
        appConfigProvider.overrideWithValue(config),
        firebaseInitializedProvider.overrideWithValue(firebaseInitialized),
        keyValueStorageProvider.overrideWithValue(storage),
        initialStartupSettingsProvider.overrideWithValue(startupSettings),
        appLoggerProvider.overrideWithValue(logger),
        analyticsServiceProvider.overrideWithValue(analytics),
        crashReporterProvider.overrideWithValue(crashReporter),
        adServiceProvider.overrideWithValue(ads),
        appInfoLoaderProvider.overrideWithValue(_FixedAppInfoLoader(appInfo)),
      ],
    );
  }

  Widget wrapWithProviders(Widget child) {
    return ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(config),
        firebaseInitializedProvider.overrideWithValue(firebaseInitialized),
        keyValueStorageProvider.overrideWithValue(storage),
        initialStartupSettingsProvider.overrideWithValue(startupSettings),
        appLoggerProvider.overrideWithValue(logger),
        analyticsServiceProvider.overrideWithValue(analytics),
        crashReporterProvider.overrideWithValue(crashReporter),
        adServiceProvider.overrideWithValue(ads),
        appInfoLoaderProvider.overrideWithValue(_FixedAppInfoLoader(appInfo)),
      ],
      child: child,
    );
  }

  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _errorHandlerInstaller?.restore();
    try {
      await ads.dispose();
    } catch (error, stackTrace) {
      logger.warning(
        'Failed to dispose the bootstrapped ad service.',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }
}

Future<BootstrapResult> bootstrapApplication({
  required AppConfig config,
  BootstrapFactories factories = const BootstrapFactories(),
  ActiveCrashReporter? activeCrashReporter,
  GlobalErrorHandlerInstaller? errorHandlerInstaller,
  AppLogger? logger,
}) async {
  final selectedLogger = logger ?? _createBootstrapLogger(config, factories);
  final runner = BootstrapStepRunner(logger: selectedLogger);
  final activeReporter = activeCrashReporter ?? ActiveCrashReporter();

  final storageState = await runner.initialize<_BootstrapStorageState>(
    name: BootstrapSteps.storage,
    initializer: () async {
      final storage = await Future<KeyValueStorage>.sync(
        factories.storage ?? SharedPreferencesKeyValueStorage.new,
      );
      final startupSettings = await Future<StartupSettings>.sync(
        () => (factories.startupSettings ?? StartupSettings.load)(storage),
      );
      return _BootstrapStorageState(
        storage: storage,
        startupSettings: startupSettings,
      );
    },
    fallback: () => _BootstrapStorageState(
      storage: MemoryKeyValueStorage(),
      startupSettings: StartupSettings.defaults,
    ),
  );

  final appInfo = await runner.initialize<AppInfo>(
    name: BootstrapSteps.appInfo,
    initializer: () => Future<AppInfo>.sync(
      factories.appInfo ?? PackageInfoAppInfoLoader().load,
    ),
    fallback: () => AppInfo(
      appName: config.displayName,
      packageName: config.applicationId,
      version: 'unknown',
      buildNumber: 'unknown',
    ),
  );

  final firebaseInitialized = await initializeFirebaseStep(
    runner: runner,
    enabled: config.firebaseEnabled,
    options: config.firebaseOptions,
    initializer: factories.firebase,
  );
  final analytics = await initializeAnalyticsStep(
    runner: runner,
    enabled: config.analyticsEnabled,
    firebaseInitialized: firebaseInitialized,
    factory: factories.analytics,
  );
  final crashReporter = await initializeCrashReportingStep(
    runner: runner,
    enabled: config.crashReportingEnabled,
    firebaseInitialized: firebaseInitialized,
    activeReporter: activeReporter,
    factory: factories.crashReporter,
  );

  AdService? attemptedAds;
  final ads = await runner.initialize<AdService>(
    name: BootstrapSteps.ads,
    enabled: config.adsEnabled,
    initializer: () async {
      final service =
          factories.ads?.call(config, analytics) ??
          GoogleMobileAdsService(config: config, analytics: analytics);
      attemptedAds = service;
      await service.initialize();
      return service;
    },
    fallback: () => const NoOpAdService(),
  );
  final failedAds = attemptedAds;
  if (failedAds != null && !identical(failedAds, ads)) {
    try {
      await failedAds.dispose();
    } on Object {
      // A failed SDK initializer receives best-effort cleanup only.
    }
  }

  try {
    await analytics.logEvent(AnalyticsEvents.appOpened);
  } catch (error, stackTrace) {
    selectedLogger.warning(
      'Failed to record the app-open analytics event.',
      error: error,
      stackTrace: stackTrace,
    );
  }

  return BootstrapResult._(
    config: config,
    logger: selectedLogger,
    storage: storageState.storage,
    startupSettings: storageState.startupSettings,
    firebaseInitialized: firebaseInitialized,
    analytics: analytics,
    crashReporter: crashReporter,
    ads: ads,
    appInfo: appInfo,
    activeCrashReporter: activeReporter,
    diagnostics: runner.diagnostics,
    errorHandlerInstaller: errorHandlerInstaller,
  );
}

Future<void> runLaunchKit({
  required AppConfig config,
  BootstrapFactories factories = const BootstrapFactories(),
  FlutterBindingInitializer? initializeBinding,
  FlutterAppRunner? appRunner,
}) {
  final logger = _createBootstrapLogger(config, factories);
  final activeCrashReporter = ActiveCrashReporter();
  final errorHandlerInstaller = GlobalErrorHandlerInstaller(
    activeCrashReporter,
    logger: logger,
  );
  final future = runZonedGuarded<Future<void>>(() async {
    (initializeBinding ?? WidgetsFlutterBinding.ensureInitialized).call();
    errorHandlerInstaller.install();
    final result = await bootstrapApplication(
      config: config,
      factories: factories,
      activeCrashReporter: activeCrashReporter,
      errorHandlerInstaller: errorHandlerInstaller,
      logger: logger,
    );
    (appRunner ?? runApp).call(BootstrappedLaunchKitApp(result: result));
  }, errorHandlerInstaller.handleZonedError);
  return future ?? Future<void>.value();
}

AppLogger _createBootstrapLogger(
  AppConfig config,
  BootstrapFactories factories,
) {
  return factories.logger?.call(config) ??
      (config.isDevelopment
          ? ConsoleAppLogger(minimumLevel: config.logLevel)
          : const NoOpAppLogger());
}

final class BootstrappedLaunchKitApp extends StatefulWidget {
  const BootstrappedLaunchKitApp({required this.result, super.key});

  final BootstrapResult result;

  @override
  State<BootstrappedLaunchKitApp> createState() =>
      _BootstrappedLaunchKitAppState();
}

final class _BootstrappedLaunchKitAppState
    extends State<BootstrappedLaunchKitApp> {
  @override
  void dispose() {
    unawaited(widget.result.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return widget.result.wrapWithProviders(const _RouterLaunchKitApp());
  }
}

final class _RouterLaunchKitApp extends ConsumerWidget {
  const _RouterLaunchKitApp();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return LaunchKitApp(routerConfig: ref.watch(appRouterProvider));
  }
}

final class _BootstrapStorageState {
  const _BootstrapStorageState({
    required this.storage,
    required this.startupSettings,
  });

  final KeyValueStorage storage;
  final StartupSettings startupSettings;
}

final class _FixedAppInfoLoader implements AppInfoLoader {
  const _FixedAppInfoLoader(this.appInfo);

  final AppInfo appInfo;

  @override
  Future<AppInfo> load() async => appInfo;
}
