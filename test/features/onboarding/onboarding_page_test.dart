import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:launchkit/app/providers.dart';
import 'package:launchkit/core/analytics/analytics_events.dart';
import 'package:launchkit/core/analytics/fake_analytics_service.dart';
import 'package:launchkit/core/storage/fake_key_value_storage.dart';
import 'package:launchkit/core/storage/key_value_storage.dart';
import 'package:launchkit/core/storage/memory_key_value_storage.dart';
import 'package:launchkit/core/storage/startup_settings.dart';
import 'package:launchkit/core/storage/storage_key.dart';
import 'package:launchkit/core/storage/storage_keys.dart';
import 'package:launchkit/features/onboarding/onboarding_controller.dart';
import 'package:launchkit/features/onboarding/onboarding_page.dart';
import 'package:launchkit/l10n/generated/app_localizations.dart';

void main() {
  group('OnboardingPage', () {
    testWidgets('shows all three localized pages with next and back', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_testApp());

      expect(find.text('Welcome to LaunchKit'), findsOneWidget);
      expect(find.text('Start with the useful part'), findsOneWidget);
      expect(find.text('Back'), findsNothing);
      expect(find.bySemanticsLabel('Onboarding, page 1 of 3'), findsOneWidget);

      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();

      expect(find.text('Production seams included'), findsOneWidget);
      expect(find.text('Back'), findsOneWidget);
      expect(find.bySemanticsLabel('Onboarding, page 2 of 3'), findsOneWidget);

      await tester.tap(find.text('Back'));
      await tester.pumpAndSettle();

      expect(find.text('Start with the useful part'), findsOneWidget);

      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();

      expect(find.text('Make it yours'), findsOneWidget);
      expect(find.text('Get started'), findsOneWidget);
      expect(find.text('Next'), findsNothing);
      expect(find.bySemanticsLabel('Onboarding, page 3 of 3'), findsOneWidget);
    });

    testWidgets('uses the generated Korean onboarding catalog', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_testApp(locale: const Locale('ko')));

      expect(find.text('런치킷에 오신 것을 환영해요'), findsOneWidget);
      expect(find.text('유용한 기능부터 시작하세요'), findsOneWidget);
      expect(find.text('설정 건너뛰기'), findsOneWidget);
      expect(find.text('다음'), findsOneWidget);
      expect(find.bySemanticsLabel('온보딩 전체 3페이지 중 1페이지'), findsOneWidget);
    });

    testWidgets('skip completes onboarding and invokes its callback once', (
      WidgetTester tester,
    ) async {
      final storage = FakeKeyValueStorage();
      final analytics = FakeAnalyticsService();
      var callbackCount = 0;

      await tester.pumpWidget(
        _testApp(
          storage: storage,
          analytics: analytics,
          onCompleted: (BuildContext context) {
            callbackCount += 1;
          },
        ),
      );

      await tester.tap(find.text('Skip setup'));
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(OnboardingPage)),
      );
      expect(container.read(onboardingControllerProvider), isTrue);
      expect(await storage.read(StorageKeys.onboardingCompleted), isTrue);
      expect(analytics.events, hasLength(1));
      expect(analytics.events.single.name, AnalyticsEvents.onboardingCompleted);
      expect(callbackCount, 1);
    });

    testWidgets('finish completes onboarding from the third page', (
      WidgetTester tester,
    ) async {
      final storage = FakeKeyValueStorage();
      final analytics = FakeAnalyticsService();
      var callbackCount = 0;

      await tester.pumpWidget(
        _testApp(
          storage: storage,
          analytics: analytics,
          onCompleted: (BuildContext context) async {
            callbackCount += 1;
          },
        ),
      );
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Get started'));
      await tester.pumpAndSettle();

      expect(await storage.read(StorageKeys.onboardingCompleted), isTrue);
      expect(analytics.events, hasLength(1));
      expect(callbackCount, 1);
    });

    testWidgets('ignores another completion tap while one is in flight', (
      WidgetTester tester,
    ) async {
      final storage = _BlockingWriteStorage();
      final analytics = FakeAnalyticsService();
      var callbackCount = 0;

      await tester.pumpWidget(
        _testApp(
          storage: storage,
          analytics: analytics,
          onCompleted: (BuildContext context) {
            callbackCount += 1;
          },
        ),
      );

      await tester.tap(find.text('Skip setup'));
      await tester.tap(find.text('Skip setup'));
      await storage.writeStarted.future;
      storage.releaseWrite();
      await tester.pumpAndSettle();

      expect(analytics.events, hasLength(1));
      expect(callbackCount, 1);
    });

    testWidgets('does not navigate through the callback after unmount', (
      WidgetTester tester,
    ) async {
      final storage = _BlockingWriteStorage();
      var callbackCount = 0;

      await tester.pumpWidget(
        _testApp(
          storage: storage,
          onCompleted: (BuildContext context) {
            callbackCount += 1;
          },
        ),
      );

      await tester.tap(find.text('Skip setup'));
      await storage.writeStarted.future;
      await tester.pumpWidget(const SizedBox.shrink());
      storage.releaseWrite();
      await tester.pumpAndSettle();

      expect(callbackCount, 0);
    });

    testWidgets('disposes its page controller', (WidgetTester tester) async {
      final pageController = _TrackingPageController();

      await tester.pumpWidget(_testApp(pageController: pageController));
      await tester.pumpWidget(const SizedBox.shrink());

      expect(pageController.wasDisposed, isTrue);
    });

    testWidgets('preserves content and controls at high text scaling', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(_testApp(textScaler: const TextScaler.linear(3)));

      expect(find.text('Start with the useful part'), findsOneWidget);
      expect(find.text('Skip setup'), findsOneWidget);
      expect(find.text('Next'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('scrolls to navigate and finish at high text scaling', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final storage = FakeKeyValueStorage();
      final analytics = FakeAnalyticsService();
      var callbackCount = 0;

      await tester.pumpWidget(
        _testApp(
          storage: storage,
          analytics: analytics,
          textScaler: const TextScaler.linear(3),
          onCompleted: (BuildContext context) {
            callbackCount += 1;
          },
        ),
      );

      var nextButton = find.widgetWithText(FilledButton, 'Next');
      final outerScrollable = find.ancestor(
        of: nextButton,
        matching: find.byType(Scrollable),
      );
      expect(outerScrollable, findsOneWidget);
      final scrollableState = tester.state<ScrollableState>(outerScrollable);
      expect(scrollableState.position.maxScrollExtent, greaterThan(0));
      expect(nextButton.hitTestable(), findsNothing);

      await tester.ensureVisible(nextButton);
      await tester.pumpAndSettle();

      expect(scrollableState.position.pixels, greaterThan(0));
      expect(nextButton.hitTestable(), findsOneWidget);
      await tester.tap(nextButton);
      await tester.pumpAndSettle();

      nextButton = find.widgetWithText(FilledButton, 'Next');
      await tester.ensureVisible(nextButton);
      await tester.pumpAndSettle();
      expect(nextButton.hitTestable(), findsOneWidget);
      await tester.tap(nextButton);
      await tester.pumpAndSettle();

      final finishButton = find.widgetWithText(FilledButton, 'Get started');
      await tester.ensureVisible(finishButton);
      await tester.pumpAndSettle();
      expect(finishButton.hitTestable(), findsOneWidget);
      await tester.tap(finishButton);
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(OnboardingPage)),
      );
      expect(container.read(onboardingControllerProvider), isTrue);
      expect(await storage.read(StorageKeys.onboardingCompleted), isTrue);
      expect(analytics.events, hasLength(1));
      expect(callbackCount, 1);
      expect(tester.takeException(), isNull);
    });
  });
}

