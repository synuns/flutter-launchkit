// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Korean (`ko`).
class AppLocalizationsKo extends AppLocalizations {
  AppLocalizationsKo([String locale = 'ko']) : super(locale);

  @override
  String get appTitle => '런치킷';

  @override
  String get commonBack => '뒤로';

  @override
  String get commonCancel => '취소';

  @override
  String get commonClose => '닫기';

  @override
  String get commonConfirm => '확인';

  @override
  String get commonContinue => '계속';

  @override
  String get commonDone => '완료';

  @override
  String get commonNext => '다음';

  @override
  String get commonOk => '확인';

  @override
  String get commonOpen => '열기';

  @override
  String get commonReset => '초기화';

  @override
  String get commonRetry => '다시 시도';

  @override
  String get commonSkip => '건너뛰기';

  @override
  String get commonLoading => '불러오는 중…';

  @override
  String get commonEnabled => '사용';

  @override
  String get commonDisabled => '사용 안 함';

  @override
  String get commonAvailable => '사용 가능';

  @override
  String get commonUnavailable => '사용 불가';

  @override
  String get commonReady => '준비됨';

  @override
  String get commonNotReady => '준비되지 않음';

  @override
  String get commonSuccess => '성공';

  @override
  String get commonFailed => '실패';

  @override
  String get commonUnknown => '알 수 없음';

  @override
  String get commonYes => '예';

  @override
  String get commonNo => '아니요';

  @override
  String get commonSystemDefault => '시스템 기본값';

  @override
  String get commonEnglish => 'English';

  @override
  String get commonKorean => '한국어';

  @override
  String get commonErrorTitle => '문제가 발생했어요';

  @override
  String get commonUnexpectedError => '예상치 못한 오류가 발생했어요. 다시 시도해 주세요.';

  @override
  String get commonEmptyTitle => '아직 내용이 없어요';

  @override
  String get commonLoadingContent => '콘텐츠를 불러오는 중';

  @override
  String get semanticBackButton => '뒤로 가기';

  @override
  String get semanticCloseButton => '닫기';

  @override
  String get semanticOpenSettingsButton => '설정 열기';

  @override
  String get semanticLoadingIndicator => '불러오는 중';

  @override
  String get semanticErrorMessage => '오류';

  @override
  String get semanticPremiumActive => '프리미엄 사용 중';

  @override
  String semanticPageIndicator(int current, int total) {
    return '전체 $total페이지 중 $current페이지';
  }

  @override
  String semanticButtonLoading(String action) {
    return '$action 진행 중';
  }

  @override
  String get themeModeTitle => '테마';

  @override
  String get themeModeSystem => '시스템 테마 사용';

  @override
  String get themeModeLight => '라이트';

  @override
  String get themeModeDark => '다크';

  @override
  String get localeTitle => '언어';

  @override
  String get localeSystem => '시스템 언어 사용';

  @override
  String get localeEnglish => 'English';

  @override
  String get localeKorean => '한국어';

  @override
  String get themeUpdatedSnackbar => '테마를 변경했어요';

  @override
  String get localeUpdatedSnackbar => '언어를 변경했어요';

  @override
  String get preferenceSaveFailedSnackbar => '이번 실행에서는 설정이 변경되었지만 저장하지 못했어요.';

  @override
  String get onboardingTitle => '런치킷에 오신 것을 환영해요';

  @override
  String get onboardingPageOneTitle => '유용한 기능부터 시작하세요';

  @override
  String get onboardingPageOneBody =>
      '집중도 높은 스타터가 초기 설정을 줄여 사용자가 필요한 기능을 바로 만들 수 있게 해요.';

  @override
  String get onboardingPageTwoTitle => '프로덕션 연결 지점을 준비했어요';

  @override
  String get onboardingPageTwoBody =>
      '분석, 결제, 광고, 오류 보고 기능을 교체할 수 있고 계정 없이도 안전하게 개발할 수 있어요.';

