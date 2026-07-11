// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'LaunchKit';

  @override
  String get commonBack => 'Back';

  @override
  String get commonCancel => 'Cancel';

  @override
  String get commonClose => 'Close';

  @override
  String get commonConfirm => 'Confirm';

  @override
  String get commonContinue => 'Continue';

  @override
  String get commonDone => 'Done';

  @override
  String get commonNext => 'Next';

  @override
  String get commonOk => 'OK';

  @override
  String get commonOpen => 'Open';

  @override
  String get commonReset => 'Reset';

  @override
  String get commonRetry => 'Retry';

  @override
  String get commonSkip => 'Skip';

  @override
  String get commonLoading => 'Loading…';

  @override
  String get commonEnabled => 'Enabled';

  @override
  String get commonDisabled => 'Disabled';

  @override
  String get commonAvailable => 'Available';

  @override
  String get commonUnavailable => 'Unavailable';

  @override
  String get commonReady => 'Ready';

  @override
  String get commonNotReady => 'Not ready';

  @override
  String get commonSuccess => 'Success';

  @override
  String get commonFailed => 'Failed';

  @override
  String get commonUnknown => 'Unknown';

  @override
  String get commonYes => 'Yes';

  @override
  String get commonNo => 'No';

  @override
  String get commonSystemDefault => 'System default';

  @override
  String get commonEnglish => 'English';

  @override
  String get commonKorean => 'Korean';

  @override
  String get commonErrorTitle => 'Something went wrong';

  @override
  String get commonUnexpectedError =>
      'An unexpected error occurred. Please try again.';

  @override
  String get commonEmptyTitle => 'Nothing here yet';

  @override
  String get commonLoadingContent => 'Loading content';

  @override
  String get semanticBackButton => 'Go back';

  @override
  String get semanticCloseButton => 'Close';

  @override
  String get semanticOpenSettingsButton => 'Open settings';

  @override
  String get semanticLoadingIndicator => 'Loading';

  @override
  String get semanticErrorMessage => 'Error';

  @override
  String get semanticPremiumActive => 'Premium is active';

  @override
  String semanticPageIndicator(int current, int total) {
    return 'Page $current of $total';
  }

  @override
  String semanticButtonLoading(String action) {
    return '$action in progress';
  }

  @override
  String get themeModeTitle => 'Theme';

  @override
  String get themeModeSystem => 'Use system theme';

  @override
  String get themeModeLight => 'Light';

  @override
  String get themeModeDark => 'Dark';

  @override
  String get localeTitle => 'Language';

  @override
  String get localeSystem => 'Use system language';

  @override
  String get localeEnglish => 'English';

  @override
  String get localeKorean => '한국어';

  @override
  String get themeUpdatedSnackbar => 'Theme updated';

  @override
  String get localeUpdatedSnackbar => 'Language updated';

  @override
  String get preferenceSaveFailedSnackbar =>
      'The setting changed for this session, but could not be saved.';

  @override
  String get onboardingTitle => 'Welcome to LaunchKit';

  @override
  String get onboardingPageOneTitle => 'Start with the useful part';

  @override
  String get onboardingPageOneBody =>
      'A focused starter keeps setup out of the way so you can build the feature people need.';

  @override
  String get onboardingPageTwoTitle => 'Production seams included';

  @override
  String get onboardingPageTwoBody =>
      'Analytics, purchases, ads, and crash reporting stay replaceable and safe to develop without accounts.';

  @override
  String get onboardingPageThreeTitle => 'Make it yours';

  @override
  String get onboardingPageThreeBody =>
      'Choose a theme and language now. You can change both later in Settings.';

  @override
  String get onboardingBack => 'Back';

  @override
  String get onboardingNext => 'Next';

  @override
  String get onboardingSkip => 'Skip setup';

  @override
  String get onboardingFinish => 'Get started';

  @override
  String get onboardingCompletedSnackbar => 'Setup complete';

  @override
  String onboardingProgressLabel(int current, int total) {
    return 'Onboarding, page $current of $total';
  }

  @override
  String get premiumTitle => 'Premium';

  @override
  String get premiumHeadline => 'Keep the workbench quiet';

  @override
  String get premiumDescription =>
      'Unlock the ad-free version with one purchase.';

  @override
  String get premiumFeatureAdFree => 'Remove all ads';

  @override
  String get premiumFeatureSupport => 'Support continued development';

  @override
  String get premiumOneTimePurchase => 'One-time purchase';

  @override
  String premiumPrice(String price) {
    return '$price one-time';
  }

  @override
  String get premiumBuy => 'Buy premium';

  @override
  String premiumBuyForPrice(String price) {
    return 'Buy for $price';
  }

  @override
  String get premiumRestore => 'Restore purchases';

  @override
  String get premiumLoading => 'Loading purchase options';

  @override
  String get premiumStoreUnavailableTitle => 'Purchases are unavailable';

  @override
  String get premiumStoreUnavailableBody =>
      'The store cannot be reached right now. Try again later.';

  @override
  String get premiumProductUnavailableTitle => 'Premium is not configured';

  @override
  String get premiumProductUnavailableBody =>
      'This build does not have a purchasable premium product.';

  @override
  String get premiumActiveTitle => 'Premium is active';

  @override
  String get premiumActiveBody =>
      'Thank you for supporting the app. Ads are disabled.';

  @override
  String get premiumPendingTitle => 'Purchase pending';

  @override
  String get premiumPendingBody =>
      'The store is still processing this purchase.';

  @override
  String get premiumPurchaseCancelled => 'Purchase cancelled';

  @override
  String get premiumPurchaseFailed => 'The purchase could not be completed.';

  @override
  String get premiumPurchaseSucceeded => 'Premium unlocked';

  @override
  String get premiumRestoreSucceeded => 'Purchases restored';

  @override
  String get premiumRestoreCompleted =>
      'Restore request completed. Eligible purchases update automatically.';

  @override
  String get premiumStatusFree => 'Free';

  @override
  String get premiumStatusActive => 'Premium';

  @override
  String get premiumStatusPending => 'Pending';

  @override
  String get adBannerSemanticLabel => 'Advertisement';

  @override
  String get adBannerLoading => 'Loading advertisement';

  @override
  String get adBannerUnavailable => 'Advertisement unavailable';

  @override
  String get adInterstitialNotReady => 'The interstitial ad is not ready.';

  @override
  String get adRewardedNotReady => 'The rewarded ad is not ready.';

  @override
  String get adShowSucceeded => 'Ad shown';

  @override
  String get adShowFailed => 'The ad could not be shown.';

  @override
  String get adDisabled => 'Ads are disabled.';

  @override
  String get adRemovedForPremium => 'Ads removed with Premium';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsAppearanceSection => 'Appearance';

  @override
  String get settingsThemeTitle => 'Theme';

  @override
  String get settingsLanguageTitle => 'Language';

  @override
  String get settingsPremiumSection => 'Premium';

  @override
  String get settingsPremiumTitle => 'Premium status';

  @override
  String get settingsPremiumFreeBody => 'Upgrade once to remove ads.';

  @override
  String get settingsPremiumActiveBody => 'Premium is active and ads are off.';

  @override
  String get settingsViewPremium => 'View premium';

  @override
  String get settingsRestorePurchases => 'Restore purchases';

  @override
  String get settingsLegalSection => 'Legal';

  @override
  String get settingsPrivacyPolicy => 'Privacy policy';

  @override
  String get settingsTermsOfService => 'Terms of service';

  @override
  String get settingsLicenses => 'Open-source licenses';

  @override
  String get settingsSupportSection => 'Support';

  @override
  String get settingsContactSupport => 'Contact support';

  @override
  String get settingsRateApp => 'Rate this app';

  @override
  String get settingsAboutSection => 'About';

  @override
  String settingsVersionAndBuild(String version, String buildNumber) {
    return 'Version $version ($buildNumber)';
  }

  @override
  String get settingsDevelopmentSection => 'Development';

  @override
  String get settingsDebugMenu => 'Debug menu';

  @override
  String get settingsLinkUnavailable => 'This destination is not configured.';

  @override
  String get settingsLinkOpenFailed => 'Could not open the destination.';

  @override
  String get settingsContactUnavailable => 'A support email is not configured.';

  @override
  String get settingsStoreTargetUnavailable =>
      'A store page is not configured for this platform.';

  @override
  String get privacyPolicyTitle => 'Privacy policy';

  @override
  String get privacyPolicyBody =>
      'Review how this app handles data in the published privacy policy.';

  @override
  String get privacyPolicyOpen => 'Open privacy policy';

  @override
  String get termsOfServiceTitle => 'Terms of service';

  @override
  String get termsOfServiceBody =>
      'Review the terms that apply when using this app.';

  @override
  String get termsOfServiceOpen => 'Open terms of service';

  @override
  String get licensesTitle => 'Open-source licenses';

  @override
  String licensesApplicationVersion(String version, String buildNumber) {
    return 'Version $version ($buildNumber)';
  }

  @override
  String get homeTitle => 'Workbench';

  @override
  String get homeWelcomeTitle => 'Ready to build';

  @override
  String get homeWelcomeBody =>
      'This removable example shows the starter\'s state, persistence, analytics, premium, and ad seams.';

  @override
  String get homeTrackerTitle => 'Completion tracker';

  @override
  String get homeTrackerBody =>
      'Complete the example action to exercise the production-ready flow.';

  @override
  String homeCompletionCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count actions completed',
      one: '1 action completed',
      zero: 'No actions completed',
    );
    return '$_temp0';
  }

  @override
  String get homeCompleteAction => 'Complete action';

  @override
  String get homeCompletingAction => 'Completing action';

  @override
  String homeCompletionSemanticLabel(int count) {
    return 'Complete example action. Current count: $count';
  }

  @override
  String get homePremiumBadge => 'Premium active';

  @override
  String get homeFreeBadge => 'Free plan';

  @override
  String get homeActionCompletedSnackbar => 'Action completed';

  @override
  String get homeActionSaveFailedSnackbar =>
      'Action completed for this session, but could not be saved.';

  @override
  String get homeOpenSettingsSemanticLabel => 'Open app settings';

  @override
  String get debugTitle => 'Debug menu';

  @override
  String get debugBuildSection => 'Build information';

  @override
  String debugEnvironmentValue(String environment) {
    return 'Environment: $environment';
  }

  @override
  String debugVersionValue(String version, String buildNumber) {
    return 'Version $version ($buildNumber)';
  }

  @override
  String get debugFirebaseStatus => 'Firebase';

  @override
  String get debugTestAdsStatus => 'Test ads';

  @override
  String debugIntegrationStatus(String integration, String status) {
    return '$integration: $status';
  }

  @override
  String get debugPremiumSection => 'Premium override';

  @override
  String get debugPremiumUseActual => 'Use actual entitlement';

  @override
  String get debugPremiumForceOn => 'Force premium on';

  @override
  String get debugPremiumForceOff => 'Force premium off';

  @override
  String get debugPremiumOverrideCleared => 'Premium override cleared';

  @override
  String get debugPremiumForcedOn => 'Premium forced on';

  @override
  String get debugPremiumForcedOff => 'Premium forced off';

  @override
  String get debugDataSection => 'Local data';

  @override
  String get debugResetOnboarding => 'Reset onboarding';

  @override
  String get debugResetStorage => 'Reset all app data';

  @override
  String get debugResetOnboardingTitle => 'Reset onboarding?';

  @override
  String get debugResetOnboardingMessage =>
      'Onboarding will appear the next time routing refreshes.';

  @override
  String get debugResetStorageTitle => 'Reset all app data?';

  @override
  String get debugResetStorageMessage =>
      'All LaunchKit preferences on this device will be removed. This cannot be undone.';

  @override
  String get debugOnboardingResetSnackbar => 'Onboarding reset';

  @override
  String get debugStorageResetSnackbar => 'App data reset';

  @override
  String get debugAdsSection => 'Ads';

  @override
  String get debugPreloadInterstitial => 'Preload interstitial';

  @override
  String get debugShowInterstitial => 'Show interstitial';

  @override
  String get debugPreloadRewarded => 'Preload rewarded ad';

  @override
  String get debugShowRewarded => 'Show rewarded ad';

  @override
  String get debugAdPreloadRequested => 'Ad preload requested';

  @override
  String debugAdResult(String result) {
    return 'Ad result: $result';
  }

  @override
  String get debugDiagnosticsSection => 'Diagnostics';

  @override
  String get debugSendAnalyticsTest => 'Send analytics test';

  @override
  String get debugRecordNonfatal => 'Record nonfatal error';

  @override
  String get debugTriggerCrash => 'Trigger test crash';

  @override
  String get debugAnalyticsSentSnackbar => 'Analytics test event sent';

  @override
  String get debugNonfatalRecordedSnackbar => 'Nonfatal test error recorded';

  @override
  String get debugCrashTitle => 'Trigger a test crash?';

  @override
  String get debugCrashMessage =>
      'The app will terminate immediately. Use this only while validating crash reporting.';

  @override
  String get debugCrashConfirm => 'Trigger crash';

  @override
  String get debugActionFailedSnackbar => 'The debug action failed.';

  @override
  String get pageNotFoundTitle => 'Page not found';

  @override
  String get pageNotFoundBody => 'The requested page does not exist.';

  @override
  String get pageNotFoundGoHome => 'Go to workbench';
}
