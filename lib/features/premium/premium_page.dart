import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:launchkit/app/theme/app_colors.dart';
import 'package:launchkit/core/billing/billing_models.dart';
import 'package:launchkit/core/widgets/app_button.dart';
import 'package:launchkit/core/widgets/app_scaffold.dart';
import 'package:launchkit/core/widgets/async_value_view.dart';
import 'package:launchkit/features/premium/premium_controller.dart';
import 'package:launchkit/l10n/generated/app_localizations.dart';

final class PremiumPage extends ConsumerStatefulWidget {
  const PremiumPage({super.key});

  static const Key buyButtonKey = Key('premium.buy');
  static const Key restoreButtonKey = Key('premium.restore');

  @override
  ConsumerState<PremiumPage> createState() => _PremiumPageState();
}

final class _PremiumPageState extends ConsumerState<PremiumPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(
          ref.read(premiumControllerProvider.notifier).recordPageViewed(),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final billing = ref.watch(premiumControllerProvider);

    return AppScaffold(
      title: localizations.premiumTitle,
      body: AsyncValueView<BillingSnapshot>(
        value: billing,
        loadingLabel: localizations.premiumLoading,
        errorMessage: localizations.commonUnexpectedError,
        retryLabel: localizations.commonRetry,
        onRetry: () => ref.invalidate(premiumControllerProvider),
        data: (snapshot) => _PremiumContent(
          snapshot: snapshot,
          onBuy: () => unawaited(
            ref.read(premiumControllerProvider.notifier).purchasePremium(),
          ),
          onRestore: () => unawaited(
            ref.read(premiumControllerProvider.notifier).restorePurchases(),
          ),
        ),
      ),
    );
  }
}

final class _PremiumContent extends StatelessWidget {
  const _PremiumContent({
    required this.snapshot,
    required this.onBuy,
    required this.onRestore,
  });

  final BillingSnapshot snapshot;
  final VoidCallback onBuy;
  final VoidCallback onRestore;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final presentation = _presentationFor(context, snapshot);
    final feedback = _feedbackFor(localizations, snapshot.purchaseStatus);
    final product = snapshot.product;
    final commandBusy = switch (snapshot.purchaseStatus) {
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
    final purchaseStarting =
        snapshot.purchaseStatus == BillingPurchaseStatus.starting;
    final canReachStore =
        snapshot.storeStatus != BillingStoreStatus.unavailable;
    final canBuy =
        snapshot.storeStatus == BillingStoreStatus.ready &&
        product != null &&
        !snapshot.isPremium;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 40),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Icon(
                Icons.workspace_premium_outlined,
                size: 48,
                color: theme.colorScheme.primary,
                semanticLabel: null,
              ),
              const SizedBox(height: 16),
              Semantics(
                header: true,
                child: Text(
                  localizations.premiumHeadline,
                  style: theme.textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                localizations.premiumDescription,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              _FeatureRow(
                icon: Icons.block_outlined,
                label: localizations.premiumFeatureAdFree,
              ),
              const SizedBox(height: 12),
              _FeatureRow(
                icon: Icons.handyman_outlined,
                label: localizations.premiumFeatureSupport,
              ),
              const SizedBox(height: 24),
              if (feedback != null) ...<Widget>[
                _FeedbackBanner(
                  message: feedback.message,
                  color: feedback.isError
                      ? theme.colorScheme.error
                      : AppColors.success,
                ),
                const SizedBox(height: 12),
              ],
              _StatusCard(presentation: presentation),
              const SizedBox(height: 24),
              if (canBuy)
                AppButton(
                  key: PremiumPage.buyButtonKey,
                  label: localizations.premiumBuyForPrice(product.price),
                  semanticLabel: localizations.premiumBuyForPrice(
                    product.price,
                  ),
                  loadingSemanticLabel: localizations.premiumPendingTitle,
                  isLoading: purchaseStarting,
                  onPressed: commandBusy ? null : onBuy,
                ),
              if (canBuy) const SizedBox(height: 8),
              OutlinedButton(
                key: PremiumPage.restoreButtonKey,
                onPressed: canReachStore && !commandBusy ? onRestore : null,
                child: Text(localizations.premiumRestore),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

final class _FeatureRow extends StatelessWidget {
  const _FeatureRow({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: <Widget>[
            Icon(icon, color: theme.colorScheme.primary),
            const SizedBox(width: 12),
            Expanded(child: Text(label, style: theme.textTheme.bodyLarge)),
          ],
        ),
      ),
    );
  }
}

final class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.presentation});

  final _BillingPresentation presentation;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      container: true,
      liveRegion: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: ColoredBox(
          color: theme.colorScheme.surfaceContainer,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                ColoredBox(
                  color: presentation.color,
                  child: const SizedBox(width: 5),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Icon(
                          presentation.icon,
                          color: presentation.color,
                          semanticLabel: null,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                presentation.title,
                                style: theme.textTheme.titleMedium,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                presentation.body,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

final class _FeedbackBanner extends StatelessWidget {
  const _FeedbackBanner({required this.message, required this.color});

  final String message;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: <Widget>[
              Icon(Icons.info_outline, color: color),
              const SizedBox(width: 10),
              Expanded(child: Text(message)),
            ],
          ),
        ),
      ),
    );
  }
}

