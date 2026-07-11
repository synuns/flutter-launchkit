import 'package:flutter_test/flutter_test.dart';
import 'package:launchkit/core/analytics/analytics_events.dart';
import 'package:launchkit/core/analytics/fake_analytics_service.dart';
import 'package:launchkit/core/analytics/firebase_analytics_service.dart';
import 'package:launchkit/core/analytics/no_op_analytics_service.dart';

void main() {
  group('AnalyticsEvents', () {
    test('centralizes every required event name', () {
      expect(AnalyticsEvents.values, <String>{
        'app_opened',
        'onboarding_completed',
        'settings_opened',
        'theme_changed',
        'premium_page_viewed',
        'purchase_started',
        'purchase_completed',
        'ad_impression',
        'rewarded_ad_completed',
        'example_action_completed',
      });
    });

    test('centralizes non-PII parameter names used by app flows', () {
      expect(AnalyticsParameters.themeMode, 'theme_mode');
      expect(AnalyticsParameters.source, 'source');
      expect(AnalyticsParameters.productId, 'product_id');
      expect(AnalyticsParameters.adFormat, 'ad_format');
      expect(AnalyticsParameters.placement, 'placement');
      expect(AnalyticsParameters.rewardType, 'reward_type');
      expect(AnalyticsParameters.completionCount, 'completion_count');
    });
  });

  group('FakeAnalyticsService', () {
    test('counts initialization requests', () async {
      final service = FakeAnalyticsService();

      await service.initialize();
      await service.initialize();

      expect(service.initializationCount, 2);
    });

    test('captures immutable event and parameter snapshots', () async {
      final service = FakeAnalyticsService();
      final parameters = <String, Object>{
        AnalyticsParameters.themeMode: 'dark',
      };

      await service.logEvent(
        AnalyticsEvents.themeChanged,
        parameters: parameters,
      );
      parameters[AnalyticsParameters.themeMode] = 'light';

      expect(service.events, hasLength(1));
      expect(service.events.single.name, AnalyticsEvents.themeChanged);
      expect(service.events.single.parameters, <String, Object>{
        AnalyticsParameters.themeMode: 'dark',
      });
      expect(
        () => service.events.add(service.events.single),
        throwsUnsupportedError,
      );
      expect(
        () => service.events.single.parameters['new_key'] = 'new_value',
        throwsUnsupportedError,
      );
    });

    test(
      'captures an empty immutable map when parameters are omitted',
      () async {
        final service = FakeAnalyticsService();

        await service.logEvent(AnalyticsEvents.appOpened);

        expect(service.events.single.parameters, isEmpty);
        expect(
          () => service.events.single.parameters['new_key'] = 'new_value',
          throwsUnsupportedError,
        );
      },
    );
  });

  test('NoOpAnalyticsService completes without side effects', () async {
    const service = NoOpAnalyticsService();

    await service.initialize();
    await service.logEvent(
      AnalyticsEvents.appOpened,
      parameters: const <String, Object>{AnalyticsParameters.source: 'test'},
    );
  });

  group('FirebaseAnalyticsService', () {
    test('does not delegate events after initialization fails', () async {
      final failure = StateError('analytics unavailable');
      final backend = _FakeFirebaseAnalyticsBackend(
        initializationFailure: failure,
      );
      final service = FirebaseAnalyticsService(backend: backend);

      await expectLater(service.initialize(), throwsA(same(failure)));
      await expectLater(
        service.logEvent(AnalyticsEvents.appOpened),
        throwsStateError,
      );

      expect(backend.initializationCount, 1);
      expect(backend.events, isEmpty);
    });

    test('delegates only after successful initialization', () async {
      final backend = _FakeFirebaseAnalyticsBackend();
      final service = FirebaseAnalyticsService(backend: backend);

      await expectLater(
        service.logEvent(AnalyticsEvents.appOpened),
        throwsStateError,
      );
      await service.initialize();
      await service.initialize();
      await service.logEvent(
        AnalyticsEvents.appOpened,
        parameters: const <String, Object>{
          AnalyticsParameters.source: 'bootstrap',
        },
      );

      expect(backend.initializationCount, 1);
      expect(backend.events, <String>[AnalyticsEvents.appOpened]);
    });
  });
}

final class _FakeFirebaseAnalyticsBackend implements FirebaseAnalyticsBackend {
  _FakeFirebaseAnalyticsBackend({this.initializationFailure});

  final Object? initializationFailure;
  int initializationCount = 0;
  final List<String> events = <String>[];

  @override
  Future<void> initialize() async {
    initializationCount += 1;
    final failure = initializationFailure;
    if (failure != null) {
      throw failure;
    }
  }

  @override
  Future<void> logEvent(String name, {Map<String, Object>? parameters}) async {
    events.add(name);
  }
}
