import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ko.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ko'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'LaunchKit'**
  String get appTitle;

  /// No description provided for @commonBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get commonBack;

  /// No description provided for @commonCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get commonCancel;

  /// No description provided for @commonClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get commonClose;

  /// No description provided for @commonConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get commonConfirm;

  /// No description provided for @commonContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get commonContinue;

  /// No description provided for @commonDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get commonDone;

  /// No description provided for @commonNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get commonNext;

  /// No description provided for @commonOk.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get commonOk;

  /// No description provided for @commonOpen.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get commonOpen;

  /// No description provided for @commonReset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get commonReset;

  /// No description provided for @commonRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get commonRetry;

  /// No description provided for @commonSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get commonSkip;

  /// No description provided for @commonLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get commonLoading;

  /// No description provided for @commonEnabled.
  ///
  /// In en, this message translates to:
  /// **'Enabled'**
  String get commonEnabled;

  /// No description provided for @commonDisabled.
  ///
  /// In en, this message translates to:
  /// **'Disabled'**
  String get commonDisabled;

  /// No description provided for @commonAvailable.
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get commonAvailable;

  /// No description provided for @commonUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get commonUnavailable;

  /// No description provided for @commonReady.
  ///
  /// In en, this message translates to:
  /// **'Ready'**
  String get commonReady;

  /// No description provided for @commonNotReady.
  ///
  /// In en, this message translates to:
  /// **'Not ready'**
  String get commonNotReady;

  /// No description provided for @commonSuccess.
  ///
  /// In en, this message translates to:
  /// **'Success'**
  String get commonSuccess;

  /// No description provided for @commonFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get commonFailed;

  /// No description provided for @commonUnknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get commonUnknown;

  /// No description provided for @commonYes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get commonYes;

  /// No description provided for @commonNo.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get commonNo;

  /// No description provided for @commonSystemDefault.
  ///
  /// In en, this message translates to:
  /// **'System default'**
  String get commonSystemDefault;

  /// No description provided for @commonEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get commonEnglish;

  /// No description provided for @commonKorean.
  ///
  /// In en, this message translates to:
  /// **'Korean'**
  String get commonKorean;

  /// No description provided for @commonErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong'**
  String get commonErrorTitle;

  /// No description provided for @commonUnexpectedError.
  ///
  /// In en, this message translates to:
  /// **'An unexpected error occurred. Please try again.'**
  String get commonUnexpectedError;

  /// No description provided for @commonEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing here yet'**
  String get commonEmptyTitle;

  /// No description provided for @commonLoadingContent.
  ///
  /// In en, this message translates to:
  /// **'Loading content'**
  String get commonLoadingContent;

  /// No description provided for @semanticBackButton.
  ///
  /// In en, this message translates to:
  /// **'Go back'**
  String get semanticBackButton;

  /// No description provided for @semanticCloseButton.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get semanticCloseButton;

  /// No description provided for @semanticOpenSettingsButton.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get semanticOpenSettingsButton;

  /// No description provided for @semanticLoadingIndicator.
  ///
  /// In en, this message translates to:
  /// **'Loading'**
  String get semanticLoadingIndicator;

  /// No description provided for @semanticErrorMessage.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get semanticErrorMessage;

  /// No description provided for @semanticPremiumActive.
  ///
  /// In en, this message translates to:
  /// **'Premium is active'**
  String get semanticPremiumActive;

  /// Screen-reader label for paged content.
  ///
  /// In en, this message translates to:
  /// **'Page {current} of {total}'**
  String semanticPageIndicator(int current, int total);

  /// Screen-reader label while an action button is busy.
  ///
  /// In en, this message translates to:
  /// **'{action} in progress'**
  String semanticButtonLoading(String action);

  /// No description provided for @themeModeTitle.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get themeModeTitle;

  /// No description provided for @themeModeSystem.
  ///
  /// In en, this message translates to:
  /// **'Use system theme'**
  String get themeModeSystem;

  /// No description provided for @themeModeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeModeLight;

  /// No description provided for @themeModeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeModeDark;

  /// No description provided for @localeTitle.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get localeTitle;

  /// No description provided for @localeSystem.
  ///
  /// In en, this message translates to:
  /// **'Use system language'**
  String get localeSystem;

  /// No description provided for @localeEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get localeEnglish;

  /// No description provided for @localeKorean.
  ///
  /// In en, this message translates to:
  /// **'한국어'**
  String get localeKorean;

  /// No description provided for @themeUpdatedSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Theme updated'**
  String get themeUpdatedSnackbar;

  /// No description provided for @localeUpdatedSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Language updated'**
  String get localeUpdatedSnackbar;

  /// No description provided for @preferenceSaveFailedSnackbar.
  ///
  /// In en, this message translates to:
  /// **'The setting changed for this session, but could not be saved.'**
  String get preferenceSaveFailedSnackbar;

  /// No description provided for @onboardingTitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome to LaunchKit'**
  String get onboardingTitle;

  /// No description provided for @onboardingPageOneTitle.
  ///
  /// In en, this message translates to:
  /// **'Start with the useful part'**
  String get onboardingPageOneTitle;

  /// No description provided for @onboardingPageOneBody.
  ///
  /// In en, this message translates to:
  /// **'A focused starter keeps setup out of the way so you can build the feature people need.'**
  String get onboardingPageOneBody;

  /// No description provided for @onboardingPageTwoTitle.
  ///
  /// In en, this message translates to:
  /// **'Production seams included'**
  String get onboardingPageTwoTitle;

  /// No description provided for @onboardingPageTwoBody.
  ///
  /// In en, this message translates to:
  /// **'Analytics, purchases, ads, and crash reporting stay replaceable and safe to develop without accounts.'**
  String get onboardingPageTwoBody;

  /// No description provided for @onboardingPageThreeTitle.
  ///
  /// In en, this message translates to:
  /// **'Make it yours'**
  String get onboardingPageThreeTitle;

  /// No description provided for @onboardingPageThreeBody.
  ///
  /// In en, this message translates to:
  /// **'Choose a theme and language now. You can change both later in Settings.'**
  String get onboardingPageThreeBody;

  /// No description provided for @onboardingBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get onboardingBack;

  /// No description provided for @onboardingNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get onboardingNext;

  /// No description provided for @onboardingSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip setup'**
  String get onboardingSkip;

  /// No description provided for @onboardingFinish.
  ///
  /// In en, this message translates to:
  /// **'Get started'**
  String get onboardingFinish;

  /// No description provided for @onboardingCompletedSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Setup complete'**
  String get onboardingCompletedSnackbar;

  /// Screen-reader label for onboarding progress.
  ///
  /// In en, this message translates to:
  /// **'Onboarding, page {current} of {total}'**
  String onboardingProgressLabel(int current, int total);

  /// No description provided for @premiumTitle.
  ///
  /// In en, this message translates to:
  /// **'Premium'**
  String get premiumTitle;

  /// No description provided for @premiumHeadline.
  ///
  /// In en, this message translates to:
  /// **'Keep the workbench quiet'**
  String get premiumHeadline;

  /// No description provided for @premiumDescription.
  ///
  /// In en, this message translates to:
  /// **'Unlock the ad-free version with one purchase.'**
  String get premiumDescription;

  /// No description provided for @premiumFeatureAdFree.
  ///
  /// In en, this message translates to:
  /// **'Remove all ads'**
  String get premiumFeatureAdFree;

  /// No description provided for @premiumFeatureSupport.
  ///
  /// In en, this message translates to:
  /// **'Support continued development'**
  String get premiumFeatureSupport;

  /// No description provided for @premiumOneTimePurchase.
  ///
  /// In en, this message translates to:
  /// **'One-time purchase'**
  String get premiumOneTimePurchase;

  /// Localized store price followed by the purchase cadence.
  ///
  /// In en, this message translates to:
  /// **'{price} one-time'**
  String premiumPrice(String price);

  /// No description provided for @premiumBuy.
  ///
  /// In en, this message translates to:
  /// **'Buy premium'**
  String get premiumBuy;

  /// Purchase button containing the localized store price.
  ///
  /// In en, this message translates to:
  /// **'Buy for {price}'**
  String premiumBuyForPrice(String price);

  /// No description provided for @premiumRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore purchases'**
  String get premiumRestore;

  /// No description provided for @premiumLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading purchase options'**
  String get premiumLoading;

  /// No description provided for @premiumStoreUnavailableTitle.
  ///
  /// In en, this message translates to:
  /// **'Purchases are unavailable'**
  String get premiumStoreUnavailableTitle;

  /// No description provided for @premiumStoreUnavailableBody.
  ///
  /// In en, this message translates to:
  /// **'The store cannot be reached right now. Try again later.'**
  String get premiumStoreUnavailableBody;

  /// No description provided for @premiumProductUnavailableTitle.
  ///
  /// In en, this message translates to:
  /// **'Premium is not configured'**
  String get premiumProductUnavailableTitle;

  /// No description provided for @premiumProductUnavailableBody.
  ///
  /// In en, this message translates to:
  /// **'This build does not have a purchasable premium product.'**
  String get premiumProductUnavailableBody;

  /// No description provided for @premiumActiveTitle.
  ///
  /// In en, this message translates to:
  /// **'Premium is active'**
  String get premiumActiveTitle;

  /// No description provided for @premiumActiveBody.
  ///
  /// In en, this message translates to:
  /// **'Thank you for supporting the app. Ads are disabled.'**
  String get premiumActiveBody;

  /// No description provided for @premiumPendingTitle.
  ///
  /// In en, this message translates to:
  /// **'Purchase pending'**
  String get premiumPendingTitle;

  /// No description provided for @premiumPendingBody.
  ///
  /// In en, this message translates to:
  /// **'The store is still processing this purchase.'**
  String get premiumPendingBody;

  /// No description provided for @premiumPurchaseCancelled.
  ///
  /// In en, this message translates to:
  /// **'Purchase cancelled'**
  String get premiumPurchaseCancelled;

  /// No description provided for @premiumPurchaseFailed.
  ///
  /// In en, this message translates to:
  /// **'The purchase could not be completed.'**
  String get premiumPurchaseFailed;

  /// No description provided for @premiumPurchaseSucceeded.
  ///
  /// In en, this message translates to:
  /// **'Premium unlocked'**
  String get premiumPurchaseSucceeded;

  /// No description provided for @premiumRestoreSucceeded.
  ///
  /// In en, this message translates to:
  /// **'Purchases restored'**
  String get premiumRestoreSucceeded;

  /// No description provided for @premiumRestoreCompleted.
  ///
  /// In en, this message translates to:
  /// **'Restore request completed. Eligible purchases update automatically.'**
  String get premiumRestoreCompleted;

  /// No description provided for @premiumStatusFree.
  ///
  /// In en, this message translates to:
  /// **'Free'**
  String get premiumStatusFree;

  /// No description provided for @premiumStatusActive.
  ///
  /// In en, this message translates to:
  /// **'Premium'**
  String get premiumStatusActive;

  /// No description provided for @premiumStatusPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get premiumStatusPending;

  /// No description provided for @adBannerSemanticLabel.
  ///
  /// In en, this message translates to:
  /// **'Advertisement'**
  String get adBannerSemanticLabel;

  /// No description provided for @adBannerLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading advertisement'**
  String get adBannerLoading;

  /// No description provided for @adBannerUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Advertisement unavailable'**
  String get adBannerUnavailable;

  /// No description provided for @adInterstitialNotReady.
  ///
  /// In en, this message translates to:
  /// **'The interstitial ad is not ready.'**
  String get adInterstitialNotReady;

  /// No description provided for @adRewardedNotReady.
  ///
  /// In en, this message translates to:
  /// **'The rewarded ad is not ready.'**
  String get adRewardedNotReady;

  /// No description provided for @adShowSucceeded.
  ///
  /// In en, this message translates to:
  /// **'Ad shown'**
  String get adShowSucceeded;

  /// No description provided for @adShowFailed.
  ///
  /// In en, this message translates to:
  /// **'The ad could not be shown.'**
  String get adShowFailed;

  /// No description provided for @adDisabled.
  ///
  /// In en, this message translates to:
  /// **'Ads are disabled.'**
  String get adDisabled;

  /// No description provided for @adRemovedForPremium.
  ///
  /// In en, this message translates to:
  /// **'Ads removed with Premium'**
  String get adRemovedForPremium;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @settingsAppearanceSection.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get settingsAppearanceSection;

  /// No description provided for @settingsThemeTitle.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get settingsThemeTitle;

  /// No description provided for @settingsLanguageTitle.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get settingsLanguageTitle;

  /// No description provided for @settingsPremiumSection.
  ///
  /// In en, this message translates to:
  /// **'Premium'**
  String get settingsPremiumSection;

  /// No description provided for @settingsPremiumTitle.
  ///
  /// In en, this message translates to:
  /// **'Premium status'**
  String get settingsPremiumTitle;

  /// No description provided for @settingsPremiumFreeBody.
  ///
  /// In en, this message translates to:
  /// **'Upgrade once to remove ads.'**
  String get settingsPremiumFreeBody;

  /// No description provided for @settingsPremiumActiveBody.
  ///
  /// In en, this message translates to:
  /// **'Premium is active and ads are off.'**
  String get settingsPremiumActiveBody;

  /// No description provided for @settingsViewPremium.
  ///
  /// In en, this message translates to:
  /// **'View premium'**
  String get settingsViewPremium;

  /// No description provided for @settingsRestorePurchases.
  ///
  /// In en, this message translates to:
  /// **'Restore purchases'**
  String get settingsRestorePurchases;

  /// No description provided for @settingsLegalSection.
  ///
  /// In en, this message translates to:
  /// **'Legal'**
  String get settingsLegalSection;

  /// No description provided for @settingsPrivacyPolicy.
  ///
  /// In en, this message translates to:
  /// **'Privacy policy'**
  String get settingsPrivacyPolicy;

  /// No description provided for @settingsTermsOfService.
  ///
  /// In en, this message translates to:
  /// **'Terms of service'**
  String get settingsTermsOfService;

  /// No description provided for @settingsLicenses.
  ///
  /// In en, this message translates to:
  /// **'Open-source licenses'**
  String get settingsLicenses;

  /// No description provided for @settingsSupportSection.
  ///
  /// In en, this message translates to:
  /// **'Support'**
  String get settingsSupportSection;

  /// No description provided for @settingsContactSupport.
  ///
  /// In en, this message translates to:
  /// **'Contact support'**
  String get settingsContactSupport;

  /// No description provided for @settingsRateApp.
  ///
  /// In en, this message translates to:
  /// **'Rate this app'**
  String get settingsRateApp;

  /// No description provided for @settingsAboutSection.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get settingsAboutSection;

  /// Application version and build number.
  ///
  /// In en, this message translates to:
  /// **'Version {version} ({buildNumber})'**
  String settingsVersionAndBuild(String version, String buildNumber);

  /// No description provided for @settingsDevelopmentSection.
  ///
  /// In en, this message translates to:
  /// **'Development'**
  String get settingsDevelopmentSection;

  /// No description provided for @settingsDebugMenu.
  ///
  /// In en, this message translates to:
  /// **'Debug menu'**
  String get settingsDebugMenu;

  /// No description provided for @settingsLinkUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This destination is not configured.'**
  String get settingsLinkUnavailable;

  /// No description provided for @settingsLinkOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the destination.'**
  String get settingsLinkOpenFailed;

  /// No description provided for @settingsContactUnavailable.
  ///
  /// In en, this message translates to:
  /// **'A support email is not configured.'**
  String get settingsContactUnavailable;

  /// No description provided for @settingsStoreTargetUnavailable.
  ///
  /// In en, this message translates to:
  /// **'A store page is not configured for this platform.'**
  String get settingsStoreTargetUnavailable;

  /// No description provided for @privacyPolicyTitle.
  ///
  /// In en, this message translates to:
  /// **'Privacy policy'**
  String get privacyPolicyTitle;

  /// No description provided for @privacyPolicyBody.
  ///
  /// In en, this message translates to:
  /// **'Review how this app handles data in the published privacy policy.'**
  String get privacyPolicyBody;

  /// No description provided for @privacyPolicyOpen.
  ///
  /// In en, this message translates to:
  /// **'Open privacy policy'**
  String get privacyPolicyOpen;

  /// No description provided for @termsOfServiceTitle.
  ///
  /// In en, this message translates to:
  /// **'Terms of service'**
  String get termsOfServiceTitle;

  /// No description provided for @termsOfServiceBody.
  ///
  /// In en, this message translates to:
  /// **'Review the terms that apply when using this app.'**
  String get termsOfServiceBody;

  /// No description provided for @termsOfServiceOpen.
  ///
  /// In en, this message translates to:
  /// **'Open terms of service'**
  String get termsOfServiceOpen;

  /// No description provided for @licensesTitle.
  ///
  /// In en, this message translates to:
  /// **'Open-source licenses'**
  String get licensesTitle;

  /// Version shown by Flutter's license page.
  ///
  /// In en, this message translates to:
  /// **'Version {version} ({buildNumber})'**
  String licensesApplicationVersion(String version, String buildNumber);

  /// No description provided for @homeTitle.
  ///
  /// In en, this message translates to:
  /// **'Workbench'**
  String get homeTitle;

  /// No description provided for @homeWelcomeTitle.
  ///
  /// In en, this message translates to:
  /// **'Ready to build'**
  String get homeWelcomeTitle;

  /// No description provided for @homeWelcomeBody.
  ///
  /// In en, this message translates to:
  /// **'This removable example shows the starter\'s state, persistence, analytics, premium, and ad seams.'**
  String get homeWelcomeBody;

  /// No description provided for @homeTrackerTitle.
  ///
  /// In en, this message translates to:
  /// **'Completion tracker'**
  String get homeTrackerTitle;

  /// No description provided for @homeTrackerBody.
  ///
  /// In en, this message translates to:
  /// **'Complete the example action to exercise the production-ready flow.'**
  String get homeTrackerBody;

  /// Number of completed example actions.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No actions completed} =1{1 action completed} other{{count} actions completed}}'**
  String homeCompletionCount(int count);

  /// No description provided for @homeCompleteAction.
  ///
  /// In en, this message translates to:
  /// **'Complete action'**
  String get homeCompleteAction;

  /// No description provided for @homeCompletingAction.
  ///
  /// In en, this message translates to:
  /// **'Completing action'**
  String get homeCompletingAction;

  /// Screen-reader label for the example completion button.
  ///
  /// In en, this message translates to:
  /// **'Complete example action. Current count: {count}'**
  String homeCompletionSemanticLabel(int count);

  /// No description provided for @homePremiumBadge.
  ///
  /// In en, this message translates to:
  /// **'Premium active'**
  String get homePremiumBadge;

  /// No description provided for @homeFreeBadge.
  ///
  /// In en, this message translates to:
  /// **'Free plan'**
  String get homeFreeBadge;

  /// No description provided for @homeActionCompletedSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Action completed'**
  String get homeActionCompletedSnackbar;

  /// No description provided for @homeActionSaveFailedSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Action completed for this session, but could not be saved.'**
  String get homeActionSaveFailedSnackbar;

  /// No description provided for @homeOpenSettingsSemanticLabel.
  ///
  /// In en, this message translates to:
  /// **'Open app settings'**
  String get homeOpenSettingsSemanticLabel;

  /// No description provided for @debugTitle.
  ///
  /// In en, this message translates to:
  /// **'Debug menu'**
  String get debugTitle;

  /// No description provided for @debugBuildSection.
  ///
  /// In en, this message translates to:
  /// **'Build information'**
  String get debugBuildSection;

  /// Current build environment.
  ///
  /// In en, this message translates to:
  /// **'Environment: {environment}'**
  String debugEnvironmentValue(String environment);

  /// Version displayed in the debug menu.
  ///
  /// In en, this message translates to:
  /// **'Version {version} ({buildNumber})'**
  String debugVersionValue(String version, String buildNumber);

  /// No description provided for @debugFirebaseStatus.
  ///
  /// In en, this message translates to:
  /// **'Firebase'**
  String get debugFirebaseStatus;

  /// No description provided for @debugTestAdsStatus.
  ///
  /// In en, this message translates to:
  /// **'Test ads'**
  String get debugTestAdsStatus;

  /// Named integration and its current status.
  ///
  /// In en, this message translates to:
  /// **'{integration}: {status}'**
  String debugIntegrationStatus(String integration, String status);

  /// No description provided for @debugPremiumSection.
  ///
  /// In en, this message translates to:
  /// **'Premium override'**
  String get debugPremiumSection;

  /// No description provided for @debugPremiumUseActual.
  ///
  /// In en, this message translates to:
  /// **'Use actual entitlement'**
  String get debugPremiumUseActual;

  /// No description provided for @debugPremiumForceOn.
  ///
  /// In en, this message translates to:
  /// **'Force premium on'**
  String get debugPremiumForceOn;

  /// No description provided for @debugPremiumForceOff.
  ///
  /// In en, this message translates to:
  /// **'Force premium off'**
  String get debugPremiumForceOff;

  /// No description provided for @debugPremiumOverrideCleared.
  ///
  /// In en, this message translates to:
  /// **'Premium override cleared'**
  String get debugPremiumOverrideCleared;

  /// No description provided for @debugPremiumForcedOn.
  ///
  /// In en, this message translates to:
  /// **'Premium forced on'**
  String get debugPremiumForcedOn;

  /// No description provided for @debugPremiumForcedOff.
  ///
  /// In en, this message translates to:
  /// **'Premium forced off'**
  String get debugPremiumForcedOff;

  /// No description provided for @debugDataSection.
  ///
  /// In en, this message translates to:
  /// **'Local data'**
  String get debugDataSection;

  /// No description provided for @debugResetOnboarding.
  ///
  /// In en, this message translates to:
  /// **'Reset onboarding'**
  String get debugResetOnboarding;

  /// No description provided for @debugResetStorage.
  ///
  /// In en, this message translates to:
  /// **'Reset all app data'**
  String get debugResetStorage;

  /// No description provided for @debugResetOnboardingTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset onboarding?'**
  String get debugResetOnboardingTitle;

  /// No description provided for @debugResetOnboardingMessage.
  ///
  /// In en, this message translates to:
  /// **'Onboarding will appear the next time routing refreshes.'**
  String get debugResetOnboardingMessage;

  /// No description provided for @debugResetStorageTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset all app data?'**
  String get debugResetStorageTitle;

  /// No description provided for @debugResetStorageMessage.
  ///
  /// In en, this message translates to:
  /// **'All LaunchKit preferences on this device will be removed. This cannot be undone.'**
  String get debugResetStorageMessage;

  /// No description provided for @debugOnboardingResetSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Onboarding reset'**
  String get debugOnboardingResetSnackbar;

  /// No description provided for @debugStorageResetSnackbar.
  ///
  /// In en, this message translates to:
  /// **'App data reset'**
  String get debugStorageResetSnackbar;

  /// No description provided for @debugAdsSection.
  ///
  /// In en, this message translates to:
  /// **'Ads'**
  String get debugAdsSection;

  /// No description provided for @debugPreloadInterstitial.
  ///
  /// In en, this message translates to:
  /// **'Preload interstitial'**
  String get debugPreloadInterstitial;

  /// No description provided for @debugShowInterstitial.
  ///
  /// In en, this message translates to:
  /// **'Show interstitial'**
  String get debugShowInterstitial;

  /// No description provided for @debugPreloadRewarded.
  ///
  /// In en, this message translates to:
  /// **'Preload rewarded ad'**
  String get debugPreloadRewarded;

  /// No description provided for @debugShowRewarded.
  ///
  /// In en, this message translates to:
  /// **'Show rewarded ad'**
  String get debugShowRewarded;

  /// No description provided for @debugAdPreloadRequested.
  ///
  /// In en, this message translates to:
  /// **'Ad preload requested'**
  String get debugAdPreloadRequested;

  /// Result returned by a debug ad action.
  ///
  /// In en, this message translates to:
  /// **'Ad result: {result}'**
  String debugAdResult(String result);

  /// No description provided for @debugDiagnosticsSection.
  ///
  /// In en, this message translates to:
  /// **'Diagnostics'**
  String get debugDiagnosticsSection;

  /// No description provided for @debugSendAnalyticsTest.
  ///
  /// In en, this message translates to:
  /// **'Send analytics test'**
  String get debugSendAnalyticsTest;

  /// No description provided for @debugRecordNonfatal.
  ///
  /// In en, this message translates to:
  /// **'Record nonfatal error'**
  String get debugRecordNonfatal;

  /// No description provided for @debugTriggerCrash.
  ///
  /// In en, this message translates to:
  /// **'Trigger test crash'**
  String get debugTriggerCrash;

  /// No description provided for @debugAnalyticsSentSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Analytics test event sent'**
  String get debugAnalyticsSentSnackbar;

  /// No description provided for @debugNonfatalRecordedSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Nonfatal test error recorded'**
  String get debugNonfatalRecordedSnackbar;

  /// No description provided for @debugCrashTitle.
  ///
  /// In en, this message translates to:
  /// **'Trigger a test crash?'**
  String get debugCrashTitle;

  /// No description provided for @debugCrashMessage.
  ///
  /// In en, this message translates to:
  /// **'The app will terminate immediately. Use this only while validating crash reporting.'**
  String get debugCrashMessage;

  /// No description provided for @debugCrashConfirm.
  ///
  /// In en, this message translates to:
  /// **'Trigger crash'**
  String get debugCrashConfirm;

  /// No description provided for @debugActionFailedSnackbar.
  ///
  /// In en, this message translates to:
  /// **'The debug action failed.'**
  String get debugActionFailedSnackbar;

  /// No description provided for @pageNotFoundTitle.
  ///
  /// In en, this message translates to:
  /// **'Page not found'**
  String get pageNotFoundTitle;

  /// No description provided for @pageNotFoundBody.
  ///
  /// In en, this message translates to:
  /// **'The requested page does not exist.'**
  String get pageNotFoundBody;

  /// No description provided for @pageNotFoundGoHome.
  ///
  /// In en, this message translates to:
  /// **'Go to workbench'**
  String get pageNotFoundGoHome;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ko'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ko':
      return AppLocalizationsKo();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
