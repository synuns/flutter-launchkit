import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:launchkit/app/app.dart';
import 'package:launchkit/app/config/app_config.dart';
import 'package:launchkit/app/providers.dart';
import 'package:launchkit/app/router/app_router.dart';
import 'package:launchkit/app/router/route_paths.dart';
import 'package:launchkit/core/platform/app_info.dart';
import 'package:launchkit/core/platform/external_link_providers.dart';
import 'package:launchkit/core/platform/fake_external_link_service.dart';
import 'package:launchkit/core/storage/fake_key_value_storage.dart';
import 'package:launchkit/core/storage/startup_settings.dart';
import 'package:launchkit/features/debug_menu/debug_menu_page.dart';
import 'package:launchkit/features/home/home_page.dart';
import 'package:launchkit/features/legal/legal_page.dart';
import 'package:launchkit/features/onboarding/onboarding_controller.dart';
import 'package:launchkit/features/onboarding/onboarding_page.dart';
import 'package:launchkit/features/premium/premium_page.dart';
import 'package:launchkit/features/settings/settings_page.dart';

void main() {
  test('development and production route tables differ by debug only', () {
    final development = _RouterHarness();
    final production = _RouterHarness(config: AppConfig.production());
    addTearDown(development.dispose);
    addTearDown(production.dispose);

    expect(_paths(development.router), <String>{
      AppRoutePaths.home,
      AppRoutePaths.onboarding,
      AppRoutePaths.settings,
      AppRoutePaths.premium,
      AppRoutePaths.privacy,
      AppRoutePaths.terms,
      AppRoutePaths.licenses,
      AppRoutePaths.debug,
    });
    expect(_paths(production.router), <String>{
      AppRoutePaths.home,
      AppRoutePaths.onboarding,
      AppRoutePaths.settings,
      AppRoutePaths.premium,
      AppRoutePaths.privacy,
      AppRoutePaths.terms,
      AppRoutePaths.licenses,
    });
  });

  testWidgets('development router builds every real destination page', (
    WidgetTester tester,
  ) async {
    final harness = _RouterHarness();
    addTearDown(harness.dispose);
    await tester.pumpWidget(harness.widget());
    await tester.pumpAndSettle();

    final destinations = <String, Finder>{
      AppRoutePaths.home: find.byType(HomePage),
      AppRoutePaths.settings: find.byType(SettingsPage),
      AppRoutePaths.premium: find.byType(PremiumPage),
      AppRoutePaths.privacy: find.byType(LegalPage),
      AppRoutePaths.terms: find.byType(LegalPage),
      AppRoutePaths.licenses: find.byType(AppLicensesPage),
      AppRoutePaths.debug: find.byType(DebugMenuPage),
    };

    for (final destination in destinations.entries) {
      harness.router.go(destination.key);
      await tester.pumpAndSettle();
      expect(destination.value, findsOneWidget, reason: destination.key);
    }
  });

  testWidgets('router instance stays stable and refreshes onboarding guards', (
    WidgetTester tester,
  ) async {
    final harness = _RouterHarness();
    addTearDown(harness.dispose);
    final originalRouter = harness.router;
    await tester.pumpWidget(harness.widget());
    await tester.pumpAndSettle();
    expect(find.byType(HomePage), findsOneWidget);

    await harness.container.read(onboardingControllerProvider.notifier).reset();
    await tester.pumpAndSettle();

    expect(harness.container.read(appRouterProvider), same(originalRouter));
    expect(find.byType(OnboardingPage), findsOneWidget);

    await harness.container
        .read(onboardingControllerProvider.notifier)
        .complete();
    await tester.pumpAndSettle();

    expect(harness.container.read(appRouterProvider), same(originalRouter));
    expect(find.byType(HomePage), findsOneWidget);
  });

  testWidgets('page callbacks navigate through the real router', (
    WidgetTester tester,
  ) async {
    final harness = _RouterHarness();
    addTearDown(harness.dispose);
    await tester.pumpWidget(harness.widget());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(HomePage.settingsButtonKey));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsPage), findsOneWidget);
    expect(find.byType(BackButton), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(HomePage), findsOneWidget);

    await tester.tap(find.byKey(HomePage.settingsButtonKey));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byKey(SettingsPage.premiumKey),
      160,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(SettingsPage.premiumKey));
    await tester.pumpAndSettle();
    expect(find.byType(PremiumPage), findsOneWidget);
    expect(find.byType(BackButton), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsPage), findsOneWidget);
  });

  testWidgets('unknown route has localized recovery to home', (
    WidgetTester tester,
  ) async {
    final harness = _RouterHarness();
    addTearDown(harness.dispose);
    await tester.pumpWidget(harness.widget());
    await tester.pumpAndSettle();

    harness.router.go('/missing');
    await tester.pumpAndSettle();

    expect(find.text('Page not found'), findsWidgets);
    expect(find.text('Go to workbench'), findsOneWidget);
    await tester.tap(find.text('Go to workbench'));
    await tester.pumpAndSettle();
    expect(find.byType(HomePage), findsOneWidget);
  });

  testWidgets('production debug location resolves to the safe unknown page', (
    WidgetTester tester,
  ) async {
    final harness = _RouterHarness(config: AppConfig.production());
    addTearDown(harness.dispose);
    await tester.pumpWidget(harness.widget());
    await tester.pumpAndSettle();

    harness.router.go(AppRoutePaths.debug);
    await tester.pumpAndSettle();

    expect(find.byType(DebugMenuPage), findsNothing);
    expect(find.text('Page not found'), findsWidgets);
  });
}

Set<String> _paths(GoRouter router) {
  return router.configuration.routes
      .whereType<GoRoute>()
      .map((GoRoute route) => route.path)
      .toSet();
}

final class _RouterHarness {
  _RouterHarness({AppConfig? config}) {
    final selectedConfig =
        config ??
        AppConfig.development(
          privacyPolicyUrl: Uri.parse('https://example.com/privacy'),
          termsOfServiceUrl: Uri.parse('https://example.com/terms'),
        );
    container = ProviderContainer(
      overrides: [
        appConfigProvider.overrideWithValue(selectedConfig),
        initialStartupSettingsProvider.overrideWithValue(
          const StartupSettings(onboardingCompleted: true),
        ),
        keyValueStorageProvider.overrideWithValue(FakeKeyValueStorage()),
        appInfoLoaderProvider.overrideWithValue(
          const _FixedAppInfoLoader(
            AppInfo(
              appName: 'LaunchKit Test',
              packageName: 'com.example.test',
              version: '1.2.3',
              buildNumber: '4',
            ),
          ),
        ),
        externalLinkServiceProvider.overrideWithValue(
          FakeExternalLinkService(),
        ),
      ],
    );
    router = container.read(appRouterProvider);
  }

  late final ProviderContainer container;
  late final GoRouter router;

  Widget widget() {
    return UncontrolledProviderScope(
      container: container,
      child: LaunchKitApp(routerConfig: router),
    );
  }

  void dispose() {
    container.dispose();
  }
}

final class _FixedAppInfoLoader implements AppInfoLoader {
  const _FixedAppInfoLoader(this.info);

  final AppInfo info;

  @override
  Future<AppInfo> load() async => info;
}
