import 'package:flutter/widgets.dart';
import 'package:launchkit/core/ads/ad_models.dart';
import 'package:launchkit/core/ads/ad_service.dart';
import 'package:launchkit/core/analytics/analytics_events.dart';
import 'package:launchkit/core/analytics/analytics_service.dart';

final class FakeBannerAdHandle extends ChangeNotifier
    implements BannerAdHandle {
  FakeBannerAdHandle({
    BannerAdState initialState = BannerAdState.loading,
    this.height = 50,
    Widget? child,
  }) : _value = initialState,
       _child = child ?? const SizedBox();

  BannerAdState _value;
  final Widget _child;
  bool _isDisposed = false;

  @override
  final double height;

  bool get isDisposed => _isDisposed;

  @override
  BannerAdState get value => _value;

  void setState(BannerAdState state) {
    if (_isDisposed || state == _value) {
      return;
    }
    _value = state;
    notifyListeners();
  }

  @override
  Widget buildAdWidget() => _child;

  @override
  Future<void> close() {
    if (!_isDisposed) {
      _isDisposed = true;
      super.dispose();
    }
    return Future<void>.value();
  }
}

final class FakeAdService implements AdService {
  FakeAdService({
    bool enabled = true,
    this.analytics,
    this.reward = const AdReward(type: 'fake', amount: 1),
  }) : _configuredEnabled = enabled;

  final bool _configuredEnabled;
  final AnalyticsService? analytics;
  final AdReward reward;
  final List<FakeBannerAdHandle> _banners = <FakeBannerAdHandle>[];

  bool _disposed = false;
  bool _interstitialReady = false;
  bool _rewardedReady = false;
  int _queuedInterstitialLoadFailures = 0;
  int _queuedInterstitialShowFailures = 0;
  int _queuedRewardedLoadFailures = 0;
  int _queuedRewardedShowFailures = 0;

  int initializationCount = 0;
  int interstitialLoadCount = 0;
  int interstitialLoadFailureCount = 0;
  int interstitialShowCount = 0;
  int interstitialShowFailureCount = 0;
  int rewardedLoadCount = 0;
  int rewardedLoadFailureCount = 0;
  int rewardedShowCount = 0;
  int rewardedShowFailureCount = 0;
  int disposalCount = 0;

  @override
  bool get isEnabled => _configuredEnabled && !_disposed;

  @override
  bool get isInterstitialReady => isEnabled && _interstitialReady;

  @override
  bool get isRewardedReady => isEnabled && _rewardedReady;

  void queueInterstitialLoadFailure() {
    _queuedInterstitialLoadFailures += 1;
  }

  void queueInterstitialShowFailure() {
    _queuedInterstitialShowFailures += 1;
  }

  void queueRewardedLoadFailure() {
    _queuedRewardedLoadFailures += 1;
  }

  void queueRewardedShowFailure() {
    _queuedRewardedShowFailures += 1;
  }

  @override
  Future<void> initialize() async {
    if (isEnabled) {
      initializationCount += 1;
    }
  }

  @override
  FakeBannerAdHandle createBannerHandle({required String placement}) {
    final handle = FakeBannerAdHandle();
    if (!isEnabled) {
      handle.setState(BannerAdState.failed);
    }
    _banners.add(handle);
    return handle;
  }

  @override
  Future<void> preloadInterstitial() async {
    if (!isEnabled) {
      return;
    }
    interstitialLoadCount += 1;
    _interstitialReady = false;
    if (_queuedInterstitialLoadFailures > 0) {
      _queuedInterstitialLoadFailures -= 1;
      interstitialLoadFailureCount += 1;
      return;
    }
    _interstitialReady = true;
  }

  @override
  Future<AdShowResult> showInterstitial({required String placement}) async {
    if (!isEnabled) {
      return AdShowResult.disabled;
    }
    if (!_interstitialReady) {
      return AdShowResult.notReady;
    }
    _interstitialReady = false;
    if (_queuedInterstitialShowFailures > 0) {
      _queuedInterstitialShowFailures -= 1;
      interstitialShowFailureCount += 1;
      return AdShowResult.failed;
    }
    interstitialShowCount += 1;
    await _logImpression(AdFormat.interstitial, placement);
    return AdShowResult.shown;
  }

  @override
  Future<void> preloadRewarded() async {
    if (!isEnabled) {
      return;
    }
    rewardedLoadCount += 1;
    _rewardedReady = false;
    if (_queuedRewardedLoadFailures > 0) {
      _queuedRewardedLoadFailures -= 1;
      rewardedLoadFailureCount += 1;
      return;
    }
    _rewardedReady = true;
  }

  @override
  Future<AdShowResult> showRewarded({
    required String placement,
    required RewardEarnedCallback onReward,
  }) async {
    if (!isEnabled) {
      return AdShowResult.disabled;
    }
    if (!_rewardedReady) {
      return AdShowResult.notReady;
    }
    _rewardedReady = false;
    if (_queuedRewardedShowFailures > 0) {
      _queuedRewardedShowFailures -= 1;
      rewardedShowFailureCount += 1;
      return AdShowResult.failed;
    }
    rewardedShowCount += 1;
    await _logImpression(AdFormat.rewarded, placement);
    try {
      onReward(reward);
    } on Object {
      // An app reward handler must not escape into an ad callback.
    }
    await _logReward(reward, placement);
    return AdShowResult.shown;
  }

  @override
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    disposalCount += 1;
    _interstitialReady = false;
    _rewardedReady = false;
    await Future.wait(_banners.map((banner) => banner.close()));
    _banners.clear();
  }

  Future<void> _logImpression(AdFormat format, String placement) async {
    await _logSafely(AnalyticsEvents.adImpression, <String, Object>{
      AnalyticsParameters.adFormat: format.name,
      AnalyticsParameters.placement: placement,
    });
  }

  Future<void> _logReward(AdReward earnedReward, String placement) async {
    await _logSafely(AnalyticsEvents.rewardedAdCompleted, <String, Object>{
      AnalyticsParameters.adFormat: AdFormat.rewarded.name,
      AnalyticsParameters.placement: placement,
      AnalyticsParameters.rewardType: earnedReward.type,
    });
  }

  Future<void> _logSafely(String name, Map<String, Object> parameters) async {
    try {
      await analytics?.logEvent(name, parameters: parameters);
    } on Object {
      // Analytics is optional and cannot break ad or feature flow.
    }
  }
}
