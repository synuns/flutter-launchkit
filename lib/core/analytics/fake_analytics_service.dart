import 'package:launchkit/core/analytics/analytics_service.dart';

final class AnalyticsEventRecord {
  AnalyticsEventRecord({required this.name, Map<String, Object>? parameters})
    : parameters = Map<String, Object>.unmodifiable(
        Map<String, Object>.of(parameters ?? const <String, Object>{}),
      );

  final String name;
  final Map<String, Object> parameters;
}

final class FakeAnalyticsService implements AnalyticsService {
  int _initializationCount = 0;
  final List<AnalyticsEventRecord> _events = <AnalyticsEventRecord>[];

  int get initializationCount => _initializationCount;
  List<AnalyticsEventRecord> get events =>
      List<AnalyticsEventRecord>.unmodifiable(_events);

  @override
  Future<void> initialize() async {
    _initializationCount += 1;
  }

  @override
  Future<void> logEvent(String name, {Map<String, Object>? parameters}) async {
    _events.add(AnalyticsEventRecord(name: name, parameters: parameters));
  }
}
