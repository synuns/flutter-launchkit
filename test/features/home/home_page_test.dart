import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:launchkit/app/providers.dart';
import 'package:launchkit/core/ads/ad_models.dart';
import 'package:launchkit/core/ads/ad_providers.dart';
import 'package:launchkit/core/ads/ad_service.dart';
import 'package:launchkit/core/ads/fake_ad_service.dart';
import 'package:launchkit/core/ads/no_op_ad_service.dart';
import 'package:launchkit/core/ads/stable_banner_ad.dart';
import 'package:launchkit/core/analytics/analytics_service.dart';
import 'package:launchkit/core/analytics/fake_analytics_service.dart';
import 'package:launchkit/core/storage/fake_key_value_storage.dart';
import 'package:launchkit/core/storage/key_value_storage.dart';
import 'package:launchkit/core/storage/memory_key_value_storage.dart';
import 'package:launchkit/core/storage/startup_settings.dart';
import 'package:launchkit/core/storage/storage_key.dart';
import 'package:launchkit/core/storage/storage_keys.dart';
import 'package:launchkit/core/widgets/app_button.dart';
import 'package:launchkit/features/home/home_controller.dart';
import 'package:launchkit/features/home/home_page.dart';
import 'package:launchkit/features/home/home_state.dart';
import 'package:launchkit/features/premium/premium_controller.dart';
import 'package:launchkit/l10n/generated/app_localizations.dart';

