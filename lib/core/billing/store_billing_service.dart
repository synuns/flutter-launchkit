import 'dart:async';

import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:launchkit/app/config/app_config.dart';
import 'package:launchkit/core/billing/billing_models.dart';
import 'package:launchkit/core/billing/billing_service.dart';
import 'package:launchkit/core/logging/app_logger.dart';
import 'package:launchkit/core/logging/no_op_app_logger.dart';
import 'package:launchkit/core/storage/key_value_storage.dart';
import 'package:launchkit/core/storage/storage_keys.dart';

abstract interface class BillingStoreClient {
  Stream<List<PurchaseDetails>> get purchaseStream;

  Future<bool> isAvailable();

  Future<ProductDetailsResponse> queryProductDetails(Set<String> productIds);

  Future<bool> buyNonConsumable(PurchaseParam purchaseParam);

  Future<void> restorePurchases();

  Future<void> completePurchase(PurchaseDetails purchase);
}

final class InAppPurchaseBillingStoreClient implements BillingStoreClient {
  InAppPurchaseBillingStoreClient({InAppPurchase? inAppPurchase})
    : _inAppPurchase = inAppPurchase ?? InAppPurchase.instance;

  final InAppPurchase _inAppPurchase;

  @override
  Stream<List<PurchaseDetails>> get purchaseStream =>
      _inAppPurchase.purchaseStream;

  @override
  Future<bool> isAvailable() => _inAppPurchase.isAvailable();

  @override
  Future<ProductDetailsResponse> queryProductDetails(Set<String> productIds) {
    return _inAppPurchase.queryProductDetails(productIds);
  }

  @override
  Future<bool> buyNonConsumable(PurchaseParam purchaseParam) {
    return _inAppPurchase.buyNonConsumable(purchaseParam: purchaseParam);
  }

  @override
  Future<void> restorePurchases() => _inAppPurchase.restorePurchases();

  @override
  Future<void> completePurchase(PurchaseDetails purchase) {
    return _inAppPurchase.completePurchase(purchase);
  }
}

/// Store-backed billing with a locally cached convenience entitlement.
///
/// The cache is not secure receipt verification. Apps that require fraud
/// resistance, cross-device authority, subscriptions, or protected server
/// resources must validate purchases on a trusted server.
final class StoreBillingService implements BillingService {
  factory StoreBillingService({
    required AppConfig config,
    required KeyValueStorage storage,
    BillingStoreClient? client,
    AppLogger logger = const NoOpAppLogger(),
  }) {
    return StoreBillingService._(
      config,
      storage,
      client ?? InAppPurchaseBillingStoreClient(),
      logger,
    );
  }

  StoreBillingService._(
    this._config,
    this._storage,
    this._client,
    this._logger,
  );

  final AppConfig _config;
  final KeyValueStorage _storage;
  final BillingStoreClient _client;
  final AppLogger _logger;
  final StreamController<BillingSnapshot> _snapshots =
      StreamController<BillingSnapshot>.broadcast(sync: true);

  BillingSnapshot _current = const BillingSnapshot.initial();
  ProductDetails? _storeProduct;
  StreamSubscription<List<PurchaseDetails>>? _purchaseSubscription;
  Future<void> _purchaseProcessing = Future<void>.value();
  Future<void>? _initialization;
  Future<void>? _purchaseCommand;
  Future<void>? _restoreCommand;
  bool _disposed = false;

  @override
  BillingSnapshot get current => _current;

  @override
  Stream<BillingSnapshot> get snapshots => _snapshots.stream;

  @override
  Future<void> initialize() {
    if (_disposed) {
      return _disposedError();
    }
    return _initialization ??= _initialize();
  }

  Future<void> _initialize() async {
    // Purchase updates must be observed before any store/product query so a
    // transaction delivered during startup cannot be missed.
    _purchaseSubscription = _client.purchaseStream.listen(
      _enqueuePurchases,
      onError: _handlePurchaseStreamError,
    );

    await _restoreCachedEntitlement();
    if (_disposed) {
      return;
    }

    final available = await _readAvailability();
    if (_disposed) {
      return;
    }
    if (!available) {
      _publish(
        _current.copyWith(
          storeStatus: BillingStoreStatus.unavailable,
          product: null,
        ),
      );
      return;
    }

    final productId = _config.premiumProductId;
    if (productId == null) {
      _publish(
        _current.copyWith(
          storeStatus: BillingStoreStatus.productUnavailable,
          product: null,
          failure: const BillingFailure(
            code: 'premium_product_not_configured',
            message: 'The premium product is not configured.',
          ),
        ),
      );
      return;
    }

    await _loadProduct(productId);
  }

