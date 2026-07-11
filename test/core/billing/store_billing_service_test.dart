import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart' as iap;
import 'package:launchkit/app/config/app_config.dart';
import 'package:launchkit/core/billing/billing_models.dart';
import 'package:launchkit/core/billing/store_billing_service.dart';
import 'package:launchkit/core/storage/fake_key_value_storage.dart';
import 'package:launchkit/core/storage/memory_key_value_storage.dart';
import 'package:launchkit/core/storage/storage_key.dart';
import 'package:launchkit/core/storage/storage_keys.dart';

void main() {
  const productId = 'launchkit_premium';
  final config = AppConfig.development(
    billingEnabled: true,
    premiumProductId: productId,
  );
  final storeProduct = iap.ProductDetails(
    id: productId,
    title: 'LaunchKit Premium',
    description: 'Remove ads',
    price: r'$4.99',
    rawPrice: 4.99,
    currencyCode: 'USD',
  );

  group('StoreBillingService initialization', () {
    test('concurrent callers join the same in-flight initialization', () async {
      final storage = _BlockingReadStorage();
      final client = _FakeBillingStoreClient(
        productResponse: _response(
          products: <iap.ProductDetails>[storeProduct],
        ),
      );
      final service = StoreBillingService(
        config: config,
        storage: storage,
        client: client,
      );
      addTearDown(service.dispose);

      final first = service.initialize();
      final second = service.initialize();
      var secondCompleted = false;
      unawaited(second.whenComplete(() => secondCompleted = true));
      await storage.readStarted.future;
      await pumpEventQueue();

      expect(second, same(first));
      expect(secondCompleted, isFalse);
      expect(client.callOrder, <String>['purchaseStream']);

      storage.releaseRead();
      await Future.wait(<Future<void>>[first, second]);

      expect(client.queryCount, 1);
      expect(service.current.storeStatus, BillingStoreStatus.ready);
    });

    test(
      'dispose during cached entitlement read cannot leak a listener',
      () async {
        final storage = _BlockingReadStorage();
        final client = _FakeBillingStoreClient(
          productResponse: _response(
            products: <iap.ProductDetails>[storeProduct],
          ),
        );
        final service = StoreBillingService(
          config: config,
          storage: storage,
          client: client,
        );

        final initialization = service.initialize();
        await storage.readStarted.future;
        await service.dispose();
        storage.releaseRead();
        await initialization;

        expect(client.purchaseStreamCancelCount, 1);
        expect(client.callOrder, <String>['purchaseStream']);
        expect(service.current, const BillingSnapshot.initial());
      },
    );

    test(
      'dispose during availability prevents product work and mutation',
      () async {
        final client = _FakeBillingStoreClient(
          productResponse: _response(
            products: <iap.ProductDetails>[storeProduct],
          ),
        );
        client.availabilityCompleter = Completer<bool>();
        final service = StoreBillingService(
          config: config,
          storage: FakeKeyValueStorage(),
          client: client,
        );

        final initialization = service.initialize();
        await pumpEventQueue();
        expect(client.callOrder, <String>['purchaseStream', 'isAvailable']);

        await service.dispose();
        client.availabilityCompleter!.complete(true);
        await initialization;

        expect(client.purchaseStreamCancelCount, 1);
        expect(client.queryCount, 0);
        expect(service.current, const BillingSnapshot.initial());
      },
    );

    test(
      'dispose during product query prevents late product publication',
      () async {
        final client = _FakeBillingStoreClient();
        client.productResponseCompleter =
            Completer<iap.ProductDetailsResponse>();
        final service = StoreBillingService(
          config: config,
          storage: FakeKeyValueStorage(),
          client: client,
        );

        final initialization = service.initialize();
        await pumpEventQueue();
        expect(client.queryCount, 1);

        await service.dispose();
        client.productResponseCompleter!.complete(
          _response(products: <iap.ProductDetails>[storeProduct]),
        );
        await initialization;

        expect(client.purchaseStreamCancelCount, 1);
        expect(service.current, const BillingSnapshot.initial());
        expect(service.current.product, isNull);
      },
    );

    test('subscribes before availability and product queries', () async {
      final client = _FakeBillingStoreClient(
        productResponse: _response(
          products: <iap.ProductDetails>[storeProduct],
        ),
      );
      final service = StoreBillingService(
        config: config,
        storage: FakeKeyValueStorage(),
        client: client,
      );
      addTearDown(service.dispose);

      await service.initialize();

      expect(client.callOrder, <String>[
        'purchaseStream',
        'isAvailable',
        'queryProductDetails',
      ]);
      expect(client.queriedProductIds, <String>{productId});
      expect(service.current.storeStatus, BillingStoreStatus.ready);
      expect(service.current.product?.id, productId);
      expect(service.current.product?.price, r'$4.99');
    });

    test('publishes unavailable state without querying products', () async {
      final client = _FakeBillingStoreClient(available: false);
      final service = StoreBillingService(
        config: config,
        storage: FakeKeyValueStorage(),
        client: client,
      );
      addTearDown(service.dispose);

      await service.initialize();

      expect(service.current.storeStatus, BillingStoreStatus.unavailable);
      expect(client.queryCount, 0);
    });

    test(
      'publishes product unavailable when configured product is missing',
      () async {
        final client = _FakeBillingStoreClient(
          productResponse: _response(notFoundIds: <String>[productId]),
        );
        final service = StoreBillingService(
          config: config,
          storage: FakeKeyValueStorage(),
          client: client,
        );
        addTearDown(service.dispose);

        await service.initialize();

        expect(
          service.current.storeStatus,
          BillingStoreStatus.productUnavailable,
        );
        expect(service.current.product, isNull);
      },
    );

    test('restores cached local entitlement as convenience state', () async {
      final storage = FakeKeyValueStorage();
      await storage.write(StorageKeys.cachedPremium, true);
      final client = _FakeBillingStoreClient(available: false);
      final service = StoreBillingService(
        config: config,
        storage: storage,
        client: client,
      );
      addTearDown(service.dispose);

      await service.initialize();

      expect(service.current.isPremium, isTrue);
      expect(service.current.storeStatus, BillingStoreStatus.unavailable);
    });

    test('records product query errors without exposing a product', () async {
      final client = _FakeBillingStoreClient(
        productResponse: _response(
          error: iap.IAPError(
            source: 'test',
            code: 'query_failed',
            message: 'Cannot query products',
          ),
        ),
      );
      final service = StoreBillingService(
        config: config,
        storage: FakeKeyValueStorage(),
        client: client,
      );
      addTearDown(service.dispose);

      await service.initialize();

      expect(
        service.current.storeStatus,
        BillingStoreStatus.productUnavailable,
      );
      expect(service.current.failure?.code, 'query_failed');
      expect(service.current.product, isNull);
    });
  });

  group('StoreBillingService purchases', () {
    late _FakeBillingStoreClient client;
    late FakeKeyValueStorage storage;
    late StoreBillingService service;

    setUp(() async {
      client = _FakeBillingStoreClient(
        productResponse: _response(
          products: <iap.ProductDetails>[storeProduct],
        ),
      );
      storage = FakeKeyValueStorage();
      service = StoreBillingService(
        config: config,
        storage: storage,
        client: client,
      );
      await service.initialize();
    });

    tearDown(() => service.dispose());

    test('starts a non-consumable purchase for the loaded product', () async {
      await service.purchasePremium();

      expect(service.current.purchaseStatus, BillingPurchaseStatus.starting);
      expect(client.buyCount, 1);
      expect(client.lastPurchaseParam?.productDetails, same(storeProduct));
    });

    test(
      'purchase calls are single-flight through the store response and stream',
      () async {
        client.buyCompleter = Completer<bool>();

        final first = service.purchasePremium();
        final second = service.purchasePremium();

        expect(second, same(first));
        expect(service.current.purchaseStatus, BillingPurchaseStatus.starting);
        expect(client.buyCount, 1);

        client.buyCompleter!.complete(true);
        await Future.wait(<Future<void>>[first, second]);
        await service.purchasePremium();
        expect(client.buyCount, 1);

        final cancelled = service.snapshots.firstWhere(
          (snapshot) =>
              snapshot.purchaseStatus == BillingPurchaseStatus.cancelled,
        );
        client.emit(<iap.PurchaseDetails>[
          _purchase(iap.PurchaseStatus.canceled),
        ]);
        await cancelled;
        await pumpEventQueue();
        client.buyCompleter = null;

        await service.purchasePremium();
        expect(client.buyCount, 2);
      },
    );

    test('records a purchase request rejected by the store', () async {
      client.buyResult = false;

      await service.purchasePremium();

      expect(service.current.purchaseStatus, BillingPurchaseStatus.error);
      expect(service.current.failure?.code, 'purchase_start_failed');
      expect(service.current.isPremium, isFalse);
    });

    test('pending never grants or acknowledges entitlement', () async {
      final pending = _purchase(iap.PurchaseStatus.pending);
      pending.pendingCompletePurchase = true;

      final snapshot = service.snapshots.firstWhere(
        (value) => value.purchaseStatus == BillingPurchaseStatus.pending,
      );
      client.emit(<iap.PurchaseDetails>[pending]);

      expect((await snapshot).isPremium, isFalse);
      expect(storage.writeHistory, isEmpty);
      expect(client.completedPurchases, isEmpty);
    });

    test('cancelled never grants or acknowledges entitlement', () async {
      final cancelled = _purchase(iap.PurchaseStatus.canceled);
      cancelled.pendingCompletePurchase = true;

      final snapshot = service.snapshots.firstWhere(
        (value) => value.purchaseStatus == BillingPurchaseStatus.cancelled,
      );
      client.emit(<iap.PurchaseDetails>[cancelled]);

      expect((await snapshot).isPremium, isFalse);
      expect(storage.writeHistory, isEmpty);
      expect(client.completedPurchases, isEmpty);
    });

    test('store errors never grant or acknowledge entitlement', () async {
      final failed = _purchase(iap.PurchaseStatus.error)
        ..error = iap.IAPError(
          source: 'test',
          code: 'card_declined',
          message: 'Card declined',
        )
        ..pendingCompletePurchase = true;

      final snapshot = service.snapshots.firstWhere(
        (value) => value.purchaseStatus == BillingPurchaseStatus.error,
      );
      client.emit(<iap.PurchaseDetails>[failed]);
      final result = await snapshot;

      expect(result.isPremium, isFalse);
      expect(result.failure?.code, 'card_declined');
      expect(storage.writeHistory, isEmpty);
      expect(client.completedPurchases, isEmpty);
    });

    test('purchased persists entitlement before acknowledgement', () async {
      final callOrder = <String>[];
      final orderedStorage = _RecordingStorage(callOrder);
      final orderedClient = _FakeBillingStoreClient(
        callOrder: callOrder,
        productResponse: _response(
          products: <iap.ProductDetails>[storeProduct],
        ),
      );
      final orderedService = StoreBillingService(
        config: config,
        storage: orderedStorage,
        client: orderedClient,
      );
      addTearDown(orderedService.dispose);
      await orderedService.initialize();
      callOrder.clear();
      final purchase = _purchase(iap.PurchaseStatus.purchased)
        ..pendingCompletePurchase = true;

      final snapshot = orderedService.snapshots.firstWhere(
        (value) => value.purchaseStatus == BillingPurchaseStatus.purchased,
      );
      orderedClient.emit(<iap.PurchaseDetails>[purchase]);
      final result = await snapshot;
      await pumpEventQueue();

      expect(result.isPremium, isTrue);
      expect(await orderedStorage.read(StorageKeys.cachedPremium), isTrue);
      expect(callOrder, <String>['persistEntitlement', 'completePurchase']);
      expect(orderedClient.completedPurchases, <iap.PurchaseDetails>[purchase]);
    });

    test(
      'restored persists entitlement and acknowledges the purchase',
      () async {
        final purchase = _purchase(iap.PurchaseStatus.restored)
          ..pendingCompletePurchase = true;
        final snapshot = service.snapshots.firstWhere(
          (value) => value.purchaseStatus == BillingPurchaseStatus.restored,
        );

        client.emit(<iap.PurchaseDetails>[purchase]);
        final result = await snapshot;
        await pumpEventQueue();

        expect(result.isPremium, isTrue);
        expect(await storage.read(StorageKeys.cachedPremium), isTrue);
        expect(client.completedPurchases, <iap.PurchaseDetails>[purchase]);
      },
    );

    test(
      'persistence failure records error and leaves purchase unacknowledged',
      () async {
        final failure = StateError('disk full');
        final failingClient = _FakeBillingStoreClient(
          productResponse: _response(
            products: <iap.ProductDetails>[storeProduct],
          ),
        );
        final failingService = StoreBillingService(
          config: config,
          storage: _FailingWriteStorage(failure),
          client: failingClient,
        );
        addTearDown(failingService.dispose);
        await failingService.initialize();
        final purchase = _purchase(iap.PurchaseStatus.purchased)
          ..pendingCompletePurchase = true;
        final snapshot = failingService.snapshots.firstWhere(
          (value) => value.failure?.code == 'entitlement_persistence_failed',
        );

        failingClient.emit(<iap.PurchaseDetails>[purchase]);
        final result = await snapshot;

        expect(result.isPremium, isFalse);
        expect(result.purchaseStatus, BillingPurchaseStatus.error);
        expect(failingClient.completedPurchases, isEmpty);
      },
    );

    test(
      'completed restore is single-flight and does not grant premium',
      () async {
        client.restoreCompleter = Completer<void>();

        final first = service.restorePurchases();
        final second = service.restorePurchases();

        expect(second, same(first));
        expect(service.current.purchaseStatus.name, 'restoring');
        expect(client.restoreCount, 1);
        expect(service.current.isPremium, isFalse);
        await service.purchasePremium();
        expect(client.buyCount, 0);

        client.restoreCompleter!.complete();
        await Future.wait(<Future<void>>[first, second]);

        expect(service.current.purchaseStatus.name, 'restoreCompleted');
        expect(service.current.isPremium, isFalse);
        expect(client.restoreCount, 1);
      },
    );

    test('successful delayed restore wins over the empty outcome', () async {
      client.restoreCompleter = Completer<void>();
      final command = service.restorePurchases();
      final restored = service.snapshots.firstWhere(
        (snapshot) => snapshot.purchaseStatus == BillingPurchaseStatus.restored,
      );

      client.emit(<iap.PurchaseDetails>[
        _purchase(iap.PurchaseStatus.restored),
      ]);
      await restored;
      client.restoreCompleter!.complete();
      await command;

      expect(service.current.purchaseStatus, BillingPurchaseStatus.restored);
      expect(service.current.isPremium, isTrue);
    });

    test(
      'accepts a restored update emitted after the store method returns',
      () async {
        final command = service.restorePurchases();
        await client.restoreReturned.future;
        await command;

        expect(
          service.current.purchaseStatus,
          BillingPurchaseStatus.restoreCompleted,
        );

        final restored = service.snapshots.firstWhere(
          (snapshot) =>
              snapshot.purchaseStatus == BillingPurchaseStatus.restored,
        );
        client.emit(<iap.PurchaseDetails>[
          _purchase(iap.PurchaseStatus.restored),
        ]);
        await restored;

        expect(service.current.purchaseStatus, BillingPurchaseStatus.restored);
        expect(service.current.isPremium, isTrue);
      },
    );

    test(
      'failed restore transitions from restoring to a recorded error',
      () async {
        client.restoreFailure = StateError('restore unavailable');
        final statuses = <String>[];
        final subscription = service.snapshots.listen(
          (snapshot) => statuses.add(snapshot.purchaseStatus.name),
        );
        addTearDown(subscription.cancel);

        await service.restorePurchases();

        expect(statuses, <String>['restoring', 'error']);
        expect(service.current.failure?.code, 'purchase_restore_failed');
        expect(service.current.isPremium, isFalse);
      },
    );
  });

  test(
    'dispose lets persisted in-flight purchase acknowledge exactly once without publishing',
    () async {
      final callOrder = <String>[];
      final storage = _BlockingEntitlementWriteStorage(callOrder);
      final client = _FakeBillingStoreClient(
        callOrder: callOrder,
        productResponse: _response(
          products: <iap.ProductDetails>[storeProduct],
        ),
      );
      final service = StoreBillingService(
        config: config,
        storage: storage,
        client: client,
      );
      await service.initialize();
      callOrder.clear();
      final purchase = _purchase(iap.PurchaseStatus.purchased)
        ..pendingCompletePurchase = true;

      client.emit(<iap.PurchaseDetails>[purchase]);
      await storage.writeStarted.future;
      var disposeCompleted = false;
      final disposal = service.dispose().whenComplete(
        () => disposeCompleted = true,
      );
      await pumpEventQueue();

      expect(disposeCompleted, isFalse);
      storage.releaseWrite();
      await disposal;

      expect(callOrder, <String>['persistEntitlement', 'completePurchase']);
      expect(client.completedPurchases, <iap.PurchaseDetails>[purchase]);
      expect(await storage.read(StorageKeys.cachedPremium), isTrue);
      expect(service.current.isPremium, isFalse);
      expect(service.current.purchaseStatus, BillingPurchaseStatus.idle);
    },
  );

  test('dispose cancels purchase updates and is idempotent', () async {
    final client = _FakeBillingStoreClient(
      productResponse: _response(products: <iap.ProductDetails>[storeProduct]),
    );
    final service = StoreBillingService(
      config: config,
      storage: FakeKeyValueStorage(),
      client: client,
    );
    await service.initialize();

    await service.dispose();
    await service.dispose();
    client.emit(<iap.PurchaseDetails>[_purchase(iap.PurchaseStatus.purchased)]);
    await pumpEventQueue();

    expect(client.purchaseStreamCancelCount, 1);
    expect(service.current.isPremium, isFalse);
    await expectLater(service.purchasePremium(), throwsStateError);
  });
}

