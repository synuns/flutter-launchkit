abstract final class AnalyticsEvents {
  static const String appOpened = 'app_opened';
  static const String onboardingCompleted = 'onboarding_completed';
  static const String settingsOpened = 'settings_opened';
  static const String themeChanged = 'theme_changed';
  static const String premiumPageViewed = 'premium_page_viewed';
  static const String purchaseStarted = 'purchase_started';
  static const String purchaseCompleted = 'purchase_completed';
  static const String adImpression = 'ad_impression';
  static const String rewardedAdCompleted = 'rewarded_ad_completed';
  static const String exampleActionCompleted = 'example_action_completed';

  static const Set<String> values = <String>{
    appOpened,
    onboardingCompleted,
    settingsOpened,
    themeChanged,
    premiumPageViewed,
    purchaseStarted,
    purchaseCompleted,
    adImpression,
    rewardedAdCompleted,
    exampleActionCompleted,
  };
}

abstract final class AnalyticsParameters {
  static const String themeMode = 'theme_mode';
  static const String source = 'source';
  static const String productId = 'product_id';
  static const String adFormat = 'ad_format';
  static const String placement = 'placement';
  static const String rewardType = 'reward_type';
  static const String completionCount = 'completion_count';
}
