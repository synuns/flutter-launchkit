import 'package:launchkit/core/billing/billing_models.dart';
import 'package:launchkit/core/storage/startup_settings.dart';

enum HarnessScenario {
  firstRun,
  ready,
  premium,
  purchasePending,
  purchaseError,
  adFailure;

  static HarnessScenario parse(String? value) {
    return switch (value?.trim().toLowerCase()) {
      null || '' || 'ready' => ready,
      'first_run' => firstRun,
      'premium' => premium,
      'purchase_pending' => purchasePending,
      'purchase_error' => purchaseError,
      'ad_failure' => adFailure,
      final unknown => throw ArgumentError.value(
        unknown,
        'value',
        'Unknown harness scenario.',
      ),
    };
  }

  String get defineValue => switch (this) {
    firstRun => 'first_run',
    ready => 'ready',
    premium => 'premium',
    purchasePending => 'purchase_pending',
    purchaseError => 'purchase_error',
    adFailure => 'ad_failure',
  };

  HarnessScenarioDefinition get definition => switch (this) {
    firstRun => const HarnessScenarioDefinition(
      startup: StartupSettings.defaults,
      billing: _readyBilling,
    ),
    ready => const HarnessScenarioDefinition(
      startup: StartupSettings(onboardingCompleted: true, completionCount: 2),
      billing: _readyBilling,
    ),
    premium => const HarnessScenarioDefinition(
      startup: StartupSettings(onboardingCompleted: true, cachedPremium: true),
      billing: BillingSnapshot(
        storeStatus: BillingStoreStatus.ready,
        product: _premiumProduct,
        purchaseStatus: BillingPurchaseStatus.purchased,
        isPremium: true,
      ),
    ),
    purchasePending => const HarnessScenarioDefinition(
      startup: StartupSettings(onboardingCompleted: true),
      billing: BillingSnapshot(
        storeStatus: BillingStoreStatus.ready,
        product: _premiumProduct,
        purchaseStatus: BillingPurchaseStatus.pending,
      ),
    ),
    purchaseError => const HarnessScenarioDefinition(
      startup: StartupSettings(onboardingCompleted: true),
      billing: BillingSnapshot(
        storeStatus: BillingStoreStatus.ready,
        product: _premiumProduct,
        purchaseStatus: BillingPurchaseStatus.error,
        failure: BillingFailure(
          code: 'harness_purchase_error',
          message: 'Simulated store purchase failure.',
        ),
      ),
    ),
    adFailure => const HarnessScenarioDefinition(
      startup: StartupSettings(onboardingCompleted: true, completionCount: 2),
      billing: _readyBilling,
      queueInterstitialShowFailure: true,
    ),
  };
}

final class HarnessScenarioDefinition {
  const HarnessScenarioDefinition({
    required this.startup,
    required this.billing,
    this.queueInterstitialShowFailure = false,
  });

  final StartupSettings startup;
  final BillingSnapshot billing;
  final bool queueInterstitialShowFailure;
}

const BillingProduct _premiumProduct = BillingProduct(
  id: 'launchkit_premium',
  title: 'LaunchKit Premium',
  description: 'Harness premium product',
  price: r'$4.99',
  rawPrice: 4.99,
  currencyCode: 'USD',
);

const BillingSnapshot _readyBilling = BillingSnapshot(
  storeStatus: BillingStoreStatus.ready,
  product: _premiumProduct,
);