iap.ProductDetailsResponse _response({
  List<iap.ProductDetails> products = const <iap.ProductDetails>[],
  List<String> notFoundIds = const <String>[],
  iap.IAPError? error,
}) {
  return iap.ProductDetailsResponse(
    productDetails: products,
    notFoundIDs: notFoundIds,
    error: error,
  );
}

iap.PurchaseDetails _purchase(iap.PurchaseStatus status) {
  return iap.PurchaseDetails(
    purchaseID: 'purchase-id',
    productID: 'launchkit_premium',
    verificationData: iap.PurchaseVerificationData(
      localVerificationData: 'local',
      serverVerificationData: 'server',
      source: 'test',
    ),
    transactionDate: '1',
    status: status,
  );
}

final class _FakeBillingStoreClient implements BillingStoreClient {
  _FakeBillingStoreClient({
    this.available = true,
    iap.ProductDetailsResponse? productResponse,
    List<String>? callOrder,
  }) : productResponse = productResponse ?? _response(),
       callOrder = callOrder ?? <String>[] {
    _purchases = StreamController<List<iap.PurchaseDetails>>.broadcast(
      sync: true,
      onCancel: () => purchaseStreamCancelCount += 1,
    );
  }

  final bool available;
  final iap.ProductDetailsResponse productResponse;
  final List<String> callOrder;
  late final StreamController<List<iap.PurchaseDetails>> _purchases;

