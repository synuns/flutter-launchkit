import 'dart:async';
import 'dart:ui' show SemanticsAction;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:launchkit/app/config/app_config.dart';
import 'package:launchkit/app/locale/locale_controller.dart';
import 'package:launchkit/app/providers.dart';
import 'package:launchkit/app/theme/theme_controller.dart';
import 'package:launchkit/core/analytics/analytics_events.dart';
import 'package:launchkit/core/analytics/analytics_service.dart';
import 'package:launchkit/core/analytics/fake_analytics_service.dart';
import 'package:launchkit/core/billing/billing_models.dart';
import 'package:launchkit/core/billing/billing_providers.dart';
import 'package:launchkit/core/billing/billing_service.dart';
import 'package:launchkit/core/billing/fake_billing_service.dart';
import 'package:launchkit/core/platform/app_info.dart';
import 'package:launchkit/core/platform/external_link_providers.dart';
import 'package:launchkit/core/platform/external_link_service.dart';
import 'package:launchkit/core/platform/fake_external_link_service.dart';
import 'package:launchkit/core/storage/fake_key_value_storage.dart';
import 'package:launchkit/core/storage/startup_settings.dart';
import 'package:launchkit/features/settings/settings_page.dart';
import 'package:launchkit/l10n/generated/app_localizations.dart';

