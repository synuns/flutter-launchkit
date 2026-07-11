import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:launchkit/app/providers.dart';
import 'package:launchkit/core/analytics/analytics_events.dart';
import 'package:launchkit/core/analytics/fake_analytics_service.dart';
import 'package:launchkit/core/billing/billing_models.dart';
import 'package:launchkit/core/billing/billing_providers.dart';
import 'package:launchkit/core/billing/billing_service.dart';
import 'package:launchkit/core/billing/fake_billing_service.dart';
import 'package:launchkit/features/premium/premium_page.dart';
import 'package:launchkit/l10n/generated/app_localizations.dart';

void main() {
  const product = BillingProduct(
    id: 'launchkit_premium',
    title: 'LaunchKit Premium',
    description: 'Remove ads',
    price: r'$4.99',
    rawPrice: 4.99,
    currencyCode: 'USD',
  );
  const ready = BillingSnapshot(
    storeStatus: BillingStoreStatus.ready,
    product: product,
  );

  testWidgets('shows a localized accessible loading state', (tester) async {
    await tester.pumpWidget(_host(_BlockingBillingService()));
    await tester.pump();

    expect(find.text('Loading purchase options'), findsOneWidget);
    final loading = tester.getSemantics(
      find.bySemanticsLabel('Loading purchase options'),
    );
    expect(loading.flagsCollection.isLiveRegion, isTrue);
  });

  testWidgets('records one page view for each actual page lifecycle', (
    tester,
  ) async {
    final billing = FakeBillingService(initialSnapshot: ready);
    final analytics = FakeAnalyticsService();
    final container = ProviderContainer(
      overrides: [
        billingServiceProvider.overrideWithValue(billing),
        analyticsServiceProvider.overrideWithValue(analytics),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(billing.dispose);

    await tester.pumpWidget(
      _hostWithContainer(
        container,
        const PremiumPage(key: ValueKey<String>('first-visit')),
      ),
    );
    await tester.pumpAndSettle();
    await tester.pumpWidget(
      _hostWithContainer(container, const SizedBox.shrink()),
    );
    await tester.pump();
    await tester.pumpWidget(
      _hostWithContainer(
        container,
        const PremiumPage(key: ValueKey<String>('second-visit')),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      analytics.events.where(
        (event) => event.name == AnalyticsEvents.premiumPageViewed,
      ),
      hasLength(2),
    );
    expect(billing.initializationCount, 1);
  });

  testWidgets('shows unavailable store feedback', (tester) async {
    final billing = FakeBillingService(
      initialSnapshot: const BillingSnapshot(
        storeStatus: BillingStoreStatus.unavailable,
      ),
    );
    addTearDown(billing.dispose);

    await tester.pumpWidget(_host(billing));
    await tester.pumpAndSettle();

    expect(find.text('Purchases are unavailable'), findsOneWidget);
    expect(
      find.text('The store cannot be reached right now. Try again later.'),
      findsOneWidget,
    );
    expect(find.byKey(PremiumPage.buyButtonKey), findsNothing);
  });

  testWidgets('shows missing product feedback', (tester) async {
    final billing = FakeBillingService(
      initialSnapshot: const BillingSnapshot(
        storeStatus: BillingStoreStatus.productUnavailable,
      ),
    );
    addTearDown(billing.dispose);

    await tester.pumpWidget(_host(billing));
    await tester.pumpAndSettle();

    expect(find.text('Premium is not configured'), findsOneWidget);
    expect(
      find.text('This build does not have a purchasable premium product.'),
      findsOneWidget,
    );
  });

  testWidgets('shows localized price and purchase actions', (tester) async {
    final billing = FakeBillingService(initialSnapshot: ready);
    addTearDown(billing.dispose);

    await tester.pumpWidget(_host(billing));
    await tester.pumpAndSettle();

    expect(find.text(r'$4.99 one-time'), findsOneWidget);
    expect(find.text(r'Buy for $4.99'), findsOneWidget);
    expect(find.text('Restore purchases'), findsOneWidget);
    expect(
      tester.getSemantics(find.bySemanticsLabel(r'Buy for $4.99')).label,
      r'Buy for $4.99',
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Restore purchases')).label,
      'Restore purchases',
    );
  });

  testWidgets('shows active premium without a buy button', (tester) async {
    final billing = FakeBillingService(
      initialSnapshot: ready.copyWith(isPremium: true),
    );
    addTearDown(billing.dispose);

    await tester.pumpWidget(_host(billing));
    await tester.pumpAndSettle();

    expect(find.text('Premium is active'), findsOneWidget);
    expect(
      find.text('Thank you for supporting the app. Ads are disabled.'),
      findsOneWidget,
    );
    expect(find.byKey(PremiumPage.buyButtonKey), findsNothing);
  });

  testWidgets('shows pending purchase feedback and disables actions', (
    tester,
  ) async {
    final billing = FakeBillingService(
      initialSnapshot: ready.copyWith(
        purchaseStatus: BillingPurchaseStatus.pending,
      ),
    );
    addTearDown(billing.dispose);

    await tester.pumpWidget(_host(billing));
    await tester.pumpAndSettle();

    expect(find.text('Purchase pending'), findsOneWidget);
    expect(
      find.text('The store is still processing this purchase.'),
      findsOneWidget,
    );
    expect(
      tester
          .widget<FilledButton>(
            find.descendant(
              of: find.byKey(PremiumPage.buyButtonKey),
              matching: find.byType(FilledButton),
            ),
          )
          .onPressed,
      isNull,
    );
  });

  testWidgets('restoring disables buy and restore actions', (tester) async {
    final restoring = BillingPurchaseStatus.values.singleWhere(
      (status) => status.name == 'restoring',
    );
    final billing = FakeBillingService(
      initialSnapshot: ready.copyWith(purchaseStatus: restoring),
    );
    addTearDown(billing.dispose);

    await tester.pumpWidget(_host(billing));
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<FilledButton>(
            find.descendant(
              of: find.byKey(PremiumPage.buyButtonKey),
              matching: find.byType(FilledButton),
            ),
          )
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<OutlinedButton>(find.byKey(PremiumPage.restoreButtonKey))
          .onPressed,
      isNull,
    );
  });

  testWidgets('completed restore announces neutral localized feedback', (
    tester,
  ) async {
    final billing = FakeBillingService(initialSnapshot: ready);
    addTearDown(billing.dispose);

    await tester.pumpWidget(_host(billing));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(PremiumPage.restoreButtonKey));
    await tester.pump();

    expect(
      find.text(
        'Restore request completed. Eligible purchases update automatically.',
      ),
      findsOneWidget,
    );
    expect(
      tester
          .getSemantics(
            find.bySemanticsLabel(
              'Restore request completed. Eligible purchases update automatically.',
            ),
          )
          .flagsCollection
          .isLiveRegion,
      isTrue,
    );
    expect(billing.current.isPremium, isFalse);
  });

  testWidgets('shows localized cancellation and error feedback', (
    tester,
  ) async {
    final billing = FakeBillingService(
      initialSnapshot: ready.copyWith(
        purchaseStatus: BillingPurchaseStatus.cancelled,
      ),
    );
    addTearDown(billing.dispose);

    await tester.pumpWidget(_host(billing));
    await tester.pumpAndSettle();
    expect(find.text('Purchase cancelled'), findsOneWidget);

    billing.emitError(
      const BillingFailure(code: 'failed', message: 'Private store detail'),
    );
    await tester.pump();

    expect(find.text('The purchase could not be completed.'), findsOneWidget);
    expect(find.text('Private store detail'), findsNothing);
  });

  testWidgets('shows localized purchased and restored success feedback', (
    tester,
  ) async {
    final billing = FakeBillingService(
      initialSnapshot: ready.copyWith(
        isPremium: true,
        purchaseStatus: BillingPurchaseStatus.purchased,
      ),
    );
    addTearDown(billing.dispose);

    await tester.pumpWidget(_host(billing));
    await tester.pumpAndSettle();
    expect(find.text('Premium unlocked'), findsOneWidget);

    billing.emitRestored(product: product);
    await tester.pump();
    expect(find.text('Purchases restored'), findsOneWidget);
  });

  testWidgets('buy and restore buttons invoke controller commands', (
    tester,
  ) async {
    final billing = FakeBillingService(initialSnapshot: ready);
    addTearDown(billing.dispose);

    await tester.pumpWidget(_host(billing));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(PremiumPage.restoreButtonKey));
    await tester.pump();
    expect(billing.restoreCount, 1);

    await tester.ensureVisible(find.byKey(PremiumPage.buyButtonKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(PremiumPage.buyButtonKey));
    await tester.pump();
    expect(billing.purchaseCount, 1);
  });

  testWidgets('remains scrollable without overflow at large text scale', (
    tester,
  ) async {
    final billing = FakeBillingService(initialSnapshot: ready);
    addTearDown(billing.dispose);
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_host(billing, textScale: 2));
    await tester.pumpAndSettle();

    expect(find.byType(SingleChildScrollView), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

Widget _host(BillingService billing, {double textScale = 1}) {
  return ProviderScope(
    overrides: [billingServiceProvider.overrideWithValue(billing)],
    child: MaterialApp(
      locale: const Locale('en'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: const PremiumPage(),
    ),
  );
}

Widget _hostWithContainer(ProviderContainer container, Widget home) {
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      locale: const Locale('en'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: home,
    ),
  );
}

final class _BlockingBillingService implements BillingService {
  final Completer<void> _initializeCompleter = Completer<void>();

  @override
  BillingSnapshot get current => const BillingSnapshot.initial();

  @override
  Stream<BillingSnapshot> get snapshots =>
      const Stream<BillingSnapshot>.empty();

  @override
  Future<void> initialize() => _initializeCompleter.future;

  @override
  Future<void> purchasePremium() async {}

  @override
  Future<void> restorePurchases() async {}

  @override
  Future<void> dispose() async {}
}