  @override
  String get onboardingPageThreeTitle => '내 앱에 맞게 바꾸세요';

  @override
  String get onboardingPageThreeBody =>
      '지금 테마와 언어를 선택하세요. 나중에 설정에서 언제든 바꿀 수 있어요.';

  @override
  String get onboardingBack => '뒤로';

  @override
  String get onboardingNext => '다음';

  @override
  String get onboardingSkip => '설정 건너뛰기';

  @override
  String get onboardingFinish => '시작하기';

  @override
  String get onboardingCompletedSnackbar => '설정을 완료했어요';

  @override
  String onboardingProgressLabel(int current, int total) {
    return '온보딩 전체 $total페이지 중 $current페이지';
  }

  @override
  String get premiumTitle => '프리미엄';

  @override
  String get premiumHeadline => '더 조용한 작업 공간';

  @override
  String get premiumDescription => '한 번 구매하면 광고 없이 사용할 수 있어요.';

  @override
  String get premiumFeatureAdFree => '모든 광고 제거';

  @override
  String get premiumFeatureSupport => '지속적인 개발 지원';

  @override
  String get premiumOneTimePurchase => '일회성 구매';

  @override
  String premiumPrice(String price) {
    return '$price 일회성 구매';
  }

  @override
  String get premiumBuy => '프리미엄 구매';

  @override
  String premiumBuyForPrice(String price) {
    return '$price에 구매';
  }

  @override
  String get premiumRestore => '구매 복원';

  @override
  String get premiumLoading => '구매 옵션을 불러오는 중';

  @override
  String get premiumStoreUnavailableTitle => '구매를 이용할 수 없어요';

  @override
  String get premiumStoreUnavailableBody =>
      '지금은 스토어에 연결할 수 없어요. 나중에 다시 시도해 주세요.';

  @override
  String get premiumProductUnavailableTitle => '프리미엄이 설정되지 않았어요';

  @override
  String get premiumProductUnavailableBody => '이 빌드에는 구매 가능한 프리미엄 상품이 없어요.';

  @override
  String get premiumActiveTitle => '프리미엄 사용 중';

  @override
  String get premiumActiveBody => '앱을 지원해 주셔서 감사해요. 광고가 꺼졌어요.';

  @override
  String get premiumPendingTitle => '구매 처리 중';

  @override
  String get premiumPendingBody => '스토어에서 구매를 처리하고 있어요.';

  @override
  String get premiumPurchaseCancelled => '구매를 취소했어요';

  @override
  String get premiumPurchaseFailed => '구매를 완료하지 못했어요.';

  @override
  String get premiumPurchaseSucceeded => '프리미엄을 잠금 해제했어요';

  @override
  String get premiumRestoreSucceeded => '구매를 복원했어요';

  @override
  String get premiumRestoreCompleted => '복원 요청을 완료했어요. 복원 가능한 구매는 자동으로 반영돼요.';

  @override
  String get premiumStatusFree => '무료';

  @override
  String get premiumStatusActive => '프리미엄';

  @override
  String get premiumStatusPending => '처리 중';

  @override
  String get adBannerSemanticLabel => '광고';

  @override
  String get adBannerLoading => '광고를 불러오는 중';

  @override
  String get adBannerUnavailable => '광고를 이용할 수 없음';

  @override
  String get adInterstitialNotReady => '전면 광고가 아직 준비되지 않았어요.';

  @override
  String get adRewardedNotReady => '보상형 광고가 아직 준비되지 않았어요.';

  @override
  String get adShowSucceeded => '광고를 표시했어요';

  @override
  String get adShowFailed => '광고를 표시하지 못했어요.';

  @override
  String get adDisabled => '광고가 비활성화되어 있어요.';

  @override
  String get adRemovedForPremium => '프리미엄으로 광고 제거됨';

  @override
  String get settingsTitle => '설정';

