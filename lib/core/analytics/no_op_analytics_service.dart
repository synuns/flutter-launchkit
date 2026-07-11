import 'package:launchkit/core/analytics/analytics_service.dart';

final class NoOpAnalyticsService implements AnalyticsService {
  const NoOpAnalyticsService();

  @override
  Future<void> initialize() async {}

  @override
  Future<void> logEvent(String name, {Map<String, Object>? parameters}) async {}
}
