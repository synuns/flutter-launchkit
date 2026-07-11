enum BillingStoreStatus { loading, unavailable, productUnavailable, ready }

enum BillingPurchaseStatus {
  idle,
  starting,
  pending,
  restoring,
  restoreCompleted,
  cancelled,
  error,
  purchased,
  restored,
}

final class BillingProduct {
  const BillingProduct({
    required this.id,
    required this.title,
    required this.description,
    required this.price,
    required this.rawPrice,
    required this.currencyCode,
  });

  final String id;
  final String title;
  final String description;
  final String price;
  final double rawPrice;
  final String currencyCode;

  @override
  bool operator ==(Object other) {
    return other is BillingProduct &&
        other.id == id &&
        other.title == title &&
        other.description == description &&
        other.price == price &&
        other.rawPrice == rawPrice &&
        other.currencyCode == currencyCode;
  }

  @override
  int get hashCode =>
      Object.hash(id, title, description, price, rawPrice, currencyCode);

  @override
  String toString() {
    return 'BillingProduct(id: $id, title: $title, price: $price, '
        'currencyCode: $currencyCode)';
  }
}

final class BillingFailure {
  const BillingFailure({required this.code, required this.message});

  final String code;
  final String message;

  @override
  bool operator ==(Object other) {
    return other is BillingFailure &&
        other.code == code &&
        other.message == message;
  }

  @override
  int get hashCode => Object.hash(code, message);

  @override
  String toString() => 'BillingFailure(code: $code, message: $message)';
}

const Object _notProvided = Object();

final class BillingSnapshot {
  const BillingSnapshot({
    this.storeStatus = BillingStoreStatus.loading,
    this.product,
    this.purchaseStatus = BillingPurchaseStatus.idle,
    this.isPremium = false,
    this.failure,
  });

  const BillingSnapshot.initial({bool cachedPremium = false})
    : this(isPremium: cachedPremium);

  final BillingStoreStatus storeStatus;
  final BillingProduct? product;
  final BillingPurchaseStatus purchaseStatus;
  final bool isPremium;
  final BillingFailure? failure;

  BillingSnapshot copyWith({
    BillingStoreStatus? storeStatus,
    Object? product = _notProvided,
    BillingPurchaseStatus? purchaseStatus,
    bool? isPremium,
    Object? failure = _notProvided,
  }) {
    return BillingSnapshot(
      storeStatus: storeStatus ?? this.storeStatus,
      product: identical(product, _notProvided)
          ? this.product
          : product as BillingProduct?,
      purchaseStatus: purchaseStatus ?? this.purchaseStatus,
      isPremium: isPremium ?? this.isPremium,
      failure: identical(failure, _notProvided)
          ? this.failure
          : failure as BillingFailure?,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is BillingSnapshot &&
        other.storeStatus == storeStatus &&
        other.product == product &&
        other.purchaseStatus == purchaseStatus &&
        other.isPremium == isPremium &&
        other.failure == failure;
  }

  @override
  int get hashCode =>
      Object.hash(storeStatus, product, purchaseStatus, isPremium, failure);

  @override
  String toString() {
    return 'BillingSnapshot(storeStatus: $storeStatus, product: $product, '
        'purchaseStatus: $purchaseStatus, isPremium: $isPremium, '
        'failure: $failure)';
  }
}
