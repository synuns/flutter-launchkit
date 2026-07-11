import 'dart:async';

import 'package:launchkit/core/billing/billing_models.dart';
import 'package:launchkit/core/billing/billing_service.dart';

final class FakeBillingService implements BillingService {
  FakeBillingService({
    BillingSnapshot initialSnapshot = const BillingSnapshot.initial(),
  }) : _current = initialSnapshot {
    _controller = StreamController<BillingSnapshot>.broadcast(
      sync: true,
      onListen: () => activeListenerCount += 1,
      onCancel: () => activeListenerCount -= 1,
    );
  }

  late final StreamController<BillingSnapshot> _controller;
  BillingSnapshot _current;
  bool _disposed = false;

  int initializationCount = 0;
  int purchaseCount = 0;
  int restoreCount = 0;
  int disposalCount = 0;
  int activeListenerCount = 0;

  bool get isDisposed => _disposed;

  @override
  BillingSnapshot get current => _current;

  @override
  Stream<BillingSnapshot> get snapshots => _controller.stream;

  @override
  Future<void> initialize() async {
    _ensureActive();
    initializationCount += 1;
  }

  @override
  Future<void> purchasePremium() async {
    _ensureActive();
    if (_commandIsBusy) {
      return;
    }
    purchaseCount += 1;
    _publish(
      _current.copyWith(
        purchaseStatus: BillingPurchaseStatus.starting,
        failure: null,
      ),
    );
  }

  @override
  Future<void> restorePurchases() async {
    _ensureActive();
    if (_commandIsBusy) {
      return;
    }
    restoreCount += 1;
    emitRestoring();
    await Future<void>.value();
    if (_current.purchaseStatus == BillingPurchaseStatus.restoring) {
      emitRestoreCompleted();
    }
  }

  void emitRestoring() {
    _publish(
      _current.copyWith(
        purchaseStatus: BillingPurchaseStatus.restoring,
        failure: null,
      ),
    );
  }

  void emitRestoreCompleted() {
    _publish(
      _current.copyWith(
        purchaseStatus: BillingPurchaseStatus.restoreCompleted,
        failure: null,
      ),
    );
  }

  void emitStoreUnavailable() {
    _publish(
      _current.copyWith(
        storeStatus: BillingStoreStatus.unavailable,
        product: null,
        purchaseStatus: BillingPurchaseStatus.idle,
        failure: null,
      ),
    );
  }

  void emitProductUnavailable() {
    _publish(
      _current.copyWith(
        storeStatus: BillingStoreStatus.productUnavailable,
        product: null,
        purchaseStatus: BillingPurchaseStatus.idle,
        failure: null,
      ),
    );
  }

  void emitProductLoaded(BillingProduct product) {
    _publish(
      _current.copyWith(
        storeStatus: BillingStoreStatus.ready,
        product: product,
        failure: null,
      ),
    );
  }

  void emitPending() {
    _publish(
      _current.copyWith(
        purchaseStatus: BillingPurchaseStatus.pending,
        failure: null,
      ),
    );
  }

  void emitCancelled() {
    _publish(
      _current.copyWith(
        purchaseStatus: BillingPurchaseStatus.cancelled,
        failure: null,
      ),
    );
  }

  void emitError(BillingFailure failure) {
    _publish(
      _current.copyWith(
        purchaseStatus: BillingPurchaseStatus.error,
        failure: failure,
      ),
    );
  }

  void emitPurchased({BillingProduct? product}) {
    _publishSuccessfulPurchase(
      BillingPurchaseStatus.purchased,
      product: product,
    );
  }

  void emitRestored({BillingProduct? product}) {
    _publishSuccessfulPurchase(
      BillingPurchaseStatus.restored,
      product: product,
    );
  }

  void _publishSuccessfulPurchase(
    BillingPurchaseStatus status, {
    BillingProduct? product,
  }) {
    _publish(
      _current.copyWith(
        storeStatus: product == null
            ? _current.storeStatus
            : BillingStoreStatus.ready,
        product: product ?? _current.product,
        purchaseStatus: status,
        isPremium: true,
        failure: null,
      ),
    );
  }

  void _publish(BillingSnapshot snapshot) {
    _ensureActive();
    _current = snapshot;
    _controller.add(snapshot);
  }

  void _ensureActive() {
    if (_disposed) {
      throw StateError('FakeBillingService has been disposed.');
    }
  }

  bool get _commandIsBusy => switch (_current.purchaseStatus) {
    BillingPurchaseStatus.starting ||
    BillingPurchaseStatus.pending ||
    BillingPurchaseStatus.restoring => true,
    BillingPurchaseStatus.idle ||
    BillingPurchaseStatus.restoreCompleted ||
    BillingPurchaseStatus.cancelled ||
    BillingPurchaseStatus.error ||
    BillingPurchaseStatus.purchased ||
    BillingPurchaseStatus.restored => false,
  };

  @override
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    disposalCount += 1;
    await _controller.close();
  }
}
