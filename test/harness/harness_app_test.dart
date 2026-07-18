import 'package:flutter_test/flutter_test.dart';
import 'package:launchkit/features/home/home_page.dart';
import 'package:launchkit/features/onboarding/onboarding_page.dart';
import 'package:launchkit/harness/harness_app.dart';
import 'package:launchkit/harness/harness_scenario.dart';

void main() {
  testWidgets('first-run scenario opens onboarding', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const LaunchKitHarnessApp(scenario: HarnessScenario.firstRun),
    );
    await tester.pumpAndSettle();

    expect(find.byType(OnboardingPage), findsOneWidget);
    expect(find.byType(HomePage), findsNothing);
  });

  testWidgets('ready scenario opens real home with fake service graph', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const LaunchKitHarnessApp(scenario: HarnessScenario.ready),
    );
    await tester.pumpAndSettle();

    expect(find.byType(HomePage), findsOneWidget);
    expect(find.byType(OnboardingPage), findsNothing);
  });
}
