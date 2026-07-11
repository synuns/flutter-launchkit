import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:launchkit/app/locale/locale_controller.dart';
import 'package:launchkit/app/providers.dart';
import 'package:launchkit/app/theme/theme_controller.dart';
import 'package:launchkit/core/analytics/analytics_events.dart';
import 'package:launchkit/core/billing/billing_models.dart';
import 'package:launchkit/core/platform/app_info.dart';
import 'package:launchkit/core/platform/external_link_providers.dart';
import 'package:launchkit/features/premium/premium_controller.dart';
import 'package:launchkit/l10n/generated/app_localizations.dart';

final class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({
    required this.onOpenPremium,
    required this.onOpenPrivacy,
    required this.onOpenTerms,
    required this.onOpenLicenses,
    this.onOpenDebug,
    this.targetPlatform,
    super.key,
  });

  static const Key themeSystemKey = Key('settings.theme.system');
  static const Key themeLightKey = Key('settings.theme.light');
  static const Key themeDarkKey = Key('settings.theme.dark');
  static const Key localeSystemKey = Key('settings.locale.system');
  static const Key localeEnglishKey = Key('settings.locale.en');
  static const Key localeKoreanKey = Key('settings.locale.ko');
  static const Key premiumKey = Key('settings.premium');
  static const Key restorePurchasesKey = Key('settings.restore_purchases');
  static const Key privacyPolicyKey = Key('settings.privacy_policy');
  static const Key termsOfServiceKey = Key('settings.terms_of_service');
  static const Key licensesKey = Key('settings.licenses');
  static const Key contactSupportKey = Key('settings.contact_support');
  static const Key rateAppKey = Key('settings.rate_app');
  static const Key versionKey = Key('settings.version');
  static const Key debugKey = Key('settings.debug');

  final VoidCallback onOpenPremium;
  final VoidCallback onOpenPrivacy;
  final VoidCallback onOpenTerms;
  final VoidCallback onOpenLicenses;
  final VoidCallback? onOpenDebug;
  final TargetPlatform? targetPlatform;

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

