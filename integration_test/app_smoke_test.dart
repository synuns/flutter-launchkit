import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:launchkit/features/home/home_page.dart';
import 'package:launchkit/features/onboarding/onboarding_page.dart';
import 'package:launchkit/features/premium/premium_page.dart';
import 'package:launchkit/features/settings/settings_page.dart';
import 'package:launchkit/harness/harness_app.dart';
import 'package:launchkit/harness/harness_scenario.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('first run reaches home, settings, and premium', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const LaunchKitHarnessApp(scenario: HarnessScenario.firstRun),
    );
    await tester.pumpAndSettle();

    expect(find.byType(OnboardingPage), findsOneWidget);
    await tester.tap(find.byType(TextButton).first);
    await tester.pumpAndSettle();

    expect(find.byType(HomePage), findsOneWidget);
    await tester.tap(find.byKey(HomePage.actionButtonKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(HomePage.settingsButtonKey));
    await tester.pumpAndSettle();

    expect(find.byType(SettingsPage), findsOneWidget);
    await tester.ensureVisible(find.byKey(SettingsPage.premiumKey));
    await tester.tap(find.byKey(SettingsPage.premiumKey));
    await tester.pumpAndSettle();

    expect(find.byType(PremiumPage), findsOneWidget);
  });
}
