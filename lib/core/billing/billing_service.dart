import 'package:launchkit/core/billing/billing_models.dart';

abstract interface class BillingService {
  BillingSnapshot get current;

  Stream<BillingSnapshot> get snapshots;

  Future<void> initialize();

  Future<void> purchasePremium();

  Future<void> restorePurchases();

  Future<void> dispose();
}
