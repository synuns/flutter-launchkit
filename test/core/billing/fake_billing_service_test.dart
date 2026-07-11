import 'package:flutter_test/flutter_test.dart';
import 'package:launchkit/core/billing/billing_models.dart';
import 'package:launchkit/core/billing/fake_billing_service.dart';
import 'package:launchkit/core/billing/no_op_billing_service.dart';

void main() {
  const product = BillingProduct(
    id: 'launchkit_premium',
    title: 'LaunchKit Premium',
    description: 'Remove ads',
    price: r'$4.99',
    rawPrice: 4.99,
    currencyCode: 'USD',
  );

  group('BillingSnapshot', () {
    test('is immutable value state with exhaustive purchase statuses', () {
      const statuses = BillingPurchaseStatus.values;

      expect(statuses.map((status) => status.name), <String>[
        'idle',
        'starting',
        'pending',
        'restoring',
        'restoreCompleted',
        'cancelled',
        'error',
        'purchased',
        'restored',
      ]);
      expect(
        const BillingSnapshot.initial(cachedPremium: true),
        const BillingSnapshot.initial(cachedPremium: true),
      );
      expect(
        const BillingSnapshot.initial(cachedPremium: true).isPremium,
        isTrue,
      );
    });
  });

  group('FakeBillingService', () {
    test('emits unavailable store and missing product states', () async {
      final service = FakeBillingService();
      addTearDown(service.dispose);
      final snapshots = <BillingSnapshot>[];
      final subscription = service.snapshots.listen(snapshots.add);
      addTearDown(subscription.cancel);

      service.emitStoreUnavailable();
      service.emitProductUnavailable();
      await pumpEventQueue();

      expect(snapshots, <BillingSnapshot>[
        const BillingSnapshot(storeStatus: BillingStoreStatus.unavailable),
        const BillingSnapshot(
          storeStatus: BillingStoreStatus.productUnavailable,
        ),
      ]);
    });

    test('emits loaded store product metadata', () async {
      final service = FakeBillingService();
      addTearDown(service.dispose);
      final nextSnapshot = service.snapshots.first;

      service.emitProductLoaded(product);

      expect(await nextSnapshot, service.current);
      expect(service.current.storeStatus, BillingStoreStatus.ready);
      expect(service.current.product, product);
    });

    test('purchase command publishes a starting state', () async {
      final service = FakeBillingService(
        initialSnapshot: const BillingSnapshot(
          storeStatus: BillingStoreStatus.ready,
          product: product,
        ),
      );
      addTearDown(service.dispose);

      await service.purchasePremium();

      expect(service.purchaseCount, 1);
      expect(service.current.purchaseStatus, BillingPurchaseStatus.starting);
      expect(service.current.isPremium, isFalse);
    });

    test('pending, cancellation, and error never grant entitlement', () {
      final service = FakeBillingService();
      addTearDown(service.dispose);

      service.emitPending();
      expect(service.current.purchaseStatus, BillingPurchaseStatus.pending);
      expect(service.current.isPremium, isFalse);

      service.emitCancelled();
      expect(service.current.purchaseStatus, BillingPurchaseStatus.cancelled);
      expect(service.current.isPremium, isFalse);

      service.emitError(
        const BillingFailure(code: 'store_error', message: 'Store failed'),
      );
      expect(service.current.purchaseStatus, BillingPurchaseStatus.error);
      expect(service.current.failure?.code, 'store_error');
      expect(service.current.isPremium, isFalse);
    });

    test('failed purchase states preserve an existing entitlement', () {
      final service = FakeBillingService(
        initialSnapshot: const BillingSnapshot.initial(cachedPremium: true),
      );
      addTearDown(service.dispose);

      service.emitPending();
      expect(service.current.isPremium, isTrue);

      service.emitCancelled();
      expect(service.current.isPremium, isTrue);

      service.emitError(
        const BillingFailure(code: 'store_error', message: 'Store failed'),
      );
      expect(service.current.isPremium, isTrue);
    });

    test('purchased and restored states grant entitlement', () {
      final service = FakeBillingService();
      addTearDown(service.dispose);

      service.emitPurchased(product: product);
      expect(service.current.purchaseStatus, BillingPurchaseStatus.purchased);
      expect(service.current.isPremium, isTrue);
      expect(service.current.product, product);

      service.emitRestored(product: product);
      expect(service.current.purchaseStatus, BillingPurchaseStatus.restored);
      expect(service.current.isPremium, isTrue);
    });

    test('initialize and restore commands are observable', () async {
      final service = FakeBillingService();
      addTearDown(service.dispose);

      await service.initialize();
      await service.restorePurchases();

      expect(service.initializationCount, 1);
      expect(service.restoreCount, 1);
      expect(service.current.purchaseStatus.name, 'restoreCompleted');
      expect(service.current.isPremium, isFalse);
    });

    test('disposal closes snapshots and rejects later commands', () async {
      final service = FakeBillingService();
      var streamCompleted = false;
      service.snapshots.listen(null, onDone: () => streamCompleted = true);

      await service.dispose();
      await service.dispose();
      await pumpEventQueue();

      expect(service.disposalCount, 1);
      expect(service.isDisposed, isTrue);
      expect(streamCompleted, isTrue);
      await expectLater(service.initialize(), throwsStateError);
      await expectLater(service.purchasePremium(), throwsStateError);
      await expectLater(service.restorePurchases(), throwsStateError);
    });
  });

  test(
    'NoOpBillingService is unavailable and preserves cached entitlement',
    () {
      const service = NoOpBillingService(cachedPremium: true);

      expect(service.current.storeStatus, BillingStoreStatus.unavailable);
      expect(service.current.isPremium, isTrue);
      expect(service.snapshots, emitsDone);
    },
  );
}
