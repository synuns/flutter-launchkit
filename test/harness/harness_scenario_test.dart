import 'package:flutter_test/flutter_test.dart';
import 'package:launchkit/core/billing/billing_models.dart';
import 'package:launchkit/harness/harness_scenario.dart';

void main() {
  test('parses every supported runtime scenario name', () {
    expect(HarnessScenario.parse(null), HarnessScenario.ready);
    expect(HarnessScenario.parse('first_run'), HarnessScenario.firstRun);
    expect(HarnessScenario.parse('ready'), HarnessScenario.ready);
    expect(HarnessScenario.parse('premium'), HarnessScenario.premium);
    expect(
      HarnessScenario.parse('purchase_pending'),
      HarnessScenario.purchasePending,
    );
    expect(
      HarnessScenario.parse('purchase_error'),
      HarnessScenario.purchaseError,
    );
    expect(HarnessScenario.parse('ad_failure'), HarnessScenario.adFailure);
    expect(() => HarnessScenario.parse('mystery'), throwsArgumentError);
  });

  test(
    'purchase pending scenario starts past onboarding with pending billing',
    () {
      final definition = HarnessScenario.purchasePending.definition;

      expect(definition.startup.onboardingCompleted, isTrue);
      expect(definition.billing.purchaseStatus, BillingPurchaseStatus.pending);
      expect(definition.billing.storeStatus, BillingStoreStatus.ready);
      expect(definition.billing.product, isNotNull);
    },
  );

  test('premium and ad failure scenarios expose deterministic state', () {
    expect(HarnessScenario.premium.definition.startup.cachedPremium, isTrue);
    expect(HarnessScenario.premium.definition.billing.isPremium, isTrue);
    expect(
      HarnessScenario.adFailure.definition.queueInterstitialShowFailure,
      isTrue,
    );
  });
}