void main() {
  group('HomePage', () {
    testWidgets('shows localized content, restored count, and action', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(startupSettings: const StartupSettings(completionCount: 4)),
      );

      expect(find.text('Workbench'), findsOneWidget);
      expect(find.text('Ready to build'), findsOneWidget);
      expect(find.text('Completion tracker'), findsOneWidget);
      expect(find.text('4 actions completed'), findsOneWidget);
      expect(find.text('Complete action'), findsOneWidget);
      expect(find.text('Free plan'), findsOneWidget);
    });

    testWidgets('completes an action and shows localized success', (
      WidgetTester tester,
    ) async {
      final storage = FakeKeyValueStorage();
      final analytics = FakeAnalyticsService();
      await tester.pumpWidget(_host(storage: storage, analytics: analytics));

      await tester.tap(find.byKey(HomePage.actionButtonKey));
      await tester.pumpAndSettle();

      expect(find.text('1 action completed'), findsOneWidget);
      expect(find.text('Action completed'), findsOneWidget);
      expect(await storage.read(StorageKeys.completionCount), 1);
      expect(analytics.events, hasLength(1));
    });

    testWidgets('reflects effective premium state', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(isPremium: true));

      expect(find.text('Premium active'), findsOneWidget);
      expect(find.text('Free plan'), findsNothing);
    });

    testWidgets('invokes the settings callback from its accessible action', (
      WidgetTester tester,
    ) async {
      var callbackCount = 0;
      await tester.pumpWidget(
        _host(
          onOpenSettings: (BuildContext context) {
            expect(context.mounted, isTrue);
            callbackCount += 1;
          },
        ),
      );

      expect(find.bySemanticsLabel('Open app settings'), findsOneWidget);
      await tester.tap(find.byKey(HomePage.settingsButtonKey));
      await tester.pump();

      expect(callbackCount, 1);
    });

    testWidgets('hosts loading, loaded, and failed banner states stably', (
      WidgetTester tester,
    ) async {
      final handle = FakeBannerAdHandle(
        height: 52,
        child: const Text('test banner'),
      );
      final ads = _BannerAdService(handle);

      await tester.pumpWidget(_host(ads: ads));

      expect(ads.createdPlacements, <String>[HomePage.bannerPlacement]);
      expect(find.byKey(StableBannerAd.slotKey), findsOneWidget);
      expect(tester.getSize(find.byKey(StableBannerAd.slotKey)).height, 52);
      expect(find.text('test banner'), findsNothing);

      handle.setState(BannerAdState.loaded);
      await tester.pump();
      expect(find.text('test banner'), findsOneWidget);

      handle.setState(BannerAdState.failed);
      await tester.pump();
      expect(find.text('test banner'), findsNothing);
      expect(find.byKey(StableBannerAd.slotKey), findsOneWidget);
      expect(tester.getSize(find.byKey(StableBannerAd.slotKey)).height, 52);
    });

    testWidgets('removes the banner slot for premium', (
      WidgetTester tester,
    ) async {
      final handle = FakeBannerAdHandle(initialState: BannerAdState.loaded);
      final ads = _BannerAdService(handle);

      await tester.pumpWidget(_host(ads: ads, isPremium: true));

      expect(ads.createdPlacements, isEmpty);
      expect(find.byKey(StableBannerAd.slotKey), findsNothing);
      expect(find.byType(StableBannerAd), findsOneWidget);
    });

    testWidgets('free to premium closes its banner exactly once', (
      WidgetTester tester,
    ) async {
      final handle = _CountingBannerAdHandle();
      final ads = _BannerAdService(handle);
      final container = _mutablePremiumContainer(
        ads: ads,
        initialPremium: false,
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(_hostWithContainer(container));
      expect(ads.createdPlacements, <String>[HomePage.bannerPlacement]);
      expect(handle.closeCount, 0);
      expect(find.byKey(StableBannerAd.slotKey), findsOneWidget);

      container.read(_testPremiumControllerProvider.notifier).setPremium(true);
      await tester.pump();

      expect(handle.closeCount, 1);
      expect(find.byKey(StableBannerAd.slotKey), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      expect(handle.closeCount, 1);
    });

    testWidgets('premium to free creates one banner and owns its disposal', (
      WidgetTester tester,
    ) async {
      final handle = _CountingBannerAdHandle();
      final ads = _BannerAdService(handle);
      final container = _mutablePremiumContainer(
        ads: ads,
        initialPremium: true,
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(_hostWithContainer(container));
      expect(ads.createdPlacements, isEmpty);
      expect(handle.closeCount, 0);
      expect(find.byKey(StableBannerAd.slotKey), findsNothing);

      container.read(_testPremiumControllerProvider.notifier).setPremium(false);
      await tester.pump();

      expect(ads.createdPlacements, <String>[HomePage.bannerPlacement]);
      expect(handle.closeCount, 0);
      expect(find.byKey(StableBannerAd.slotKey), findsOneWidget);

      container.read(_testPremiumControllerProvider.notifier).setPremium(false);
      await tester.pump();
      expect(ads.createdPlacements, hasLength(1));

      await tester.pumpWidget(const SizedBox.shrink());
      expect(handle.closeCount, 1);
    });

    testWidgets('closes its owned banner handle on disposal', (
      WidgetTester tester,
    ) async {
      final handle = FakeBannerAdHandle();
      final ads = _BannerAdService(handle);

      await tester.pumpWidget(_host(ads: ads));
      expect(handle.isDisposed, isFalse);

      await tester.pumpWidget(const SizedBox.shrink());

      expect(handle.isDisposed, isTrue);
    });

    testWidgets('disables duplicate actions while completion is busy', (
      WidgetTester tester,
    ) async {
      final storage = _BlockingCompletionStorage();
      final analytics = FakeAnalyticsService();
      await tester.pumpWidget(_host(storage: storage, analytics: analytics));

      await tester.tap(find.byKey(HomePage.actionButtonKey));
      await storage.writeStarted.future;
      await tester.pump();

      final button = tester.widget<AppButton>(
        find.byKey(HomePage.actionButtonKey),
      );
      expect(button.isLoading, isTrue);
      expect(
        tester
            .widget<FilledButton>(
              find.descendant(
                of: find.byKey(HomePage.actionButtonKey),
                matching: find.byType(FilledButton),
              ),
            )
            .onPressed,
        isNull,
      );
      expect(find.bySemanticsLabel('Completing action'), findsOneWidget);

      storage.releaseWrite();
      await tester.pumpAndSettle();

      expect(analytics.events, hasLength(1));
      expect(find.text('1 action completed'), findsOneWidget);
    });

    testWidgets('shows localized save failure without losing session count', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(storage: _FailingCompletionStorage()));

      await tester.tap(find.byKey(HomePage.actionButtonKey));
      await tester.pumpAndSettle();

      expect(find.text('1 action completed'), findsOneWidget);
      expect(
        find.text('Action completed for this session, but could not be saved.'),
        findsOneWidget,
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(HomePage)),
      );
      expect(
        container.read(homeControllerProvider).error,
        HomeActionError.persistence,
      );
    });

    testWidgets('exposes a count-aware enabled action semantic', (
      WidgetTester tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(startupSettings: const StartupSettings(completionCount: 2)),
      );

      final action = find.bySemanticsLabel(
        'Complete example action. Current count: 2',
      );
      expect(action, findsOneWidget);
      final node = tester.getSemantics(action);
      expect(node.flagsCollection.isButton, isTrue);
      expect(node.flagsCollection.isEnabled, Tristate.isTrue);
      semantics.dispose();
    });

    testWidgets('remains scrollable without overflow at large text scale', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(320, 480);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(_host(textScaler: const TextScaler.linear(2.5)));

      expect(find.byType(SingleChildScrollView), findsOneWidget);
      expect(find.text('Complete action'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}

Widget _host({
  StartupSettings startupSettings = StartupSettings.defaults,
  KeyValueStorage? storage,
  AnalyticsService? analytics,
  AdService ads = const NoOpAdService(),
  bool isPremium = false,
  FutureOr<void> Function(BuildContext context)? onOpenSettings,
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
      adServiceProvider.overrideWithValue(ads),
      effectivePremiumProvider.overrideWithValue(isPremium),
      homeClockProvider.overrideWithValue(() => DateTime.utc(2026, 7, 10, 12)),
    ],
    child: _homeApp(onOpenSettings: onOpenSettings, textScaler: textScaler),
  );
}

ProviderContainer _mutablePremiumContainer({
  required AdService ads,
  required bool initialPremium,
}) {
  return ProviderContainer(
    overrides: [
      startupSettingsProvider.overrideWithValue(StartupSettings.defaults),
      keyValueStorageProvider.overrideWithValue(FakeKeyValueStorage()),
      analyticsServiceProvider.overrideWithValue(FakeAnalyticsService()),
      adServiceProvider.overrideWithValue(ads),
      effectivePremiumProvider.overrideWith(
        (Ref ref) => ref.watch(_testPremiumControllerProvider),
      ),
      _testPremiumControllerProvider.overrideWith(
        () => _TestPremiumController(initialPremium),
      ),
      homeClockProvider.overrideWithValue(() => DateTime.utc(2026, 7, 10, 12)),
    ],
  );
}

Widget _hostWithContainer(ProviderContainer container) {
  return UncontrolledProviderScope(container: container, child: _homeApp());
}

Widget _homeApp({
  FutureOr<void> Function(BuildContext context)? onOpenSettings,
  TextScaler textScaler = TextScaler.noScaling,
}) {
  return MaterialApp(
    locale: const Locale('en'),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    builder: (BuildContext context, Widget? child) {
      return MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: textScaler),
        child: child!,
      );
    },
    home: HomePage(onOpenSettings: onOpenSettings),
  );
}

