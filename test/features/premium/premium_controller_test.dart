import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:launchkit/app/config/app_config.dart';
import 'package:launchkit/app/providers.dart';
import 'package:launchkit/core/analytics/analytics_events.dart';
import 'package:launchkit/core/analytics/analytics_service.dart';
import 'package:launchkit/core/analytics/fake_analytics_service.dart';
import 'package:launchkit/core/billing/billing_models.dart';
import 'package:launchkit/core/billing/billing_providers.dart';
import 'package:launchkit/core/billing/fake_billing_service.dart';
import 'package:launchkit/core/storage/fake_key_value_storage.dart';
import 'package:launchkit/core/storage/key_value_storage.dart';
import 'package:launchkit/core/storage/memory_key_value_storage.dart';
import 'package:launchkit/core/storage/startup_settings.dart';
import 'package:launchkit/core/storage/storage_key.dart';
import 'package:launchkit/core/storage/storage_keys.dart';
import 'package:launchkit/features/premium/premium_controller.dart';

void main() {
  const product = BillingProduct(
    id: 'launchkit_premium',
    title: 'LaunchKit Premium',
    description: 'Remove ads',
    price: r'$4.99',
    rawPrice: 4.99,
    currencyCode: 'USD',
  );
  const readySnapshot = BillingSnapshot(
    storeStatus: BillingStoreStatus.ready,
    product: product,
  );

  group('PremiumController', () {
    test('initializes billing and exposes its current snapshot', () async {
      final billing = FakeBillingService(initialSnapshot: readySnapshot);
      final analytics = FakeAnalyticsService();
      final container = _createContainer(
        billing: billing,
        analytics: analytics,
      );
      addTearDown(container.dispose);
      addTearDown(billing.dispose);

      final snapshot = await container.read(premiumControllerProvider.future);

      expect(snapshot, readySnapshot);
      expect(billing.initializationCount, 1);
      expect(analytics.events, isEmpty);
    });

    test('publishes billing stream updates as async data', () async {
      final billing = FakeBillingService(initialSnapshot: readySnapshot);
      final container = _createContainer(billing: billing);
      addTearDown(container.dispose);
      addTearDown(billing.dispose);
      await container.read(premiumControllerProvider.future);

      billing.emitPending();
      await pumpEventQueue();

      expect(
        container.read(premiumControllerProvider).requireValue.purchaseStatus,
        BillingPurchaseStatus.pending,
      );
    });

    test(
      'purchase delegates and records start and completion analytics',
      () async {
        final billing = FakeBillingService(initialSnapshot: readySnapshot);
        final analytics = FakeAnalyticsService();
        final container = _createContainer(
          billing: billing,
          analytics: analytics,
        );
        addTearDown(container.dispose);
        addTearDown(billing.dispose);
        await container.read(premiumControllerProvider.future);

        await container
            .read(premiumControllerProvider.notifier)
            .purchasePremium();
        billing.emitPurchased(product: product);
        await pumpEventQueue();

        expect(billing.purchaseCount, 1);
        expect(analytics.events.map((event) => event.name), <String>[
          AnalyticsEvents.purchaseStarted,
          AnalyticsEvents.purchaseCompleted,
        ]);
        expect(analytics.events[0].parameters, <String, Object>{
          AnalyticsParameters.productId: product.id,
        });
        expect(analytics.events[1].parameters, <String, Object>{
          AnalyticsParameters.productId: product.id,
          AnalyticsParameters.source: BillingPurchaseStatus.purchased.name,
        });
      },
    );

    test(
      'purchase becomes busy before delayed analytics and is single-flight',
      () async {
        final billing = FakeBillingService(initialSnapshot: readySnapshot);
        final analytics = _BlockingPurchaseAnalytics();
        final container = _createContainer(
          billing: billing,
          analytics: analytics,
        );
        addTearDown(container.dispose);
        addTearDown(billing.dispose);
        await container.read(premiumControllerProvider.future);
        final controller = container.read(premiumControllerProvider.notifier);

        final first = controller.purchasePremium();
        await analytics.purchaseStarted.future;
        final second = controller.purchasePremium();
        await pumpEventQueue();

        expect(
          container.read(premiumControllerProvider).requireValue.purchaseStatus,
          BillingPurchaseStatus.starting,
        );
        expect(billing.purchaseCount, 1);
        expect(analytics.purchaseStartedCount, 1);

        analytics.releasePurchaseStarted();
        await Future.wait(<Future<void>>[first, second]);
      },
    );

    test('restore delegates and records restored completion', () async {
      final billing = FakeBillingService(initialSnapshot: readySnapshot);
      final analytics = FakeAnalyticsService();
      final container = _createContainer(
        billing: billing,
        analytics: analytics,
      );
      addTearDown(container.dispose);
      addTearDown(billing.dispose);
      await container.read(premiumControllerProvider.future);

      await container
          .read(premiumControllerProvider.notifier)
          .restorePurchases();
      billing.emitRestored(product: product);
      await pumpEventQueue();

      expect(billing.restoreCount, 1);
      expect(analytics.events.last.name, AnalyticsEvents.purchaseCompleted);
      expect(analytics.events.last.parameters, <String, Object>{
        AnalyticsParameters.productId: product.id,
        AnalyticsParameters.source: BillingPurchaseStatus.restored.name,
      });
    });

    test('ref.onDispose cancels its billing snapshot subscription', () async {
      final billing = FakeBillingService(initialSnapshot: readySnapshot);
      final container = _createContainer(billing: billing);
      addTearDown(billing.dispose);
      await container.read(premiumControllerProvider.future);
      expect(billing.activeListenerCount, 1);

      container.dispose();
      await pumpEventQueue();

      expect(billing.activeListenerCount, 0);
    });
  });

  group('effectivePremiumProvider', () {
    test(
      'uses persisted force-on and force-off overrides in development',
      () async {
        final forceOnBilling = FakeBillingService(
          initialSnapshot: readySnapshot,
        );
        final forceOn = _createContainer(
          billing: forceOnBilling,
          startupSettings: const StartupSettings(
            developmentPremiumOverride: true,
          ),
        );
        addTearDown(forceOn.dispose);
        addTearDown(forceOnBilling.dispose);
        await forceOn.read(premiumControllerProvider.future);

        final forceOffBilling = FakeBillingService(
          initialSnapshot: readySnapshot.copyWith(isPremium: true),
        );
        final forceOff = _createContainer(
          billing: forceOffBilling,
          startupSettings: const StartupSettings(
            cachedPremium: true,
            developmentPremiumOverride: false,
          ),
        );
        addTearDown(forceOff.dispose);
        addTearDown(forceOffBilling.dispose);
        await forceOff.read(premiumControllerProvider.future);

        expect(forceOn.read(effectivePremiumProvider), isTrue);
        expect(forceOff.read(effectivePremiumProvider), isFalse);
      },
    );

    test('production ignores a persisted development override', () async {
      final billing = FakeBillingService(initialSnapshot: readySnapshot);
      final container = _createContainer(
        billing: billing,
        config: AppConfig.production(),
        startupSettings: const StartupSettings(
          developmentPremiumOverride: true,
        ),
      );
      addTearDown(container.dispose);
      addTearDown(billing.dispose);
      await container.read(premiumControllerProvider.future);

      expect(container.read(effectivePremiumProvider), isFalse);
    });

    test('falls back to actual entitlement when no override exists', () async {
      final billing = FakeBillingService(
        initialSnapshot: readySnapshot.copyWith(isPremium: true),
      );
      final container = _createContainer(billing: billing);
      addTearDown(container.dispose);
      addTearDown(billing.dispose);
      await container.read(premiumControllerProvider.future);

      expect(container.read(effectivePremiumProvider), isTrue);
    });
  });

  group('PremiumOverrideController', () {
    test('development restores, persists, and clears the override', () async {
      final billing = FakeBillingService(initialSnapshot: readySnapshot);
      final storage = FakeKeyValueStorage();
      final container = _createContainer(
        billing: billing,
        storage: storage,
        startupSettings: const StartupSettings(
          developmentPremiumOverride: true,
        ),
      );
      addTearDown(container.dispose);
      addTearDown(billing.dispose);
      final controller = container.read(
        premiumOverrideControllerProvider.notifier,
      );

      expect(container.read(premiumOverrideControllerProvider), isTrue);

      await controller.setOverride(false);
      expect(container.read(premiumOverrideControllerProvider), isFalse);
      expect(
        await storage.read(StorageKeys.developmentPremiumOverride),
        isFalse,
      );

      await controller.setOverride(null);
      expect(container.read(premiumOverrideControllerProvider), isNull);
      expect(
        await storage.read(StorageKeys.developmentPremiumOverride),
        isNull,
      );
    });

    test(
      'production ignores and rejects development override changes',
      () async {
        final billing = FakeBillingService(initialSnapshot: readySnapshot);
        final storage = FakeKeyValueStorage();
        final container = _createContainer(
          billing: billing,
          storage: storage,
          config: AppConfig.production(),
          startupSettings: const StartupSettings(
            developmentPremiumOverride: true,
          ),
        );
        addTearDown(container.dispose);
        addTearDown(billing.dispose);

        expect(container.read(premiumOverrideControllerProvider), isNull);
        await expectLater(
          container
              .read(premiumOverrideControllerProvider.notifier)
              .setOverride(true),
          throwsUnsupportedError,
        );
        expect(storage.writeHistory, isEmpty);
      },
    );

    test('failed persistence leaves the previous override active', () async {
      final billing = FakeBillingService(initialSnapshot: readySnapshot);
      final storage = _FailingOverrideStorage();
      final container = _createContainer(
        billing: billing,
        storage: storage,
        startupSettings: const StartupSettings(
          developmentPremiumOverride: true,
        ),
      );
      addTearDown(container.dispose);
      addTearDown(billing.dispose);

      await container
          .read(premiumOverrideControllerProvider.notifier)
          .setOverride(false);

      expect(container.read(premiumOverrideControllerProvider), isTrue);
    });

    test(
      'overlapping override writes persist and commit in call order',
      () async {
        final billing = FakeBillingService(initialSnapshot: readySnapshot);
        final storage = _ControlledOverrideStorage();
        final container = _createContainer(billing: billing, storage: storage);
        addTearDown(container.dispose);
        addTearDown(billing.dispose);
        final controller = container.read(
          premiumOverrideControllerProvider.notifier,
        );

        final first = controller.setOverride(true);
        await storage.waitForWriteCount(1);
        final second = controller.setOverride(false);
        await pumpEventQueue();

        expect(storage.startedValues, <bool>[true]);
        expect(container.read(premiumOverrideControllerProvider), isNull);

        storage.releaseWrite(0);
        await first;
        await storage.waitForWriteCount(2);
        expect(container.read(premiumOverrideControllerProvider), isTrue);
        expect(storage.startedValues, <bool>[true, false]);

        storage.releaseWrite(1);
        await second;

        expect(container.read(premiumOverrideControllerProvider), isFalse);
        expect(
          await storage.read(StorageKeys.developmentPremiumOverride),
          isFalse,
        );
      },
    );
  });
}

