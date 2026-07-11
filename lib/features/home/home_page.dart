import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:launchkit/app/providers.dart';
import 'package:launchkit/core/ads/ad_providers.dart';
import 'package:launchkit/core/ads/ad_service.dart';
import 'package:launchkit/core/ads/stable_banner_ad.dart';
import 'package:launchkit/core/logging/app_logger.dart';
import 'package:launchkit/core/widgets/app_button.dart';
import 'package:launchkit/core/widgets/app_scaffold.dart';
import 'package:launchkit/core/widgets/app_snackbar.dart';
import 'package:launchkit/features/home/home_controller.dart';
import 'package:launchkit/features/home/home_state.dart';
import 'package:launchkit/features/premium/premium_controller.dart';
import 'package:launchkit/l10n/generated/app_localizations.dart';

typedef HomeSettingsCallback = FutureOr<void> Function(BuildContext context);

final class HomePage extends ConsumerStatefulWidget {
  const HomePage({this.onOpenSettings, super.key});

  static const Key actionButtonKey = Key('home_action_button');
  static const Key settingsButtonKey = Key('home_settings_button');
  static const String bannerPlacement = 'home_banner';

  final HomeSettingsCallback? onOpenSettings;

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

final class _HomePageState extends ConsumerState<HomePage> {
  late final AdService _adService;
  late final AppLogger _logger;
  BannerAdHandle? _bannerHandle;

  @override
  void initState() {
    super.initState();
    _adService = ref.read(adServiceProvider);
    _logger = ref.read(appLoggerProvider);
    ref.listenManual<bool>(
      effectivePremiumProvider,
      _handlePremiumChanged,
      fireImmediately: true,
    );
  }

  void _handlePremiumChanged(bool? previous, bool isPremium) {
    final notify = previous != null;
    if (isPremium) {
      _releaseBannerHandle(notify: notify);
    } else {
      _createBannerHandle(notify: notify);
    }
  }

  void _createBannerHandle({required bool notify}) {
    if (_bannerHandle != null) {
      return;
    }

    try {
      if (_adService.isEnabled) {
        final bannerHandle = _adService.createBannerHandle(
          placement: HomePage.bannerPlacement,
        );
        if (bannerHandle != null) {
          _setBannerHandle(bannerHandle, notify: notify);
        }
      }
    } catch (error, stackTrace) {
      _logger.error(
        'Failed to create the home banner handle.',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  void _releaseBannerHandle({required bool notify}) {
    final bannerHandle = _bannerHandle;
    if (bannerHandle == null) {
      return;
    }

    _setBannerHandle(null, notify: notify);
    unawaited(_closeBanner(bannerHandle));
  }

  void _setBannerHandle(BannerAdHandle? bannerHandle, {required bool notify}) {
    if (notify && mounted) {
      setState(() => _bannerHandle = bannerHandle);
    } else {
      _bannerHandle = bannerHandle;
    }
  }

  @override
  void dispose() {
    _releaseBannerHandle(notify: false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final homeState = ref.watch(homeControllerProvider);
    final isPremium = ref.watch(effectivePremiumProvider);

    return AppScaffold(
      title: localizations.homeTitle,
      actions: <Widget>[
        Semantics(
          label: localizations.homeOpenSettingsSemanticLabel,
          button: true,
          enabled: widget.onOpenSettings != null,
          excludeSemantics: true,
          child: IconButton(
            key: HomePage.settingsButtonKey,
            tooltip: localizations.homeOpenSettingsSemanticLabel,
            onPressed: widget.onOpenSettings == null ? null : _openSettings,
            icon: const Icon(Icons.settings_outlined),
          ),
        ),
      ],
      body: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: constraints.maxHeight > 40
                    ? constraints.maxHeight - 40
                    : 0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _HomeCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          localizations.homeWelcomeTitle,
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          localizations.homeWelcomeBody,
                          style: Theme.of(context).textTheme.bodyLarge,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _HomeCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 12,
                          runSpacing: 8,
                          children: <Widget>[
                            Text(
                              localizations.homeTrackerTitle,
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            _PlanBadge(
                              label: isPremium
                                  ? localizations.homePremiumBadge
                                  : localizations.homeFreeBadge,
                              isPremium: isPremium,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          localizations.homeTrackerBody,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 24),
                        Text(
                          localizations.homeCompletionCount(
                            homeState.completedCount,
                          ),
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 20),
                        AppButton(
                          key: HomePage.actionButtonKey,
                          label: localizations.homeCompleteAction,
                          semanticLabel: localizations
                              .homeCompletionSemanticLabel(
                                homeState.completedCount,
                              ),
                          loadingSemanticLabel:
                              localizations.homeCompletingAction,
                          isLoading: homeState.isBusy,
                          onPressed: homeState.isBusy ? null : _completeAction,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: StableBannerAd(
          enabled: _adService.isEnabled,
          isPremium: isPremium,
          handle: _bannerHandle,
        ),
      ),
    );
  }

  Future<void> _completeAction() async {
    if (ref.read(homeControllerProvider).isBusy) {
      return;
    }

    await ref.read(homeControllerProvider.notifier).completeAction();
    if (!mounted) {
      return;
    }

    final localizations = AppLocalizations.of(context);
    final homeState = ref.read(homeControllerProvider);
    final hasPersistenceError = homeState.error == HomeActionError.persistence;
    AppSnackbar.show(
      context,
      message: hasPersistenceError
          ? localizations.homeActionSaveFailedSnackbar
          : localizations.homeActionCompletedSnackbar,
      isError: hasPersistenceError,
    );
  }

  Future<void> _openSettings() async {
    try {
      await widget.onOpenSettings?.call(context);
    } catch (error, stackTrace) {
      _logger.error(
        'Failed to open settings from home.',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  Future<void> _closeBanner(BannerAdHandle bannerHandle) async {
    try {
      await bannerHandle.close();
    } catch (error, stackTrace) {
      _logger.error(
        'Failed to close the home banner handle.',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }
}

final class _HomeCard extends StatelessWidget {
  const _HomeCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SizedBox(width: 4, child: ColoredBox(color: colorScheme.primary)),
            Expanded(
              child: Padding(padding: const EdgeInsets.all(20), child: child),
            ),
          ],
        ),
      ),
    );
  }
}

final class _PlanBadge extends StatelessWidget {
  const _PlanBadge({required this.label, required this.isPremium});

  final String label;
  final bool isPremium;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final background = isPremium
        ? colorScheme.primaryContainer
        : colorScheme.surfaceContainerHighest;
    final foreground = isPremium
        ? colorScheme.onPrimaryContainer
        : colorScheme.onSurfaceVariant;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Text(
          label,
          style: Theme.of(
            context,
          ).textTheme.labelMedium?.copyWith(color: foreground),
        ),
      ),
    );
  }
}