  Future<void> _restoreCachedEntitlement() async {
    try {
      final cachedPremium =
          await _storage.read(StorageKeys.cachedPremium) ?? false;
      if (_disposed) {
        return;
      }
      _current = _current.copyWith(isPremium: cachedPremium);
    } catch (error, stackTrace) {
      if (_disposed) {
        return;
      }
      _recordLog(
        'Failed to read the cached premium entitlement.',
        error,
        stackTrace,
      );
      _current = _current.copyWith(
        failure: BillingFailure(
          code: 'entitlement_read_failed',
          message: error.toString(),
        ),
      );
    }
  }

  Future<bool> _readAvailability() async {
    try {
      final available = await _client.isAvailable();
      return available;
    } catch (error, stackTrace) {
      if (_disposed) {
        return false;
      }
      _recordLog('Failed to check store availability.', error, stackTrace);
      _current = _current.copyWith(
        failure: BillingFailure(
          code: 'store_availability_failed',
          message: error.toString(),
        ),
      );
      return false;
    }
  }

  Future<void> _loadProduct(String productId) async {
    try {
      final response = await _client.queryProductDetails(<String>{productId});
      if (_disposed) {
        return;
      }
      final queryError = response.error;
      if (queryError != null) {
        _publish(
          _current.copyWith(
            storeStatus: BillingStoreStatus.productUnavailable,
            product: null,
            failure: BillingFailure(
              code: queryError.code,
              message: queryError.message,
            ),
          ),
        );
        return;
      }

      ProductDetails? matchingProduct;
      for (final product in response.productDetails) {
        if (product.id == productId) {
          matchingProduct = product;
          break;
        }
      }
      if (matchingProduct == null) {
        _storeProduct = null;
        _publish(
          _current.copyWith(
            storeStatus: BillingStoreStatus.productUnavailable,
            product: null,
            failure: null,
          ),
        );
        return;
      }

      _storeProduct = matchingProduct;
      _publish(
        _current.copyWith(
          storeStatus: BillingStoreStatus.ready,
          product: _toBillingProduct(matchingProduct),
          failure: null,
        ),
      );
    } catch (error, stackTrace) {
      if (_disposed) {
        return;
      }
      _storeProduct = null;
      _recordLog('Failed to query the premium product.', error, stackTrace);
      _publish(
        _current.copyWith(
          storeStatus: BillingStoreStatus.productUnavailable,
          product: null,
          failure: BillingFailure(
            code: 'product_query_failed',
            message: error.toString(),
          ),
        ),
      );
    }
  }

  @override
  Future<void> purchasePremium() {
    if (_disposed) {
      return _disposedError();
    }
    final activeCommand = _purchaseCommand;
    if (activeCommand != null) {
      return activeCommand;
    }
    if (_commandIsBusy) {
      return Future<void>.value();
    }

    final product = _current.product;
    final storeProduct = _storeProduct;
    if (_current.storeStatus != BillingStoreStatus.ready ||
        product == null ||
        storeProduct == null) {
      _publishPurchaseFailure(
        const BillingFailure(
          code: 'premium_product_not_ready',
          message: 'The premium product is not ready for purchase.',
        ),
      );
      return Future<void>.value();
    }

    final command = _startPurchase(storeProduct);
    _purchaseCommand = command;
    return command;
  }

  Future<void> _startPurchase(ProductDetails storeProduct) async {
    _publish(
      _current.copyWith(
        purchaseStatus: BillingPurchaseStatus.starting,
        failure: null,
      ),
    );

    try {
      final started = await _client.buyNonConsumable(
        PurchaseParam(productDetails: storeProduct),
      );
      if (!started) {
        _publishPurchaseFailure(
          const BillingFailure(
            code: 'purchase_start_failed',
            message: 'The store rejected the purchase request.',
          ),
        );
      }
    } catch (error, stackTrace) {
      if (!_disposed) {
        _recordLog('Failed to start the premium purchase.', error, stackTrace);
        _publishPurchaseFailure(
          BillingFailure(
            code: 'purchase_start_failed',
            message: error.toString(),
          ),
        );
      }
    } finally {
      _purchaseCommand = null;
    }
  }

  @override
  Future<void> restorePurchases() {
    if (_disposed) {
      return _disposedError();
    }
    final activeCommand = _restoreCommand;
    if (activeCommand != null) {
      return activeCommand;
    }
    if (_commandIsBusy) {
      return Future<void>.value();
    }

    final command = _startRestore();
    _restoreCommand = command;
    return command;
  }

