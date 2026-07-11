import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:launchkit/app/providers.dart';
import 'package:launchkit/core/ads/ad_models.dart';
import 'package:launchkit/core/ads/ad_providers.dart';
import 'package:launchkit/core/analytics/analytics_events.dart';
import 'package:launchkit/core/platform/app_info.dart';
import 'package:launchkit/core/widgets/app_dialogs.dart';
import 'package:launchkit/core/widgets/app_snackbar.dart';
import 'package:launchkit/features/onboarding/onboarding_controller.dart';
import 'package:launchkit/features/premium/premium_controller.dart';
import 'package:launchkit/l10n/generated/app_localizations.dart';

final class DebugMenuPage extends ConsumerStatefulWidget {
  const DebugMenuPage({super.key});

  static const Key premiumUseActualKey = Key('debug.premium.actual');
  static const Key premiumForceOnKey = Key('debug.premium.on');
  static const Key premiumForceOffKey = Key('debug.premium.off');
  static const Key resetOnboardingKey = Key('debug.reset.onboarding');
  static const Key resetStorageKey = Key('debug.reset.storage');
  static const Key preloadInterstitialKey = Key('debug.ads.interstitial.load');
  static const Key showInterstitialKey = Key('debug.ads.interstitial.show');
  static const Key preloadRewardedKey = Key('debug.ads.rewarded.load');
  static const Key showRewardedKey = Key('debug.ads.rewarded.show');
  static const Key sendAnalyticsKey = Key('debug.diagnostics.analytics');
  static const Key recordNonfatalKey = Key('debug.diagnostics.nonfatal');
  static const Key triggerCrashKey = Key('debug.diagnostics.crash');

  @override
  ConsumerState<DebugMenuPage> createState() => _DebugMenuPageState();
}

final class _DebugMenuPageState extends ConsumerState<DebugMenuPage> {
  static const String _interstitialPlacement = 'debug_interstitial';
  static const String _rewardedPlacement = 'debug_rewarded';
  static const String _nonfatalReason = 'debug_menu_nonfatal_test';

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(appConfigProvider);
    if (!config.isDevelopment) {
      return const SizedBox.shrink();
    }

    final localizations = AppLocalizations.of(context);
    final appInfo = ref.watch(appInfoProvider).value;
    final firebaseInitialized = ref.watch(firebaseInitializedProvider);
    final premiumOverride = ref.watch(premiumOverrideControllerProvider);
    final enabled = localizations.commonEnabled;
    final disabled = localizations.commonDisabled;