final class _SettingsPageState extends ConsumerState<SettingsPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(_recordPageOpened());
      }
    });
  }

  Future<void> _recordPageOpened() async {
    final analytics = ref.read(analyticsServiceProvider);
    final logger = ref.read(appLoggerProvider);
    try {
      await analytics.logEvent(AnalyticsEvents.settingsOpened);
    } catch (error, stackTrace) {
      logger.error(
        'Failed to record the settings page analytics event.',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  Future<void> _openExternal(Uri target) async {
    var opened = false;
    try {
      opened = await ref.read(externalLinkServiceProvider).open(target);
    } on Object {
      opened = false;
    }
    if (!mounted || opened) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppLocalizations.of(context).settingsLinkOpenFailed),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final themeMode = ref.watch(themeControllerProvider);
    final locale = ref.watch(localeControllerProvider);
    final config = ref.watch(appConfigProvider);
    final appInfo = ref.watch(appInfoProvider).value;
    final premiumActive = ref.watch(effectivePremiumProvider);
    final purchaseStatus = ref.watch(
      premiumControllerProvider.select((value) => value.value?.purchaseStatus),
    );
    final purchaseCommandBusy = switch (purchaseStatus) {
      BillingPurchaseStatus.starting ||
      BillingPurchaseStatus.pending ||
      BillingPurchaseStatus.restoring => true,
      BillingPurchaseStatus.idle ||
      BillingPurchaseStatus.restoreCompleted ||
      BillingPurchaseStatus.cancelled ||
      BillingPurchaseStatus.error ||
      BillingPurchaseStatus.purchased ||
      BillingPurchaseStatus.restored ||
      null => false,
    };
    final supportEmail = config.supportEmail?.trim();
    final supportTarget = supportEmail == null || supportEmail.isEmpty
        ? null
        : Uri(scheme: 'mailto', path: supportEmail);
    final platform = widget.targetPlatform ?? defaultTargetPlatform;
    final storeTarget = switch (platform) {
      TargetPlatform.android => config.playStoreUrl,
      TargetPlatform.iOS || TargetPlatform.macOS => config.appStoreUrl,
      TargetPlatform.fuchsia ||
      TargetPlatform.linux ||
      TargetPlatform.windows => null,
    };

    return Scaffold(
      appBar: AppBar(title: Text(localizations.settingsTitle)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 40),
        children: <Widget>[
          _SectionLabel(localizations.settingsAppearanceSection),
          ListTile(
            leading: const Icon(Icons.palette_outlined),
            title: Text(localizations.settingsThemeTitle),
          ),
          RadioGroup<ThemeMode>(
            groupValue: themeMode,
            onChanged: (ThemeMode? mode) {
              if (mode != null) {
                unawaited(
                  ref.read(themeControllerProvider.notifier).setThemeMode(mode),
                );
              }
            },
            child: Column(
              children: <Widget>[
                RadioListTile<ThemeMode>(
                  key: SettingsPage.themeSystemKey,
                  value: ThemeMode.system,
                  title: Text(localizations.themeModeSystem),
                ),
                RadioListTile<ThemeMode>(
                  key: SettingsPage.themeLightKey,
                  value: ThemeMode.light,
                  title: Text(localizations.themeModeLight),
                ),
                RadioListTile<ThemeMode>(
                  key: SettingsPage.themeDarkKey,
                  value: ThemeMode.dark,
                  title: Text(localizations.themeModeDark),
                ),
              ],
            ),
          ),
          const Divider(),
          if (config.localizationEnabled) ...<Widget>[
            ListTile(
              leading: const Icon(Icons.language_outlined),
              title: Text(localizations.settingsLanguageTitle),
            ),
            RadioGroup<String>(
              groupValue: locale?.languageCode ?? 'system',
              onChanged: (String? languageCode) {
                if (languageCode == null) {
                  return;
                }
                unawaited(
                  ref
                      .read(localeControllerProvider.notifier)
                      .setLocale(
                        languageCode == 'system' ? null : Locale(languageCode),
                      ),
                );
              },
              child: Column(
                children: <Widget>[
                  RadioListTile<String>(
                    key: SettingsPage.localeSystemKey,
                    value: 'system',
                    title: Text(localizations.localeSystem),
                  ),
                  RadioListTile<String>(
                    key: SettingsPage.localeEnglishKey,
                    value: 'en',
                    title: Text(localizations.localeEnglish),
                  ),
                  RadioListTile<String>(
                    key: SettingsPage.localeKoreanKey,
                    value: 'ko',
                    title: Text(localizations.localeKorean),
                  ),
                ],
              ),
            ),
            const Divider(),
          ],
          _SectionLabel(localizations.settingsPremiumSection),
          ListTile(
            key: SettingsPage.premiumKey,
            leading: const Icon(Icons.workspace_premium_outlined),
            title: Text(localizations.settingsPremiumTitle),
            subtitle: Text(
              premiumActive
                  ? localizations.settingsPremiumActiveBody
                  : localizations.settingsPremiumFreeBody,
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: purchaseCommandBusy ? null : widget.onOpenPremium,
          ),
          ListTile(
            key: SettingsPage.restorePurchasesKey,
            leading: const Icon(Icons.restore),
            title: Text(localizations.settingsRestorePurchases),
            onTap: purchaseCommandBusy
                ? null
                : () => unawaited(
                    ref
                        .read(premiumControllerProvider.notifier)
                        .restorePurchases(),
                  ),
          ),
          const Divider(),
          _SectionLabel(localizations.settingsLegalSection),
          ListTile(
            key: SettingsPage.privacyPolicyKey,
            leading: const Icon(Icons.privacy_tip_outlined),
            title: Text(localizations.settingsPrivacyPolicy),
            subtitle: config.privacyPolicyUrl == null
                ? Text(localizations.settingsLinkUnavailable)
                : null,
            trailing: const Icon(Icons.chevron_right),
            onTap: config.privacyPolicyUrl == null
                ? null
                : widget.onOpenPrivacy,
          ),
          ListTile(
            key: SettingsPage.termsOfServiceKey,
            leading: const Icon(Icons.description_outlined),
            title: Text(localizations.settingsTermsOfService),
            subtitle: config.termsOfServiceUrl == null
                ? Text(localizations.settingsLinkUnavailable)
                : null,
            trailing: const Icon(Icons.chevron_right),
            onTap: config.termsOfServiceUrl == null ? null : widget.onOpenTerms,
          ),
          ListTile(
            key: SettingsPage.licensesKey,
            leading: const Icon(Icons.code_outlined),
            title: Text(localizations.settingsLicenses),
            trailing: const Icon(Icons.chevron_right),
            onTap: widget.onOpenLicenses,
          ),
          const Divider(),
          _SectionLabel(localizations.settingsSupportSection),
          ListTile(
            key: SettingsPage.contactSupportKey,
            leading: const Icon(Icons.email_outlined),
            title: Text(localizations.settingsContactSupport),
            subtitle: supportTarget == null
                ? Text(localizations.settingsContactUnavailable)
                : null,
            trailing: supportTarget == null
                ? null
                : const Icon(Icons.open_in_new),
            onTap: supportTarget == null
                ? null
                : () => unawaited(_openExternal(supportTarget)),
          ),
          ListTile(
            key: SettingsPage.rateAppKey,
            leading: const Icon(Icons.star_outline),
            title: Text(localizations.settingsRateApp),
            subtitle: storeTarget == null
                ? Text(localizations.settingsStoreTargetUnavailable)
                : null,
            trailing: storeTarget == null
                ? null
                : const Icon(Icons.open_in_new),
            onTap: storeTarget == null
                ? null
                : () => unawaited(_openExternal(storeTarget)),
          ),
          if (appInfo != null) ...<Widget>[
            const Divider(),
            _SectionLabel(localizations.settingsAboutSection),
            ListTile(
              key: SettingsPage.versionKey,
              leading: const Icon(Icons.info_outline),
              title: Text(appInfo.appName),
              subtitle: Text(
                localizations.settingsVersionAndBuild(
                  appInfo.version,
                  appInfo.buildNumber,
                ),
              ),
            ),
          ],
          if (config.isDevelopment && widget.onOpenDebug != null) ...<Widget>[
            const Divider(),
            _SectionLabel(localizations.settingsDevelopmentSection),
            ListTile(
              key: SettingsPage.debugKey,
              leading: const Icon(Icons.bug_report_outlined),
              title: Text(localizations.settingsDebugMenu),
              trailing: const Icon(Icons.chevron_right),
              onTap: widget.onOpenDebug,
            ),
          ],
        ],
      ),
    );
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
