import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:launchkit/app/providers.dart';
import 'package:launchkit/core/analytics/analytics_events.dart';
import 'package:launchkit/core/billing/billing_models.dart';
import 'package:launchkit/core/billing/billing_providers.dart';
import 'package:launchkit/core/billing/billing_service.dart';
import 'package:launchkit/core/storage/storage_keys.dart';

final AsyncNotifierProvider<PremiumController, BillingSnapshot>
premiumControllerProvider =
    AsyncNotifierProvider<PremiumController, BillingSnapshot>(
      PremiumController.new,
    );

final NotifierProvider<PremiumOverrideController, bool?>
premiumOverrideControllerProvider =
    NotifierProvider<PremiumOverrideController, bool?>(
      PremiumOverrideController.new,
    );

final Provider<bool> effectivePremiumProvider = Provider<bool>((Ref ref) {
  final startupSettings = ref.watch(startupSettingsProvider);
  final actualEntitlement =
      ref.watch(premiumControllerProvider).value?.isPremium ??
      startupSettings.cachedPremium;
  if (!ref.watch(appConfigProvider).isDevelopment) {
    return actualEntitlement;
  }

  return ref.watch(premiumOverrideControllerProvider) ?? actualEntitlement;
});

final class PremiumController extends AsyncNotifier<BillingSnapshot> {
  StreamSubscription<BillingSnapshot>? _snapshotSubscription;
  Future<void>? _purchaseCommand;
  Future<void>? _restoreCommand;
  BillingPurchaseStatus _lastPurchaseStatus = BillingPurchaseStatus.idle;

  @override
  Future<BillingSnapshot> build() async {
    final billing = ref.watch(billingServiceProvider);
    _lastPurchaseStatus = billing.current.purchaseStatus;
    _snapshotSubscription = billing.snapshots.listen(
      _handleSnapshot,
      onError: _handleSnapshotError,
    );
    ref.onDispose(() {
      unawaited(_snapshotSubscription?.cancel());
      _snapshotSubscription = null;
    });

    await billing.initialize();
    return billing.current;
  }

  Future<void> recordPageViewed() {
    return _logAnalytics(AnalyticsEvents.premiumPageViewed);
  }

  Future<void> purchasePremium() {
    final activeCommand = _purchaseCommand;
    if (activeCommand != null) {
      return activeCommand;
    }
    if (_commandIsBusy) {
      return Future<void>.value();
    }

    final billing = ref.read(billingServiceProvider);
    final product = state.value?.product ?? billing.current.product;
    final command = _runPurchaseCommand(billing, product);
    _purchaseCommand = command;
    return command;
  }

  Future<void> _runPurchaseCommand(
    BillingService billing,
    BillingProduct? product,
  ) async {
    final billingCommand = billing.purchasePremium();
    final analyticsCommand = _logAnalytics(
      AnalyticsEvents.purchaseStarted,
      parameters: product == null
          ? null
          : <String, Object>{AnalyticsParameters.productId: product.id},
    );
    try {
      await (billingCommand, analyticsCommand).wait;
    } finally {
      _purchaseCommand = null;
    }
  }

  Future<void> restorePurchases() {
    final activeCommand = _restoreCommand;
    if (activeCommand != null) {
      return activeCommand;
    }
    if (_commandIsBusy) {
      return Future<void>.value();
    }

    final command = _runRestoreCommand();
    _restoreCommand = command;
    return command;
  }

  Future<void> _runRestoreCommand() async {
    try {
      await ref.read(billingServiceProvider).restorePurchases();
    } finally {
      _restoreCommand = null;
    }
  }

  void _handleSnapshot(BillingSnapshot snapshot) {
    final previousStatus = _lastPurchaseStatus;
    _lastPurchaseStatus = snapshot.purchaseStatus;
    state = AsyncValue<BillingSnapshot>.data(snapshot);

    final completed = switch (snapshot.purchaseStatus) {
      BillingPurchaseStatus.purchased || BillingPurchaseStatus.restored =>
        previousStatus != snapshot.purchaseStatus,
      BillingPurchaseStatus.idle ||
      BillingPurchaseStatus.starting ||
      BillingPurchaseStatus.pending ||
      BillingPurchaseStatus.restoring ||
      BillingPurchaseStatus.restoreCompleted ||
      BillingPurchaseStatus.cancelled ||
      BillingPurchaseStatus.error => false,
    };
    if (!completed) {
      return;
    }

    final parameters = <String, Object>{
      AnalyticsParameters.source: snapshot.purchaseStatus.name,
    };
    final productId = snapshot.product?.id;
    if (productId != null) {
      parameters[AnalyticsParameters.productId] = productId;
    }
    unawaited(
      _logAnalytics(AnalyticsEvents.purchaseCompleted, parameters: parameters),
    );
  }

  void _handleSnapshotError(Object error, StackTrace stackTrace) {
    state = AsyncValue<BillingSnapshot>.error(error, stackTrace);
    ref
        .read(appLoggerProvider)
        .error(
          'The billing snapshot stream failed.',
          error: error,
          stackTrace: stackTrace,
        );
  }

  Future<void> _logAnalytics(
    String name, {
    Map<String, Object>? parameters,
  }) async {
    try {
      await ref
          .read(analyticsServiceProvider)
          .logEvent(name, parameters: parameters);
    } catch (error, stackTrace) {
      ref
          .read(appLoggerProvider)
          .error(
            'Failed to record premium analytics event $name.',
            error: error,
            stackTrace: stackTrace,
          );
    }
  }

  bool get _commandIsBusy {
    final status = state.value?.purchaseStatus;
    return status == BillingPurchaseStatus.starting ||
        status == BillingPurchaseStatus.pending ||
        status == BillingPurchaseStatus.restoring;
  }
}

final class PremiumOverrideController extends Notifier<bool?> {
  Future<void> _persistenceQueue = Future<void>.value();
  int _pendingPersistenceCount = 0;

  @override
  bool? build() {
    if (!ref.watch(appConfigProvider).isDevelopment) {
      return null;
    }
    return ref.watch(startupSettingsProvider).developmentPremiumOverride;
  }

  Future<void> setOverride(bool? value) {
    if (!ref.read(appConfigProvider).isDevelopment) {
      return Future<void>.error(
        UnsupportedError(
          'Premium overrides are available only in development.',
        ),
      );
    }
    if (_pendingPersistenceCount == 0 && state == value) {
      return Future<void>.value();
    }

    final previousPersistence = _persistenceQueue;
    _pendingPersistenceCount += 1;
    final persistence = _persistAfter(previousPersistence, value);
    _persistenceQueue = persistence;
    return persistence;
  }

  Future<void> _persistAfter(
    Future<void> previousPersistence,
    bool? value,
  ) async {
    await previousPersistence;
    try {
      final storage = ref.read(keyValueStorageProvider);
      if (value == null) {
        await storage.remove(StorageKeys.developmentPremiumOverride);
      } else {
        await storage.write(StorageKeys.developmentPremiumOverride, value);
      }
      state = value;
    } catch (error, stackTrace) {
      ref
          .read(appLoggerProvider)
          .error(
            'Failed to persist the development premium override.',
            error: error,
            stackTrace: stackTrace,
          );
    } finally {
      _pendingPersistenceCount -= 1;
    }
  }
}