  bool buyResult = true;
  Completer<bool>? availabilityCompleter;
  Completer<iap.ProductDetailsResponse>? productResponseCompleter;
  Completer<bool>? buyCompleter;
  Completer<void>? restoreCompleter;
  final Completer<void> restoreReturned = Completer<void>();
  Object? restoreFailure;
  int buyCount = 0;
  int queryCount = 0;
  int restoreCount = 0;
  int purchaseStreamCancelCount = 0;
  Set<String>? queriedProductIds;
  iap.PurchaseParam? lastPurchaseParam;
  final List<iap.PurchaseDetails> completedPurchases = <iap.PurchaseDetails>[];

  void emit(List<iap.PurchaseDetails> purchases) => _purchases.add(purchases);

  @override
  Stream<List<iap.PurchaseDetails>> get purchaseStream {
    callOrder.add('purchaseStream');
    return _purchases.stream;
  }

  @override
  Future<bool> isAvailable() async {
    callOrder.add('isAvailable');
    final completer = availabilityCompleter;
    if (completer != null) {
      return completer.future;
    }
    return available;
  }

  @override
  Future<iap.ProductDetailsResponse> queryProductDetails(
    Set<String> productIds,
  ) async {
    callOrder.add('queryProductDetails');
    queryCount += 1;
    queriedProductIds = productIds;
    final completer = productResponseCompleter;
    if (completer != null) {
      return completer.future;
    }
    return productResponse;
  }