  Future<void> _startRestore() async {
    _publish(
      _current.copyWith(
        purchaseStatus: BillingPurchaseStatus.restoring,
        failure: null,
      ),
    );
    try {
      await _client.restorePurchases();
      await _purchaseProcessing;
      if (!_disposed &&
          _current.purchaseStatus == BillingPurchaseStatus.restoring) {
        _publish(
          _current.copyWith(
            purchaseStatus: BillingPurchaseStatus.restoreCompleted,
            failure: null,
          ),
        );
      }
    } catch (error, stackTrace) {
      if (!_disposed) {
        _recordLog('Failed to restore purchases.', error, stackTrace);
        _publishPurchaseFailure(
          BillingFailure(
            code: 'purchase_restore_failed',
            message: error.toString(),
          ),
        );
      }
    } finally {
      _restoreCommand = null;
    }
  }

  void _enqueuePurchases(List<PurchaseDetails> purchases) {
    final previousProcessing = _purchaseProcessing;
    _purchaseProcessing = _processAfterCurrentQueue(
      previousProcessing,
      purchases,
    );
  }

  Future<void> _processAfterCurrentQueue(
    Future<void> previousProcessing,
    List<PurchaseDetails> purchases,
  ) async {
    try {
      await previousProcessing;
      for (final purchase in purchases) {
        await _processPurchase(purchase);
      }
    } catch (error, stackTrace) {
      _recordLog('Failed to process a purchase update.', error, stackTrace);
      _publishPurchaseFailure(
        BillingFailure(
          code: 'purchase_processing_failed',
          message: error.toString(),
        ),
      );
    }
  }

  Future<void> _processPurchase(PurchaseDetails purchase) async {
    if (purchase.productID != _config.premiumProductId) {
      return;
    }

    switch (purchase.status) {
      case PurchaseStatus.pending:
        _publish(
          _current.copyWith(
            purchaseStatus: BillingPurchaseStatus.pending,
            failure: null,
          ),
        );
      case PurchaseStatus.canceled:
        _publish(
          _current.copyWith(
            purchaseStatus: BillingPurchaseStatus.cancelled,
            failure: null,
          ),
        );
      case PurchaseStatus.error:
        final error = purchase.error;
        _publishPurchaseFailure(
          BillingFailure(
            code: error?.code ?? 'purchase_failed',
            message: error?.message ?? 'The purchase failed.',
          ),
        );
      case PurchaseStatus.purchased:
        await _grantAndComplete(purchase, BillingPurchaseStatus.purchased);
      case PurchaseStatus.restored:
        await _grantAndComplete(purchase, BillingPurchaseStatus.restored);
    }
  }

  Future<void> _grantAndComplete(
    PurchaseDetails purchase,
    BillingPurchaseStatus status,
  ) async {
    try {
      await _storage.write(StorageKeys.cachedPremium, true);
    } catch (error, stackTrace) {
      _recordLog('Failed to persist premium entitlement.', error, stackTrace);
      _publishPurchaseFailure(
        BillingFailure(
          code: 'entitlement_persistence_failed',
          message: error.toString(),
        ),
      );
      return;
    }

    if (!_disposed) {
      _publish(
        _current.copyWith(
          purchaseStatus: status,
          isPremium: true,
          failure: null,
        ),
      );
    }

    if (!purchase.pendingCompletePurchase) {
      return;
    }
    try {
      await _client.completePurchase(purchase);
    } catch (error, stackTrace) {
      _recordLog(
        'Failed to acknowledge the premium purchase.',
        error,
        stackTrace,
      );
      _publish(
        _current.copyWith(
          failure: BillingFailure(
            code: 'purchase_completion_failed',
            message: error.toString(),
          ),
        ),
      );
    }
  }

  void _handlePurchaseStreamError(Object error, StackTrace stackTrace) {
    _recordLog('The purchase update stream failed.', error, stackTrace);
    _publishPurchaseFailure(
      BillingFailure(code: 'purchase_stream_failed', message: error.toString()),
    );
  }

  void _publishPurchaseFailure(BillingFailure failure) {
    _publish(
      _current.copyWith(
        purchaseStatus: BillingPurchaseStatus.error,
        failure: failure,
      ),
    );
  }

  void _publish(BillingSnapshot snapshot) {
    if (_disposed) {
      return;
    }
    _current = snapshot;
    if (!_snapshots.isClosed) {
      _snapshots.add(snapshot);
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

  BillingProduct _toBillingProduct(ProductDetails product) {
    return BillingProduct(
      id: product.id,
      title: product.title,
      description: product.description,
      price: product.price,
      rawPrice: product.rawPrice,
      currencyCode: product.currencyCode,
    );
  }

  void _recordLog(String message, Object error, StackTrace stackTrace) {
    _logger.error(message, error: error, stackTrace: stackTrace);
  }

  Future<void> _disposedError() =>
      Future<void>.error(StateError('StoreBillingService has been disposed.'));

  @override
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    await _purchaseSubscription?.cancel();
    await _purchaseProcessing;
    await _snapshots.close();
  }
}