void main() {
  testWidgets('logs settings_opened once for each page lifecycle', (
    WidgetTester tester,
  ) async {
    final analytics = FakeAnalyticsService();
    final container = _createContainer(analytics: analytics);
    addTearDown(container.dispose);

    await tester.pumpWidget(
      _host(
        container,
        _settingsPage(key: const ValueKey<String>('first-lifecycle')),
      ),
    );
    await tester.pump();
    await tester.pumpWidget(
      _host(
        container,
        _settingsPage(key: const ValueKey<String>('first-lifecycle')),
      ),
    );
    await tester.pump();

    expect(
      analytics.events.where(
        (event) => event.name == AnalyticsEvents.settingsOpened,
      ),
      hasLength(1),
    );

    await tester.pumpWidget(_host(container, const SizedBox.shrink()));
    await tester.pump();
    await tester.pumpWidget(
      _host(
        container,
        _settingsPage(key: const ValueKey<String>('second-lifecycle')),
      ),
    );
    await tester.pump();

    expect(
      analytics.events.where(
        (event) => event.name == AnalyticsEvents.settingsOpened,
      ),
      hasLength(2),
    );
  });

  testWidgets('contains an analytics failure during page opening', (
    WidgetTester tester,
  ) async {
    final container = ProviderContainer(
      overrides: [
        startupSettingsProvider.overrideWithValue(StartupSettings.defaults),
        keyValueStorageProvider.overrideWithValue(FakeKeyValueStorage()),
        analyticsServiceProvider.overrideWithValue(
          const _ThrowingAnalyticsService(),
        ),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(_host(container, _settingsPage()));
    await tester.pump();

    expect(tester.takeException(), isNull);
  });

  testWidgets('contains a late analytics failure after page disposal', (
    WidgetTester tester,
  ) async {
    final analytics = _DelayedThrowingAnalyticsService();
    final container = _createContainer(analytics: analytics);
    addTearDown(container.dispose);

    await tester.pumpWidget(_host(container, _settingsPage()));
    await tester.pump();
    await analytics.started.future;

    await tester.pumpWidget(_host(container, const SizedBox.shrink()));
    await tester.pump();
    analytics.fail();
    await tester.pump();

    expect(tester.takeException(), isNull);
  });

  testWidgets('offers and applies system, light, and dark theme choices', (
    WidgetTester tester,
  ) async {
    final container = _createContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(_host(container, _settingsPage()));
    await tester.pump();

    expect(find.text('Use system theme'), findsOneWidget);
    expect(find.text('Light'), findsOneWidget);
    expect(find.text('Dark'), findsOneWidget);
    expect(container.read(themeControllerProvider), ThemeMode.system);

    await tester.tap(find.byKey(SettingsPage.themeLightKey));
    await tester.pump();
    expect(container.read(themeControllerProvider), ThemeMode.light);

    await tester.tap(find.byKey(SettingsPage.themeDarkKey));
    await tester.pump();
    expect(container.read(themeControllerProvider), ThemeMode.dark);

    await tester.tap(find.byKey(SettingsPage.themeSystemKey));
    await tester.pump();
    expect(container.read(themeControllerProvider), ThemeMode.system);
  });

  testWidgets('offers and applies system, English, and Korean locales', (
    WidgetTester tester,
  ) async {
    final container = _createContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(_host(container, _settingsPage()));
    await tester.pump();

    expect(find.text('Use system language'), findsOneWidget);
    expect(find.text('English'), findsOneWidget);
    expect(find.text('한국어'), findsOneWidget);
    expect(container.read(localeControllerProvider), isNull);

    await tester.tap(find.byKey(SettingsPage.localeEnglishKey));
    await tester.pump();
    expect(container.read(localeControllerProvider), const Locale('en'));

    await tester.tap(find.byKey(SettingsPage.localeKoreanKey));
    await tester.pump();
    expect(container.read(localeControllerProvider), const Locale('ko'));

    await tester.tap(find.byKey(SettingsPage.localeSystemKey));
    await tester.pump();
    expect(container.read(localeControllerProvider), isNull);
  });

  testWidgets('hides language controls when localization is disabled', (
    WidgetTester tester,
  ) async {
    final container = _createContainer(
      config: AppConfig.development(localizationEnabled: false),
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(_host(container, _settingsPage()));
    await tester.pump();

    expect(find.byKey(SettingsPage.localeSystemKey), findsNothing);
    expect(find.byKey(SettingsPage.localeEnglishKey), findsNothing);
    expect(find.byKey(SettingsPage.localeKoreanKey), findsNothing);
    expect(find.text('Language'), findsNothing);
  });

  testWidgets('shows free premium status and exposes purchase and restore', (
    WidgetTester tester,
  ) async {
    final billing = FakeBillingService(
      initialSnapshot: const BillingSnapshot(
        storeStatus: BillingStoreStatus.ready,
      ),
    );
    addTearDown(billing.dispose);
    final container = _createContainer(billing: billing);
    addTearDown(container.dispose);
    var premiumOpenCount = 0;

    await tester.pumpWidget(
      _host(
        container,
        _settingsPage(onOpenPremium: () => premiumOpenCount += 1),
      ),
    );
    await tester.pumpAndSettle();

    await _scrollTo(tester, SettingsPage.premiumKey);
    expect(find.text('Premium status'), findsOneWidget);
    expect(find.text('Upgrade once to remove ads.'), findsOneWidget);

    await tester.ensureVisible(find.byKey(SettingsPage.premiumKey));
    await tester.tap(find.byKey(SettingsPage.premiumKey));
    await tester.pump();
    expect(premiumOpenCount, 1);

    await tester.ensureVisible(find.byKey(SettingsPage.restorePurchasesKey));
    await tester.tap(find.byKey(SettingsPage.restorePurchasesKey));
    await tester.pump();
    expect(billing.restoreCount, 1);
  });

  testWidgets('shows active premium state', (WidgetTester tester) async {
    final billing = FakeBillingService(
      initialSnapshot: const BillingSnapshot(
        storeStatus: BillingStoreStatus.ready,
        isPremium: true,
      ),
    );
    addTearDown(billing.dispose);
    final container = _createContainer(billing: billing);
    addTearDown(container.dispose);

    await tester.pumpWidget(_host(container, _settingsPage()));
    await tester.pumpAndSettle();

    await _scrollTo(tester, SettingsPage.premiumKey);
    expect(find.text('Premium is active and ads are off.'), findsOneWidget);
  });

  for (final status in <BillingPurchaseStatus>[
    BillingPurchaseStatus.starting,
    BillingPurchaseStatus.pending,
    BillingPurchaseStatus.restoring,
  ]) {
    testWidgets(
      'disables purchase destination and restore while ${status.name}',
      (WidgetTester tester) async {
        final billing = FakeBillingService(
          initialSnapshot: BillingSnapshot(
            storeStatus: BillingStoreStatus.ready,
            purchaseStatus: status,
          ),
        );
        addTearDown(billing.dispose);
        final container = _createContainer(billing: billing);
        addTearDown(container.dispose);
        var premiumOpenCount = 0;

        await tester.pumpWidget(
          _host(
            container,
            _settingsPage(onOpenPremium: () => premiumOpenCount += 1),
          ),
        );
        await tester.pumpAndSettle();
        await _scrollTo(tester, SettingsPage.premiumKey);

        expect(
          tester.widget<ListTile>(find.byKey(SettingsPage.premiumKey)).onTap,
          isNull,
        );
        expect(
          tester
              .widget<ListTile>(find.byKey(SettingsPage.restorePurchasesKey))
              .onTap,
          isNull,
        );
        expect(premiumOpenCount, 0);
        expect(billing.restoreCount, 0);
      },
    );
  }

  testWidgets('uses explicit privacy, terms, and licenses callbacks', (
    WidgetTester tester,
  ) async {
    final config = AppConfig.development(
      privacyPolicyUrl: Uri.parse('https://example.com/privacy'),
      termsOfServiceUrl: Uri.parse('https://example.com/terms'),
    );
    final container = _createContainer(config: config);
    addTearDown(container.dispose);
    var privacyCount = 0;
    var termsCount = 0;
    var licensesCount = 0;

    await tester.pumpWidget(
      _host(
        container,
        _settingsPage(
          onOpenPrivacy: () => privacyCount += 1,
          onOpenTerms: () => termsCount += 1,
          onOpenLicenses: () => licensesCount += 1,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await _tapVisible(tester, SettingsPage.privacyPolicyKey);
    await _tapVisible(tester, SettingsPage.termsOfServiceKey);
    await _tapVisible(tester, SettingsPage.licensesKey);

    expect(privacyCount, 1);
    expect(termsCount, 1);
    expect(licensesCount, 1);
  });

  testWidgets('opens configured support email and Android store target', (
    WidgetTester tester,
  ) async {
    final supportEmail = 'support@example.com';
    final playStoreUrl = Uri.parse('https://play.google.com/store/apps/test');
    final links = FakeExternalLinkService();
    final container = _createContainer(
      config: AppConfig.development(
        supportEmail: supportEmail,
        playStoreUrl: playStoreUrl,
      ),
      externalLinks: links,
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      _host(container, _settingsPage(targetPlatform: TargetPlatform.android)),
    );
    await tester.pumpAndSettle();

    await _tapVisible(tester, SettingsPage.contactSupportKey);
    await _tapVisible(tester, SettingsPage.rateAppKey);

    expect(links.openedUris, <Uri>[
      Uri(scheme: 'mailto', path: supportEmail),
      playStoreUrl,
    ]);
  });

  testWidgets('uses the App Store target on iOS', (WidgetTester tester) async {
    final appStoreUrl = Uri.parse('https://apps.apple.com/app/test');
    final links = FakeExternalLinkService();
    final container = _createContainer(
      config: AppConfig.development(appStoreUrl: appStoreUrl),
      externalLinks: links,
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      _host(container, _settingsPage(targetPlatform: TargetPlatform.iOS)),
    );
    await tester.pumpAndSettle();

    await _tapVisible(tester, SettingsPage.rateAppKey);

    expect(links.openedUris, <Uri>[appStoreUrl]);
  });

  testWidgets('uses the App Store target on macOS', (
    WidgetTester tester,
  ) async {
    final appStoreUrl = Uri.parse('https://apps.apple.com/app/test');
    final links = FakeExternalLinkService();
    final container = _createContainer(
      config: AppConfig.development(appStoreUrl: appStoreUrl),
      externalLinks: links,
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      _host(container, _settingsPage(targetPlatform: TargetPlatform.macOS)),
    );
    await tester.pumpAndSettle();

    await _tapVisible(tester, SettingsPage.rateAppKey);

    expect(links.openedUris, <Uri>[appStoreUrl]);
  });

  testWidgets('disables rating on an unsupported configured platform', (
    WidgetTester tester,
  ) async {
    final links = FakeExternalLinkService();
    final container = _createContainer(
      config: AppConfig.development(
        playStoreUrl: Uri.parse('https://play.google.com/store/apps/test'),
        appStoreUrl: Uri.parse('https://apps.apple.com/app/test'),
      ),
      externalLinks: links,
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      _host(container, _settingsPage(targetPlatform: TargetPlatform.windows)),
    );
    await tester.pumpAndSettle();
    await _scrollTo(tester, SettingsPage.rateAppKey);

    expect(
      tester.widget<ListTile>(find.byKey(SettingsPage.rateAppKey)).onTap,
      isNull,
    );
    expect(
      find.text('A store page is not configured for this platform.'),
      findsOneWidget,
    );
    expect(links.openedUris, isEmpty);
  });

  testWidgets(
    'disables safely when legal, contact, or store config is absent',
    (WidgetTester tester) async {
      final links = FakeExternalLinkService();
      final container = _createContainer(externalLinks: links);
      addTearDown(container.dispose);

      await tester.pumpWidget(
        _host(container, _settingsPage(targetPlatform: TargetPlatform.android)),
      );
      await tester.pumpAndSettle();

      for (final key in <Key>[
        SettingsPage.privacyPolicyKey,
        SettingsPage.termsOfServiceKey,
        SettingsPage.contactSupportKey,
        SettingsPage.rateAppKey,
      ]) {
        await _scrollTo(tester, key);
        expect(tester.widget<ListTile>(find.byKey(key)).onTap, isNull);
      }
      expect(find.text('A support email is not configured.'), findsOneWidget);
      expect(
        find.text('A store page is not configured for this platform.'),
        findsOneWidget,
      );
      expect(links.openedUris, isEmpty);
    },
  );

  testWidgets('shows a localized snackbar when an external launch fails', (
    WidgetTester tester,
  ) async {
    final container = _createContainer(
      config: AppConfig.development(supportEmail: 'support@example.com'),
      externalLinks: FakeExternalLinkService(defaultResult: false),
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(_host(container, _settingsPage()));
    await tester.pumpAndSettle();
    await _tapVisible(tester, SettingsPage.contactSupportKey);

    expect(find.text('Could not open the destination.'), findsOneWidget);
  });

  testWidgets('contains an exception from an external link callback', (
    WidgetTester tester,
  ) async {
    final container = _createContainer(
      config: AppConfig.development(supportEmail: 'support@example.com'),
      externalLinks: FakeExternalLinkService(error: StateError('failed')),
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(_host(container, _settingsPage()));
    await tester.pumpAndSettle();
    await _tapVisible(tester, SettingsPage.contactSupportKey);

    expect(find.text('Could not open the destination.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows the platform app version and build number', (
    WidgetTester tester,
  ) async {
    final container = _createContainer(
      appInfo: const AppInfo(
        appName: 'LaunchKit',
        packageName: 'com.example.launchkit',
        version: '1.2.3',
        buildNumber: '45',
      ),
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(_host(container, _settingsPage()));
    await tester.pumpAndSettle();
    await _scrollTo(tester, SettingsPage.versionKey);

    expect(find.text('Version 1.2.3 (45)'), findsOneWidget);
  });

  testWidgets('shows and invokes debug only in development', (
    WidgetTester tester,
  ) async {
    var debugCount = 0;
    final development = _createContainer(config: AppConfig.development());
    addTearDown(development.dispose);

    await tester.pumpWidget(
      _host(development, _settingsPage(onOpenDebug: () => debugCount += 1)),
    );
    await tester.pumpAndSettle();
    await _tapVisible(tester, SettingsPage.debugKey);
    expect(debugCount, 1);

    final production = _createContainer(config: AppConfig.production());
    addTearDown(production.dispose);
    await tester.pumpWidget(
      _host(production, _settingsPage(onOpenDebug: () => debugCount += 1)),
    );
    await tester.pumpAndSettle();
    await tester.fling(find.byType(ListView), const Offset(0, -4000), 4000);
    await tester.pumpAndSettle();

    expect(find.byKey(SettingsPage.debugKey), findsNothing);
    expect(debugCount, 1);
  });

  testWidgets('keeps controls accessible with large text scaling', (
    WidgetTester tester,
  ) async {
    final semantics = tester.ensureSemantics();
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final container = _createContainer(
      config: AppConfig.development(supportEmail: 'support@example.com'),
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      _host(container, _settingsPage(), textScaler: const TextScaler.linear(2)),
    );
    await tester.pumpAndSettle();
    await _scrollTo(tester, SettingsPage.contactSupportKey);

    expect(find.byType(ListView), findsOneWidget);
    expect(
      tester
          .getSemantics(find.byKey(SettingsPage.contactSupportKey))
          .getSemanticsData()
          .hasAction(SemanticsAction.tap),
      isTrue,
    );
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });
}

ProviderContainer _createContainer({
  AnalyticsService? analytics,
  AppConfig? config,
  BillingService? billing,
  ExternalLinkService? externalLinks,
  AppInfo? appInfo,
}) {
  return ProviderContainer(
    overrides: [
      appConfigProvider.overrideWithValue(config ?? AppConfig.development()),
      startupSettingsProvider.overrideWithValue(StartupSettings.defaults),
      keyValueStorageProvider.overrideWithValue(FakeKeyValueStorage()),
      analyticsServiceProvider.overrideWithValue(
        analytics ?? FakeAnalyticsService(),
      ),
      if (billing != null) billingServiceProvider.overrideWithValue(billing),
      if (externalLinks != null)
        externalLinkServiceProvider.overrideWithValue(externalLinks),
      if (appInfo != null)
        appInfoProvider.overrideWith((Ref ref) async => appInfo),
    ],
  );
}

Widget _settingsPage({
  Key? key,
  VoidCallback onOpenPremium = _doNothing,
  VoidCallback onOpenPrivacy = _doNothing,
  VoidCallback onOpenTerms = _doNothing,
  VoidCallback onOpenLicenses = _doNothing,
  VoidCallback? onOpenDebug,
  TargetPlatform? targetPlatform,
}) {
  return SettingsPage(
    key: key,
    onOpenPremium: onOpenPremium,
    onOpenPrivacy: onOpenPrivacy,
    onOpenTerms: onOpenTerms,
    onOpenLicenses: onOpenLicenses,
    onOpenDebug: onOpenDebug,
    targetPlatform: targetPlatform,
  );
}

void _doNothing() {}

Future<void> _tapVisible(WidgetTester tester, Key key) async {
  await _scrollTo(tester, key);
  final finder = find.byKey(key);
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
}

Future<void> _scrollTo(WidgetTester tester, Key key) {
  return tester.scrollUntilVisible(
    find.byKey(key),
    300,
    scrollable: find.byType(Scrollable).first,
  );
}

Widget _host(
  ProviderContainer container,
  Widget home, {
  TextScaler textScaler = TextScaler.noScaling,
}) {
  return UncontrolledProviderScope(
    container: container,
    child: _LocalizedSettingsHost(home: home, textScaler: textScaler),
  );
}

final class _LocalizedSettingsHost extends ConsumerWidget {
  const _LocalizedSettingsHost({required this.home, required this.textScaler});

  final Widget home;
  final TextScaler textScaler;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      locale: ref.watch(localeControllerProvider),
      themeMode: ref.watch(themeControllerProvider),
      theme: ThemeData.light(),
      darkTheme: ThemeData.dark(),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      builder: (BuildContext context, Widget? child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: textScaler),
          child: child!,
        );
      },
      home: home,
    );
  }
}

final class _ThrowingAnalyticsService implements AnalyticsService {
  const _ThrowingAnalyticsService();

  @override
  Future<void> initialize() async {}

  @override
  Future<void> logEvent(String name, {Map<String, Object>? parameters}) async {
    throw StateError('analytics unavailable');
  }
}

final class _DelayedThrowingAnalyticsService implements AnalyticsService {
  final Completer<void> started = Completer<void>();
  final Completer<void> _release = Completer<void>();

  void fail() => _release.complete();

  @override
  Future<void> initialize() async {}

  @override
  Future<void> logEvent(String name, {Map<String, Object>? parameters}) async {
    started.complete();
    await _release.future;
    throw StateError('late analytics failure');
  }
}