  @override
  Future<bool> buyNonConsumable(iap.PurchaseParam purchaseParam) async {
    callOrder.add('buyNonConsumable');
    buyCount += 1;
    lastPurchaseParam = purchaseParam;
    final completer = buyCompleter;
    if (completer != null) {
      return completer.future;
    }
    return buyResult;
  }

  @override
  Future<void> restorePurchases() async {
    callOrder.add('restorePurchases');
    restoreCount += 1;
    final failure = restoreFailure;
    if (failure != null) {
      throw failure;
    }
    final completer = restoreCompleter;
    if (completer != null) {
      await completer.future;
    }
    if (!restoreReturned.isCompleted) {
      restoreReturned.complete();
    }
  }

  @override
  Future<void> completePurchase(iap.PurchaseDetails purchase) async {
    callOrder.add('completePurchase');
    completedPurchases.add(purchase);
  }
}

final class _BlockingReadStorage extends MemoryKeyValueStorage {
  final Completer<void> readStarted = Completer<void>();
  final Completer<void> _readRelease = Completer<void>();

  void releaseRead() => _readRelease.complete();

  @override
  Future<T?> read<T>(StorageKey<T> key) async {
    if (key.name == StorageKeys.cachedPremium.name) {
      if (!readStarted.isCompleted) {
        readStarted.complete();
      }
      await _readRelease.future;
    }
    return super.read(key);
  }
}

