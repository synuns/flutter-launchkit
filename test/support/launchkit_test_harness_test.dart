import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:launchkit/app/providers.dart';
import 'package:launchkit/core/billing/billing_providers.dart';
import 'package:launchkit/features/debug_menu/debug_menu_page.dart';

import 'launchkit_test_harness.dart';

void main() {
  testWidgets('provides complete fake service graph to real widgets', (
    WidgetTester tester,
  ) async {
    final harness = LaunchKitTestHarness();
    addTearDown(harness.dispose);

    await harness.pump(tester, home: const DebugMenuPage());

    expect(find.byType(DebugMenuPage), findsOneWidget);
    expect(harness.container.read(appConfigProvider).isDevelopment, isTrue);
    expect(
      harness.container.read(billingServiceProvider),
      same(harness.billing),
    );
    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