  @override
  String get settingsAppearanceSection => '화면';

  @override
  String get settingsThemeTitle => '테마';

  @override
  String get settingsLanguageTitle => '언어';

  @override
  String get settingsPremiumSection => '프리미엄';

  @override
  String get settingsPremiumTitle => '프리미엄 상태';

  @override
  String get settingsPremiumFreeBody => '한 번 업그레이드하면 광고가 제거돼요.';

  @override
  String get settingsPremiumActiveBody => '프리미엄이 활성화되어 광고가 꺼졌어요.';

  @override
  String get settingsViewPremium => '프리미엄 보기';

  @override
  String get settingsRestorePurchases => '구매 복원';

  @override
  String get settingsLegalSection => '법적 정보';

  @override
  String get settingsPrivacyPolicy => '개인정보 처리방침';

  @override
  String get settingsTermsOfService => '이용약관';

  @override
  String get settingsLicenses => '오픈 소스 라이선스';

  @override
  String get settingsSupportSection => '지원';

  @override
  String get settingsContactSupport => '지원팀에 문의';

  @override
  String get settingsRateApp => '앱 평가하기';

  @override
  String get settingsAboutSection => '앱 정보';

  @override
  String settingsVersionAndBuild(String version, String buildNumber) {
    return '버전 $version ($buildNumber)';
  }

  @override
  String get settingsDevelopmentSection => '개발';

  @override
  String get settingsDebugMenu => '디버그 메뉴';

  @override
  String get settingsLinkUnavailable => '이 이동 대상이 설정되지 않았어요.';

  @override
  String get settingsLinkOpenFailed => '이동 대상을 열지 못했어요.';

  @override
  String get settingsContactUnavailable => '지원 이메일이 설정되지 않았어요.';

  @override
  String get settingsStoreTargetUnavailable => '이 플랫폼의 스토어 페이지가 설정되지 않았어요.';

  @override
  String get privacyPolicyTitle => '개인정보 처리방침';

  @override
  String get privacyPolicyBody => '게시된 개인정보 처리방침에서 이 앱의 데이터 처리 방식을 확인하세요.';

  @override
  String get privacyPolicyOpen => '개인정보 처리방침 열기';

  @override
  String get termsOfServiceTitle => '이용약관';

  @override
  String get termsOfServiceBody => '이 앱을 사용할 때 적용되는 약관을 확인하세요.';

  @override
  String get termsOfServiceOpen => '이용약관 열기';

  @override
  String get licensesTitle => '오픈 소스 라이선스';

  @override
  String licensesApplicationVersion(String version, String buildNumber) {
    return '버전 $version ($buildNumber)';
  }

  @override
  String get homeTitle => '워크벤치';

  @override
  String get homeWelcomeTitle => '만들 준비가 됐어요';

  @override
  String get homeWelcomeBody =>
      '이 제거 가능한 예제는 스타터의 상태, 저장, 분석, 프리미엄, 광고 연결 방식을 보여 줘요.';

  @override
  String get homeTrackerTitle => '완료 추적기';

  @override
  String get homeTrackerBody => '예제 작업을 완료해 프로덕션 흐름을 확인해 보세요.';

