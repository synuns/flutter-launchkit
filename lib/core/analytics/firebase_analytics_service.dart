import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:launchkit/core/analytics/analytics_service.dart';

abstract interface class FirebaseAnalyticsBackend {
  Future<void> initialize();

  Future<void> logEvent(String name, {Map<String, Object>? parameters});
}

final class FirebaseAnalyticsService implements AnalyticsService {
  FirebaseAnalyticsService({FirebaseAnalyticsBackend? backend})
    : _backend = backend ?? _PluginFirebaseAnalyticsBackend();

  final FirebaseAnalyticsBackend _backend;
  bool _initialized = false;

  @override
  Future<void> initialize() async {
    if (_initialized) {
      return;
    }
    await _backend.initialize();
    _initialized = true;
  }

  @override
  Future<void> logEvent(String name, {Map<String, Object>? parameters}) async {
    if (!_initialized) {
      throw StateError('Firebase analytics has not been initialized.');
    }
    await _backend.logEvent(name, parameters: parameters);
  }
}

final class _PluginFirebaseAnalyticsBackend
    implements FirebaseAnalyticsBackend {
  FirebaseAnalytics? _analytics;

  @override
  Future<void> initialize() async {
    final analytics = FirebaseAnalytics.instance;
    await analytics.setAnalyticsCollectionEnabled(true);
    _analytics = analytics;
  }

  @override
  Future<void> logEvent(String name, {Map<String, Object>? parameters}) async {
    final analytics = _analytics;
    if (analytics == null) {
      throw StateError('Firebase analytics backend is not initialized.');
    }
    await analytics.logEvent(name: name, parameters: parameters);
  }
}