final class _BlockingCompletionStorage extends MemoryKeyValueStorage {
  final Completer<void> writeStarted = Completer<void>();
  final Completer<void> _writeRelease = Completer<void>();

  void releaseWrite() => _writeRelease.complete();

  @override
  Future<void> write<T>(StorageKey<T> key, T value) async {
    if (key.name == StorageKeys.completionCount.name) {
      if (!writeStarted.isCompleted) {
        writeStarted.complete();
      }
      await _writeRelease.future;
    }
    await super.write(key, value);
  }
}

final class _FailingCompletionStorage extends MemoryKeyValueStorage {
  @override
  Future<void> write<T>(StorageKey<T> key, T value) async {
    if (key.name == StorageKeys.completionCount.name) {
      throw StateError('preferences unavailable');
    }
    await super.write(key, value);
  }
}

final class _BannerAdService implements AdService {
  _BannerAdService(this.handle);

  final BannerAdHandle handle;
  final List<String> createdPlacements = <String>[];

  @override
  bool get isEnabled => true;

  @override
  bool get isInterstitialReady => false;

  @override
  bool get isRewardedReady => false;

  @override
  Future<void> initialize() async {}

  @override
  BannerAdHandle createBannerHandle({required String placement}) {
    createdPlacements.add(placement);
    return handle;
  }

  @override
  Future<void> preloadInterstitial() async {}

  @override
  Future<void> preloadRewarded() async {}

  @override
  Future<AdShowResult> showInterstitial({required String placement}) async {
    return AdShowResult.notReady;
  }

  @override
  Future<AdShowResult> showRewarded({
    required String placement,
    required RewardEarnedCallback onReward,
  }) async {
    return AdShowResult.notReady;
  }

  @override
  Future<void> dispose() async {}
}

final NotifierProvider<_TestPremiumController, bool>
_testPremiumControllerProvider = NotifierProvider<_TestPremiumController, bool>(
  () => _TestPremiumController(false),
);

final class _TestPremiumController extends Notifier<bool> {
  _TestPremiumController(this.initialPremium);

  final bool initialPremium;

  @override
  bool build() => initialPremium;

  void setPremium(bool value) => state = value;
}

final class _CountingBannerAdHandle extends ChangeNotifier
    implements BannerAdHandle {
  int closeCount = 0;
  bool _isClosed = false;

  @override
  double get height => 50;

  @override
  BannerAdState get value => BannerAdState.loading;

  @override
  Widget buildAdWidget() => const SizedBox.shrink();

  @override
  Future<void> close() async {
    closeCount += 1;
    if (!_isClosed) {
      _isClosed = true;
      super.dispose();
    }
  }
}