  @override
  String homeCompletionCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count개의 작업 완료',
    );
    return '$_temp0';
  }

  @override
  String get homeCompleteAction => '작업 완료';

  @override
  String get homeCompletingAction => '작업을 완료하는 중';

  @override
  String homeCompletionSemanticLabel(int count) {
    return '예제 작업 완료. 현재 완료 횟수: $count';
  }

  @override
  String get homePremiumBadge => '프리미엄 사용 중';

  @override
  String get homeFreeBadge => '무료 플랜';

  @override
  String get homeActionCompletedSnackbar => '작업을 완료했어요';

  @override
  String get homeActionSaveFailedSnackbar => '이번 실행에서는 작업을 완료했지만 저장하지 못했어요.';

  @override
  String get homeOpenSettingsSemanticLabel => '앱 설정 열기';

  @override
  String get debugTitle => '디버그 메뉴';

  @override
  String get debugBuildSection => '빌드 정보';

  @override
  String debugEnvironmentValue(String environment) {
    return '환경: $environment';
  }

  @override
  String debugVersionValue(String version, String buildNumber) {
    return '버전 $version ($buildNumber)';
  }

  @override
  String get debugFirebaseStatus => 'Firebase';

  @override
  String get debugTestAdsStatus => '테스트 광고';

  @override
  String debugIntegrationStatus(String integration, String status) {
    return '$integration: $status';
  }

  @override
  String get debugPremiumSection => '프리미엄 오버라이드';

  @override
  String get debugPremiumUseActual => '실제 권한 사용';

  @override
  String get debugPremiumForceOn => '프리미엄 강제 사용';

  @override
  String get debugPremiumForceOff => '프리미엄 강제 해제';

  @override
  String get debugPremiumOverrideCleared => '프리미엄 오버라이드를 해제했어요';

  @override
  String get debugPremiumForcedOn => '프리미엄을 강제로 켰어요';

  @override
  String get debugPremiumForcedOff => '프리미엄을 강제로 껐어요';

  @override
  String get debugDataSection => '로컬 데이터';

  @override
  String get debugResetOnboarding => '온보딩 초기화';

  @override
  String get debugResetStorage => '모든 앱 데이터 초기화';

  @override
  String get debugResetOnboardingTitle => '온보딩을 초기화할까요?';

  @override
  String get debugResetOnboardingMessage => '라우팅이 새로고침되면 온보딩이 다시 표시돼요.';

  @override
  String get debugResetStorageTitle => '모든 앱 데이터를 초기화할까요?';

  @override
  String get debugResetStorageMessage => '이 기기의 모든 런치킷 설정이 삭제되며 되돌릴 수 없어요.';

  @override
  String get debugOnboardingResetSnackbar => '온보딩을 초기화했어요';

  @override
  String get debugStorageResetSnackbar => '앱 데이터를 초기화했어요';

  @override
  String get debugAdsSection => '광고';

  @override
  String get debugPreloadInterstitial => '전면 광고 미리 불러오기';

  @override
  String get debugShowInterstitial => '전면 광고 표시';

  @override
  String get debugPreloadRewarded => '보상형 광고 미리 불러오기';

  @override
  String get debugShowRewarded => '보상형 광고 표시';

  @override
  String get debugAdPreloadRequested => '광고 미리 불러오기를 요청했어요';

  @override
  String debugAdResult(String result) {
    return '광고 결과: $result';
  }

  @override
  String get debugDiagnosticsSection => '진단';

  @override
  String get debugSendAnalyticsTest => '분석 테스트 전송';

  @override
  String get debugRecordNonfatal => '치명적이지 않은 오류 기록';

  @override
  String get debugTriggerCrash => '테스트 비정상 종료 실행';

  @override
  String get debugAnalyticsSentSnackbar => '분석 테스트 이벤트를 전송했어요';

  @override
  String get debugNonfatalRecordedSnackbar => '치명적이지 않은 테스트 오류를 기록했어요';

  @override
  String get debugCrashTitle => '테스트 비정상 종료를 실행할까요?';

  @override
  String get debugCrashMessage => '앱이 즉시 종료돼요. 오류 보고를 검증할 때만 사용하세요.';

  @override
  String get debugCrashConfirm => '비정상 종료 실행';

  @override
  String get debugActionFailedSnackbar => '디버그 작업에 실패했어요.';

  @override
  String get pageNotFoundTitle => '페이지를 찾을 수 없어요';

  @override
  String get pageNotFoundBody => '요청한 페이지가 존재하지 않아요.';

  @override
  String get pageNotFoundGoHome => '워크벤치로 이동';
}