ProviderContainer _createContainer({
  required FakeBillingService billing,
  AnalyticsService? analytics,
  AppConfig? config,
  KeyValueStorage? storage,
  StartupSettings startupSettings = StartupSettings.defaults,
}) {
  return ProviderContainer(
    overrides: [
      billingServiceProvider.overrideWithValue(billing),
      analyticsServiceProvider.overrideWithValue(
        analytics ?? FakeAnalyticsService(),
      ),
      appConfigProvider.overrideWithValue(config ?? AppConfig.development()),
      startupSettingsProvider.overrideWithValue(startupSettings),
      keyValueStorageProvider.overrideWithValue(
        storage ?? FakeKeyValueStorage(),
      ),
    ],
  );
}

final class _FailingOverrideStorage extends MemoryKeyValueStorage {
  @override
  Future<void> write<T>(StorageKey<T> key, T value) async {
    throw StateError('preferences unavailable');
  }

  @override
  Future<void> remove<T>(StorageKey<T> key) async {
    throw StateError('preferences unavailable');
  }
}

final class _ControlledOverrideStorage extends MemoryKeyValueStorage {
  final List<bool> startedValues = <bool>[];
  final List<Completer<void>> _writeReleases = <Completer<void>>[];

  Future<void> waitForWriteCount(int count) async {
    while (startedValues.length < count) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  void releaseWrite(int index) => _writeReleases[index].complete();

  @override
  Future<void> write<T>(StorageKey<T> key, T value) async {
    final release = Completer<void>();
    startedValues.add(value as bool);
    _writeReleases.add(release);
    await release.future;
    await super.write(key, value);
  }
}

final class _BlockingPurchaseAnalytics implements AnalyticsService {
  final Completer<void> purchaseStarted = Completer<void>();
  final Completer<void> _purchaseStartedRelease = Completer<void>();
  int purchaseStartedCount = 0;

  void releasePurchaseStarted() => _purchaseStartedRelease.complete();

  @override
  Future<void> initialize() async {}

  @override
  Future<void> logEvent(String name, {Map<String, Object>? parameters}) async {
    if (name != AnalyticsEvents.purchaseStarted) {
      return;
    }
    purchaseStartedCount += 1;
    if (!purchaseStarted.isCompleted) {
      purchaseStarted.complete();
    }
    await _purchaseStartedRelease.future;
  }
}
