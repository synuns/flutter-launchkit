import 'package:launchkit/core/billing/billing_models.dart';
import 'package:launchkit/core/billing/billing_service.dart';

final class NoOpBillingService implements BillingService {
  const NoOpBillingService({this.cachedPremium = false});

  final bool cachedPremium;

  @override
  BillingSnapshot get current => BillingSnapshot(
    storeStatus: BillingStoreStatus.unavailable,
    isPremium: cachedPremium,
  );

  @override
  Stream<BillingSnapshot> get snapshots =>
      const Stream<BillingSnapshot>.empty();

  @override
  Future<void> initialize() async {}

  @override
  Future<void> purchasePremium() async {}

  @override
  Future<void> restorePurchases() async {}

  @override
  Future<void> dispose() async {}
}