    return Scaffold(
      appBar: AppBar(title: Text(localizations.debugTitle)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 40),
        children: <Widget>[
          _SectionLabel(localizations.debugBuildSection),
          ListTile(
            leading: const Icon(Icons.layers_outlined),
            title: Text(
              localizations.debugEnvironmentValue(
                config.environment.flavorName,
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: Text(
              localizations.debugVersionValue(
                appInfo?.version ?? localizations.commonUnknown,
                appInfo?.buildNumber ?? localizations.commonUnknown,
              ),
            ),
            subtitle: appInfo == null ? null : Text(appInfo.packageName),
          ),
          ListTile(
            leading: const Icon(Icons.cloud_outlined),
            title: Text(
              localizations.debugIntegrationStatus(
                localizations.debugFirebaseStatus,
                config.firebaseEnabled && firebaseInitialized
                    ? enabled
                    : disabled,
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.ad_units_outlined),
            title: Text(
              localizations.debugIntegrationStatus(
                localizations.debugTestAdsStatus,
                config.adsEnabled && config.useTestAds ? enabled : disabled,
              ),
            ),
          ),
          const Divider(),
          _SectionLabel(localizations.debugPremiumSection),
          ListTile(
            key: DebugMenuPage.premiumUseActualKey,
            leading: Icon(
              premiumOverride == null
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
            ),
            title: Text(localizations.debugPremiumUseActual),
            onTap: () => unawaited(
              _setPremiumOverride(
                null,
                localizations.debugPremiumOverrideCleared,
              ),
            ),
          ),
          ListTile(
            key: DebugMenuPage.premiumForceOnKey,
            leading: Icon(
              premiumOverride == true
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
            ),
            title: Text(localizations.debugPremiumForceOn),
            onTap: () => unawaited(
              _setPremiumOverride(true, localizations.debugPremiumForcedOn),
            ),
          ),
          ListTile(
            key: DebugMenuPage.premiumForceOffKey,
            leading: Icon(
              premiumOverride == false
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
            ),
            title: Text(localizations.debugPremiumForceOff),
            onTap: () => unawaited(
              _setPremiumOverride(false, localizations.debugPremiumForcedOff),
            ),
          ),
          const Divider(),
          _SectionLabel(localizations.debugDataSection),
          ListTile(
            key: DebugMenuPage.resetOnboardingKey,
            leading: const Icon(Icons.restart_alt),
            title: Text(localizations.debugResetOnboarding),
            onTap: () => unawaited(_resetOnboarding()),
          ),
          ListTile(
            key: DebugMenuPage.resetStorageKey,
            leading: const Icon(Icons.delete_sweep_outlined),
            title: Text(localizations.debugResetStorage),
            onTap: () => unawaited(_resetStorage()),
          ),
          const Divider(),
          _SectionLabel(localizations.debugAdsSection),
          ListTile(
            key: DebugMenuPage.preloadInterstitialKey,
            leading: const Icon(Icons.download_outlined),
            title: Text(localizations.debugPreloadInterstitial),
            onTap: () => unawaited(_preloadInterstitial()),
          ),
          ListTile(
            key: DebugMenuPage.showInterstitialKey,
            leading: const Icon(Icons.fullscreen_outlined),
            title: Text(localizations.debugShowInterstitial),
            onTap: () => unawaited(_showInterstitial()),
          ),
          ListTile(
            key: DebugMenuPage.preloadRewardedKey,
            leading: const Icon(Icons.download_for_offline_outlined),
            title: Text(localizations.debugPreloadRewarded),
            onTap: () => unawaited(_preloadRewarded()),
          ),
          ListTile(
            key: DebugMenuPage.showRewardedKey,
            leading: const Icon(Icons.workspace_premium_outlined),
            title: Text(localizations.debugShowRewarded),
            onTap: () => unawaited(_showRewarded()),
          ),
          const Divider(),
          _SectionLabel(localizations.debugDiagnosticsSection),
          ListTile(
            key: DebugMenuPage.sendAnalyticsKey,
            leading: const Icon(Icons.analytics_outlined),
            title: Text(localizations.debugSendAnalyticsTest),
            onTap: () => unawaited(_sendAnalytics()),
          ),
          ListTile(
            key: DebugMenuPage.recordNonfatalKey,
            leading: const Icon(Icons.report_outlined),
            title: Text(localizations.debugRecordNonfatal),
            onTap: () => unawaited(_recordNonfatal()),
          ),
          ListTile(
            key: DebugMenuPage.triggerCrashKey,
            leading: const Icon(Icons.warning_amber_outlined),
            title: Text(localizations.debugTriggerCrash),
            textColor: Theme.of(context).colorScheme.error,
            iconColor: Theme.of(context).colorScheme.error,
            onTap: () => unawaited(_triggerCrash()),
          ),
        ],
      ),
    );
  }

  Future<void> _setPremiumOverride(bool? value, String successMessage) {
    return _runAction(
      () => ref
          .read(premiumOverrideControllerProvider.notifier)
          .setOverride(value),
      successMessage: successMessage,
    );
  }

  Future<void> _resetOnboarding() async {
    final localizations = AppLocalizations.of(context);
    final confirmed = await AppDialogs.showConfirmation(
      context: context,
      title: localizations.debugResetOnboardingTitle,
      message: localizations.debugResetOnboardingMessage,
      confirmLabel: localizations.commonReset,
      cancelLabel: localizations.commonCancel,
      isDestructive: true,
    );
    if (!confirmed || !mounted) {
      return;
    }
    await _runAction(
      ref.read(onboardingControllerProvider.notifier).reset,
      successMessage: localizations.debugOnboardingResetSnackbar,
    );
  }

  Future<void> _resetStorage() async {
    final localizations = AppLocalizations.of(context);
    final confirmed = await AppDialogs.showConfirmation(
      context: context,
      title: localizations.debugResetStorageTitle,
      message: localizations.debugResetStorageMessage,
      confirmLabel: localizations.commonReset,
      cancelLabel: localizations.commonCancel,
      isDestructive: true,
    );
    if (!confirmed || !mounted) {
      return;
    }
    await _runAction(() async {
      await ref.read(keyValueStorageProvider).clear();
      ref.read(startupSettingsControllerProvider.notifier).resetToDefaults();
    }, successMessage: localizations.debugStorageResetSnackbar);
  }

  Future<void> _preloadInterstitial() {
    final localizations = AppLocalizations.of(context);
    return _runAction(
      ref.read(adServiceProvider).preloadInterstitial,
      successMessage: localizations.debugAdPreloadRequested,
    );
  }

  Future<void> _showInterstitial() async {
    final localizations = AppLocalizations.of(context);
    try {
      final result = await ref
          .read(adServiceProvider)
          .showInterstitial(placement: _interstitialPlacement);
      _showAdResult(result, rewarded: false);
    } catch (error, stackTrace) {
      _handleActionFailure(error, stackTrace, localizations);
    }
  }

  Future<void> _preloadRewarded() {
    final localizations = AppLocalizations.of(context);
    return _runAction(
      ref.read(adServiceProvider).preloadRewarded,
      successMessage: localizations.debugAdPreloadRequested,
    );
  }

  Future<void> _showRewarded() async {
    final localizations = AppLocalizations.of(context);
    try {
      final result = await ref
          .read(adServiceProvider)
          .showRewarded(placement: _rewardedPlacement, onReward: (_) {});
      _showAdResult(result, rewarded: true);
    } catch (error, stackTrace) {
      _handleActionFailure(error, stackTrace, localizations);
    }
  }

  Future<void> _sendAnalytics() {
    final localizations = AppLocalizations.of(context);
    return _runAction(
      () => ref
          .read(analyticsServiceProvider)
          .logEvent(
            AnalyticsEvents.appOpened,
            parameters: const <String, Object>{
              AnalyticsParameters.source: 'debug_menu',
            },
          ),
      successMessage: localizations.debugAnalyticsSentSnackbar,
    );
  }

  Future<void> _recordNonfatal() {
    final localizations = AppLocalizations.of(context);
    return _runAction(() {
      final error = StateError('Debug menu nonfatal test error');
      return ref
          .read(crashReporterProvider)
          .recordError(
            error,
            StackTrace.current,
            fatal: false,
            reason: _nonfatalReason,
          );
    }, successMessage: localizations.debugNonfatalRecordedSnackbar);
  }

  Future<void> _triggerCrash() async {
    final localizations = AppLocalizations.of(context);
    final confirmed = await AppDialogs.showConfirmation(
      context: context,
      title: localizations.debugCrashTitle,
      message: localizations.debugCrashMessage,
      confirmLabel: localizations.debugCrashConfirm,
      cancelLabel: localizations.commonCancel,
      isDestructive: true,
    );
    if (!confirmed || !mounted) {
      return;
    }
    await _runAction(ref.read(crashReporterProvider).crash);
  }

  Future<void> _runAction(
    Future<void> Function() action, {
    String? successMessage,
  }) async {
    final localizations = AppLocalizations.of(context);
    try {
      await action();
      if (successMessage != null) {
        _showSnackbar(successMessage);
      }
    } catch (error, stackTrace) {
      _handleActionFailure(error, stackTrace, localizations);
    }
  }

  void _showAdResult(AdShowResult result, {required bool rewarded}) {
    if (!mounted) {
      return;
    }
    final localizations = AppLocalizations.of(context);
    final resultLabel = switch (result) {
      AdShowResult.shown => localizations.adShowSucceeded,
      AdShowResult.notReady =>
        rewarded
            ? localizations.adRewardedNotReady
            : localizations.adInterstitialNotReady,
      AdShowResult.disabled => localizations.adDisabled,
      AdShowResult.failed => localizations.adShowFailed,
    };
    _showSnackbar(localizations.debugAdResult(resultLabel));
  }

  void _handleActionFailure(
    Object error,
    StackTrace stackTrace,
    AppLocalizations localizations,
  ) {
    ref
        .read(appLoggerProvider)
        .error(
          'A debug menu action failed.',
          error: error,
          stackTrace: stackTrace,
        );
    _showSnackbar(localizations.debugActionFailedSnackbar, isError: true);
  }

  void _showSnackbar(String message, {bool isError = false}) {
    if (!mounted) {
      return;
    }
    AppSnackbar.show(context, message: message, isError: isError);
  }
}

final class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      child: Semantics(
        header: true,
        child: Text(
          label,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
      ),
    );
  }
}