Widget _testApp({
  Locale locale = const Locale('en'),
  StartupSettings startupSettings = StartupSettings.defaults,
  KeyValueStorage? storage,
  FakeAnalyticsService? analytics,
  FutureOr<void> Function(BuildContext context)? onCompleted,
  PageController? pageController,
  TextScaler textScaler = TextScaler.noScaling,
}) {
  return ProviderScope(
    overrides: [
      startupSettingsProvider.overrideWithValue(startupSettings),
      keyValueStorageProvider.overrideWithValue(
        storage ?? FakeKeyValueStorage(),
      ),
      analyticsServiceProvider.overrideWithValue(
        analytics ?? FakeAnalyticsService(),
      ),
    ],
    child: MaterialApp(
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      builder: (BuildContext context, Widget? child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: textScaler),
          child: child!,
        );
      },
      home: OnboardingPage(
        onCompleted: onCompleted,
        pageController: pageController,
      ),
    ),
  );
}

final class _BlockingWriteStorage extends MemoryKeyValueStorage {
  final Completer<void> writeStarted = Completer<void>();
  final Completer<void> _writeRelease = Completer<void>();

  void releaseWrite() {
    _writeRelease.complete();
  }

  @override
  Future<void> write<T>(StorageKey<T> key, T value) async {
    if (!writeStarted.isCompleted) {
      writeStarted.complete();
    }
    await _writeRelease.future;
    await super.write(key, value);
  }
}

final class _TrackingPageController extends PageController {
  bool wasDisposed = false;

  @override
  void dispose() {
    wasDisposed = true;
    super.dispose();
  }
}