final class _RecordingStorage extends MemoryKeyValueStorage {
  _RecordingStorage(this.callOrder);

  final List<String> callOrder;

  @override
  Future<void> write<T>(StorageKey<T> key, T value) async {
    if (key.name == StorageKeys.cachedPremium.name) {
      callOrder.add('persistEntitlement');
    }
    await super.write(key, value);
  }
}

final class _BlockingEntitlementWriteStorage extends MemoryKeyValueStorage {
  _BlockingEntitlementWriteStorage(this.callOrder);

  final List<String> callOrder;
  final Completer<void> writeStarted = Completer<void>();
  final Completer<void> _writeRelease = Completer<void>();

  void releaseWrite() => _writeRelease.complete();

  @override
  Future<void> write<T>(StorageKey<T> key, T value) async {
    if (key.name == StorageKeys.cachedPremium.name) {
      writeStarted.complete();
      await _writeRelease.future;
    }
    await super.write(key, value);
    if (key.name == StorageKeys.cachedPremium.name) {
      callOrder.add('persistEntitlement');
    }
  }
}

final class _FailingWriteStorage extends MemoryKeyValueStorage {
  _FailingWriteStorage(this.failure);

  final Object failure;

  @override
  Future<void> write<T>(StorageKey<T> key, T value) async {
    throw failure;
  }
}