_BillingPresentation _presentationFor(
  BuildContext context,
  BillingSnapshot snapshot,
) {
  final localizations = AppLocalizations.of(context);
  final colorScheme = Theme.of(context).colorScheme;

  if (snapshot.purchaseStatus
      case BillingPurchaseStatus.starting || BillingPurchaseStatus.pending) {
    return _BillingPresentation(
      title: localizations.premiumPendingTitle,
      body: localizations.premiumPendingBody,
      icon: Icons.hourglass_top_outlined,
      color: AppColors.warning,
    );
  }
  if (snapshot.purchaseStatus == BillingPurchaseStatus.restoring) {
    return _BillingPresentation(
      title: localizations.premiumLoading,
      body: localizations.premiumRestore,
      icon: Icons.restore_outlined,
      color: AppColors.warning,
    );
  }
  if (snapshot.isPremium) {
    return _BillingPresentation(
      title: localizations.premiumActiveTitle,
      body: localizations.premiumActiveBody,
      icon: Icons.verified_outlined,
      color: AppColors.success,
    );
  }

  return switch (snapshot.storeStatus) {
    BillingStoreStatus.loading => _BillingPresentation(
      title: localizations.premiumLoading,
      body: localizations.premiumDescription,
      icon: Icons.hourglass_empty_outlined,
      color: AppColors.warning,
    ),
    BillingStoreStatus.unavailable => _BillingPresentation(
      title: localizations.premiumStoreUnavailableTitle,
      body: localizations.premiumStoreUnavailableBody,
      icon: Icons.cloud_off_outlined,
      color: colorScheme.error,
    ),
    BillingStoreStatus.productUnavailable => _BillingPresentation(
      title: localizations.premiumProductUnavailableTitle,
      body: localizations.premiumProductUnavailableBody,
      icon: Icons.inventory_2_outlined,
      color: AppColors.warning,
    ),
    BillingStoreStatus.ready => _BillingPresentation(
      title: localizations.premiumOneTimePurchase,
      body: snapshot.product == null
          ? localizations.premiumProductUnavailableBody
          : localizations.premiumPrice(snapshot.product!.price),
      icon: Icons.lock_open_outlined,
      color: colorScheme.primary,
    ),
  };
}

_BillingFeedback? _feedbackFor(
  AppLocalizations localizations,
  BillingPurchaseStatus status,
) {
  return switch (status) {
    BillingPurchaseStatus.cancelled => _BillingFeedback(
      message: localizations.premiumPurchaseCancelled,
    ),
    BillingPurchaseStatus.error => _BillingFeedback(
      message: localizations.premiumPurchaseFailed,
      isError: true,
    ),
    BillingPurchaseStatus.purchased => _BillingFeedback(
      message: localizations.premiumPurchaseSucceeded,
    ),
    BillingPurchaseStatus.restored => _BillingFeedback(
      message: localizations.premiumRestoreSucceeded,
    ),
    BillingPurchaseStatus.restoreCompleted => _BillingFeedback(
      message: localizations.premiumRestoreCompleted,
    ),
    BillingPurchaseStatus.idle ||
    BillingPurchaseStatus.starting ||
    BillingPurchaseStatus.pending ||
    BillingPurchaseStatus.restoring => null,
  };
}

final class _BillingPresentation {
  const _BillingPresentation({
    required this.title,
    required this.body,
    required this.icon,
    required this.color,
  });

  final String title;
  final String body;
  final IconData icon;
  final Color color;
}

final class _BillingFeedback {
  const _BillingFeedback({required this.message, this.isError = false});

  final String message;
  final bool isError;
}
