import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:launchkit/app/config/app_config.dart';
import 'package:launchkit/core/ads/ad_models.dart';
import 'package:launchkit/core/ads/ad_service.dart';
import 'package:launchkit/core/analytics/analytics_events.dart';
import 'package:launchkit/core/analytics/analytics_service.dart';

final class GoogleFullScreenCallbacks {
  const GoogleFullScreenCallbacks({
    required this.onShown,
    required this.onDismissed,
    required this.onFailedToShow,
    required this.onImpression,
  });

  final VoidCallback onShown;
  final VoidCallback onDismissed;
  final void Function(Object error) onFailedToShow;
  final VoidCallback onImpression;
}

abstract interface class GoogleInterstitialAdHandle {
  void setCallbacks(GoogleFullScreenCallbacks callbacks);

  Future<void> show();

  Future<void> dispose();
}

abstract interface class GoogleRewardedAdHandle {
  void setCallbacks(GoogleFullScreenCallbacks callbacks);

  Future<void> show({required RewardEarnedCallback onReward});

  Future<void> dispose();
}

abstract interface class GoogleMobileAdsBackend {
  Future<void> initialize();

  BannerAdHandle createBanner({
    required String adUnitId,
    required VoidCallback onImpression,
  });

  Future<GoogleInterstitialAdHandle> loadInterstitial({
    required String adUnitId,
  });

  Future<GoogleRewardedAdHandle> loadRewarded({required String adUnitId});
}

final class GoogleMobileAdsService implements AdService {
  GoogleMobileAdsService({
    required this.config,
    required this.analytics,
    GoogleMobileAdsBackend? backend,
    TargetPlatform? targetPlatform,
  }) : _backend = backend ?? _PluginGoogleMobileAdsBackend(),
       _targetPlatform = targetPlatform ?? defaultTargetPlatform;

  final AppConfig config;
  final AnalyticsService analytics;
  final GoogleMobileAdsBackend _backend;
  final TargetPlatform _targetPlatform;
  final Set<BannerAdHandle> _banners = Set<BannerAdHandle>.identity();
  final Map<GoogleInterstitialAdHandle, _PresentationState>
  _presentedInterstitials =
      Map<GoogleInterstitialAdHandle, _PresentationState>.identity();
  final Map<GoogleRewardedAdHandle, _PresentationState> _presentedRewarded =
      Map<GoogleRewardedAdHandle, _PresentationState>.identity();
  final Expando<Future<void>> _releaseFutures = Expando<Future<void>>(
    'released full-screen ad',
  );

  bool _initialized = false;
  bool _disposed = false;
  int _interstitialLoadGeneration = 0;
  int _rewardedLoadGeneration = 0;
  GoogleInterstitialAdHandle? _interstitial;
  GoogleRewardedAdHandle? _rewarded;

  @override
  bool get isEnabled {
    return config.adsEnabled &&
        !_disposed &&
        _isSupportedPlatform &&
        _hasConfiguredAdUnits;
  }

  bool get _isSupportedPlatform {
    return _targetPlatform == TargetPlatform.android ||
        _targetPlatform == TargetPlatform.iOS;
  }

  bool get _hasConfiguredAdUnits {
    return _bannerAdUnitId != null &&
        _interstitialAdUnitId != null &&
        _rewardedAdUnitId != null;
  }

  @override
  bool get isInterstitialReady => isEnabled && _interstitial != null;

  @override
  bool get isRewardedReady => isEnabled && _rewarded != null;

  @override
  Future<void> initialize() async {
    if (!isEnabled || _initialized) {
      return;
    }
    try {
      await _backend.initialize();
      if (isEnabled) {
        _initialized = true;
      }
    } on Object {
      _initialized = false;
      rethrow;
    }
  }

  @override
  BannerAdHandle? createBannerHandle({required String placement}) {
    final adUnitId = _bannerAdUnitId;
    if (!isEnabled || adUnitId == null) {
      return null;
    }
    try {
      return _trackBanner(
        _backend.createBanner(
          adUnitId: adUnitId,
          onImpression: () => _recordImpression(AdFormat.banner, placement),
        ),
      );
    } on Object {
      return _trackBanner(_FailedBannerAdHandle());
    }
  }

  BannerAdHandle _trackBanner(BannerAdHandle delegate) {
    late final _TrackedBannerAdHandle tracked;
    tracked = _TrackedBannerAdHandle(delegate, () {
      _banners.remove(tracked);
    });
    _banners.add(tracked);
    return tracked;
  }

  @override
  Future<void> preloadInterstitial() async {
    final generation = ++_interstitialLoadGeneration;
    final previous = _interstitial;
    _interstitial = null;
    if (previous != null) {
      await _disposeInterstitial(previous);
    }

    final adUnitId = _interstitialAdUnitId;
    if (!isEnabled || adUnitId == null) {
      return;
    }

    GoogleInterstitialAdHandle loaded;
    try {
      loaded = await _backend.loadInterstitial(adUnitId: adUnitId);
    } on Object {
      return;
    }

    if (!isEnabled || generation != _interstitialLoadGeneration) {
      await _disposeInterstitial(loaded);
      return;
    }
    _interstitial = loaded;
  }

  @override
  Future<AdShowResult> showInterstitial({required String placement}) async {
    if (!isEnabled) {
      return AdShowResult.disabled;
    }
    final ad = _interstitial;
    if (ad == null) {
      return AdShowResult.notReady;
    }
    _interstitial = null;
    final presentation = _PresentationState();
    _presentedInterstitials[ad] = presentation;

    var finalized = false;
    void finalize() {
      if (finalized) {
        return;
      }
      finalized = true;
      _presentedInterstitials.remove(ad);
      unawaited(_disposeInterstitial(ad));
    }

    try {
      ad.setCallbacks(
        GoogleFullScreenCallbacks(
          onShown: presentation.completeShown,
          onDismissed: () {
            presentation.completeFailedIfPending();
            finalize();
          },
          onFailedToShow: (Object _) {
            presentation.completeFailedIfPending();
            finalize();
          },
          onImpression: () =>
              _recordImpression(AdFormat.interstitial, placement),
        ),
      );
      await ad.show();
      return await presentation.result;
    } on Object {
      presentation.completeFailedIfPending();
      finalize();
      await _disposeInterstitial(ad);
      return AdShowResult.failed;
    }
  }

  @override
  Future<void> preloadRewarded() async {
    final generation = ++_rewardedLoadGeneration;
    final previous = _rewarded;
    _rewarded = null;
    if (previous != null) {
      await _disposeRewarded(previous);
    }

    final adUnitId = _rewardedAdUnitId;
    if (!isEnabled || adUnitId == null) {
      return;
    }

    GoogleRewardedAdHandle loaded;
    try {
      loaded = await _backend.loadRewarded(adUnitId: adUnitId);
    } on Object {
      return;
    }

    if (!isEnabled || generation != _rewardedLoadGeneration) {
      await _disposeRewarded(loaded);
      return;
    }
    _rewarded = loaded;
  }

  @override
  Future<AdShowResult> showRewarded({
    required String placement,
    required RewardEarnedCallback onReward,
  }) async {
    if (!isEnabled) {
      return AdShowResult.disabled;
    }
    final ad = _rewarded;
    if (ad == null) {
      return AdShowResult.notReady;
    }
    _rewarded = null;
    final presentation = _PresentationState();
    _presentedRewarded[ad] = presentation;

    var finalized = false;
    void finalize() {
      if (finalized) {
        return;
      }
      finalized = true;
      _presentedRewarded.remove(ad);
      unawaited(_disposeRewarded(ad));
    }

    try {
      ad.setCallbacks(
        GoogleFullScreenCallbacks(
          onShown: presentation.completeShown,
          onDismissed: () {
            presentation.completeFailedIfPending();
            finalize();
          },
          onFailedToShow: (Object _) {
            presentation.completeFailedIfPending();
            finalize();
          },
          onImpression: () => _recordImpression(AdFormat.rewarded, placement),
        ),
      );
      await ad.show(
        onReward: (AdReward reward) {
          try {
            onReward(reward);
          } on Object {
            // An app reward handler must not escape into the SDK callback.
          }
          _recordReward(reward, placement);
        },
      );
      return await presentation.result;
    } on Object {
      presentation.completeFailedIfPending();
      finalize();
      await _disposeRewarded(ad);
      return AdShowResult.failed;
    }
  }

  @override
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _interstitialLoadGeneration += 1;
    _rewardedLoadGeneration += 1;

    final presentedInterstitials = _presentedInterstitials.entries.toList(
      growable: false,
    );
    final presentedRewarded = _presentedRewarded.entries.toList(
      growable: false,
    );
    _presentedInterstitials.clear();
    _presentedRewarded.clear();

    final futures = <Future<void>>[];
    final interstitial = _interstitial;
    _interstitial = null;
    if (interstitial != null) {
      futures.add(_disposeInterstitial(interstitial));
    }
    final rewarded = _rewarded;
    _rewarded = null;
    if (rewarded != null) {
      futures.add(_disposeRewarded(rewarded));
    }
    for (final entry in presentedInterstitials) {
      entry.value.completeFailedIfPending();
      futures.add(_disposeInterstitial(entry.key));
    }
    for (final entry in presentedRewarded) {
      entry.value.completeFailedIfPending();
      futures.add(_disposeRewarded(entry.key));
    }
    final banners = _banners.toList(growable: false);
    _banners.clear();
    futures.addAll(banners.map((banner) => banner.close()));
    await Future.wait(futures);
  }

  Future<void> _disposeInterstitial(GoogleInterstitialAdHandle ad) {
    return _disposeOnce(ad, ad.dispose);
  }

  Future<void> _disposeRewarded(GoogleRewardedAdHandle ad) {
    return _disposeOnce(ad, ad.dispose);
  }

  Future<void> _disposeOnce(Object key, Future<void> Function() dispose) {
    final existing = _releaseFutures[key];
    if (existing != null) {
      return existing;
    }
    final completer = Completer<void>();
    _releaseFutures[key] = completer.future;
    unawaited(_completeDisposal(completer, dispose));
    return completer.future;
  }

  Future<void> _completeDisposal(
    Completer<void> completer,
    Future<void> Function() dispose,
  ) async {
    try {
      await dispose();
    } on Object {
      // SDK disposal is best effort and must not affect user flow.
    } finally {
      completer.complete();
    }
  }

  void _recordImpression(AdFormat format, String placement) {
    unawaited(
      _logSafely(AnalyticsEvents.adImpression, <String, Object>{
        AnalyticsParameters.adFormat: format.name,
        AnalyticsParameters.placement: placement,
      }),
    );
  }

  void _recordReward(AdReward reward, String placement) {
    unawaited(
      _logSafely(AnalyticsEvents.rewardedAdCompleted, <String, Object>{
        AnalyticsParameters.adFormat: AdFormat.rewarded.name,
        AnalyticsParameters.placement: placement,
        AnalyticsParameters.rewardType: reward.type,
      }),
    );
  }

  Future<void> _logSafely(String name, Map<String, Object> parameters) async {
    try {
      await analytics.logEvent(name, parameters: parameters);
    } on Object {
      // Analytics is optional and cannot break ad or feature flow.
    }
  }

  String? get _bannerAdUnitId {
    return switch (_targetPlatform) {
      TargetPlatform.android => config.androidBannerAdUnitId,
      TargetPlatform.iOS => config.iosBannerAdUnitId,
      _ => null,
    };
  }

  String? get _interstitialAdUnitId {
    return switch (_targetPlatform) {
      TargetPlatform.android => config.androidInterstitialAdUnitId,
      TargetPlatform.iOS => config.iosInterstitialAdUnitId,
      _ => null,
    };
  }

  String? get _rewardedAdUnitId {
    return switch (_targetPlatform) {
      TargetPlatform.android => config.androidRewardedAdUnitId,
      TargetPlatform.iOS => config.iosRewardedAdUnitId,
      _ => null,
    };
  }
}

final class _PresentationState {
  final Completer<AdShowResult> _result = Completer<AdShowResult>();

  Future<AdShowResult> get result => _result.future;

  void completeShown() {
    if (!_result.isCompleted) {
      _result.complete(AdShowResult.shown);
    }
  }

  void completeFailedIfPending() {
    if (!_result.isCompleted) {
      _result.complete(AdShowResult.failed);
    }
  }
}

final class _TrackedBannerAdHandle implements BannerAdHandle {
  _TrackedBannerAdHandle(this._delegate, this._onClosed);

  final BannerAdHandle _delegate;
  VoidCallback? _onClosed;
  Future<void>? _closeFuture;

  @override
  double get height => _delegate.height;

  @override
  BannerAdState get value => _delegate.value;

  @override
  void addListener(VoidCallback listener) {
    _delegate.addListener(listener);
  }

  @override
  void removeListener(VoidCallback listener) {
    _delegate.removeListener(listener);
  }

  @override
  Widget buildAdWidget() => _delegate.buildAdWidget();

  @override
  Future<void> close() {
    final existing = _closeFuture;
    if (existing != null) {
      return existing;
    }
    final completer = Completer<void>();
    _closeFuture = completer.future;
    final onClosed = _onClosed;
    _onClosed = null;
    onClosed?.call();
    unawaited(_closeDelegate(completer));
    return completer.future;
  }

  Future<void> _closeDelegate(Completer<void> completer) async {
    try {
      await _delegate.close();
    } on Object {
      // Banner cleanup is best effort and must not affect user flow.
    } finally {
      completer.complete();
    }
  }
}

final class _PluginGoogleMobileAdsBackend implements GoogleMobileAdsBackend {
  @override
  Future<void> initialize() async {
    await MobileAds.instance.initialize();
  }

  @override
  BannerAdHandle createBanner({
    required String adUnitId,
    required VoidCallback onImpression,
  }) {
    return _GoogleBannerAdHandle(
      adUnitId: adUnitId,
      onImpression: onImpression,
    );
  }

  @override
  Future<GoogleInterstitialAdHandle> loadInterstitial({
    required String adUnitId,
  }) async {
    final completer = Completer<GoogleInterstitialAdHandle>();
    try {
      await InterstitialAd.load(
        adUnitId: adUnitId,
        request: const AdRequest(),
        adLoadCallback: InterstitialAdLoadCallback(
          onAdLoaded: (InterstitialAd ad) {
            if (!completer.isCompleted) {
              completer.complete(_PluginInterstitialAdHandle(ad));
            } else {
              unawaited(ad.dispose());
            }
          },
          onAdFailedToLoad: (LoadAdError error) {
            if (!completer.isCompleted) {
              completer.completeError(error, StackTrace.current);
            }
          },
        ),
      );
    } on Object catch (error, stackTrace) {
      if (!completer.isCompleted) {
        completer.completeError(error, stackTrace);
      }
    }
    return completer.future;
  }

  @override
  Future<GoogleRewardedAdHandle> loadRewarded({
    required String adUnitId,
  }) async {
    final completer = Completer<GoogleRewardedAdHandle>();
    try {
      await RewardedAd.load(
        adUnitId: adUnitId,
        request: const AdRequest(),
        rewardedAdLoadCallback: RewardedAdLoadCallback(
          onAdLoaded: (RewardedAd ad) {
            if (!completer.isCompleted) {
              completer.complete(_PluginRewardedAdHandle(ad));
            } else {
              unawaited(ad.dispose());
            }
          },
          onAdFailedToLoad: (LoadAdError error) {
            if (!completer.isCompleted) {
              completer.completeError(error, StackTrace.current);
            }
          },
        ),
      );
    } on Object catch (error, stackTrace) {
      if (!completer.isCompleted) {
        completer.completeError(error, stackTrace);
      }
    }
    return completer.future;
  }
}

final class _PluginInterstitialAdHandle implements GoogleInterstitialAdHandle {
  _PluginInterstitialAdHandle(this._ad);

  final InterstitialAd _ad;

  @override
  void setCallbacks(GoogleFullScreenCallbacks callbacks) {
    _ad.fullScreenContentCallback = FullScreenContentCallback<InterstitialAd>(
      onAdShowedFullScreenContent: (InterstitialAd _) {
        callbacks.onShown();
      },
      onAdDismissedFullScreenContent: (InterstitialAd _) {
        callbacks.onDismissed();
      },
      onAdFailedToShowFullScreenContent: (InterstitialAd _, AdError error) {
        callbacks.onFailedToShow(error);
      },
      onAdImpression: (InterstitialAd _) {
        callbacks.onImpression();
      },
    );
  }

  @override
  Future<void> show() => _ad.show();

  @override
  Future<void> dispose() => _ad.dispose();
}

final class _PluginRewardedAdHandle implements GoogleRewardedAdHandle {
  _PluginRewardedAdHandle(this._ad);

  final RewardedAd _ad;

  @override
  void setCallbacks(GoogleFullScreenCallbacks callbacks) {
    _ad.fullScreenContentCallback = FullScreenContentCallback<RewardedAd>(
      onAdShowedFullScreenContent: (RewardedAd _) {
        callbacks.onShown();
      },
      onAdDismissedFullScreenContent: (RewardedAd _) {
        callbacks.onDismissed();
      },
      onAdFailedToShowFullScreenContent: (RewardedAd _, AdError error) {
        callbacks.onFailedToShow(error);
      },
      onAdImpression: (RewardedAd _) {
        callbacks.onImpression();
      },
    );
  }

  @override
  Future<void> show({required RewardEarnedCallback onReward}) {
    return _ad.show(
      onUserEarnedReward: (AdWithoutView _, RewardItem reward) {
        onReward(AdReward(type: reward.type, amount: reward.amount));
      },
    );
  }

  @override
  Future<void> dispose() => _ad.dispose();
}

final class _GoogleBannerAdHandle extends ChangeNotifier
    implements BannerAdHandle {
  _GoogleBannerAdHandle({
    required String adUnitId,
    required VoidCallback onImpression,
  }) : _size = AdSize.banner {
    _banner = BannerAd(
      size: _size,
      adUnitId: adUnitId,
      listener: BannerAdListener(
        onAdLoaded: (Ad _) {
          if (!_closed) {
            _setState(BannerAdState.loaded);
          }
        },
        onAdFailedToLoad: (Ad _, LoadAdError _) {
          _setState(BannerAdState.failed);
          unawaited(_releaseAd());
        },
        onAdImpression: (Ad _) {
          onImpression();
        },
      ),
      request: const AdRequest(),
    );
    unawaited(_load());
  }

  final AdSize _size;
  late final BannerAd _banner;
  BannerAdState _state = BannerAdState.loading;
  bool _closed = false;
  Future<void>? _releaseFuture;

  @override
  double get height => _size.height.toDouble();

  @override
  BannerAdState get value => _state;

  Future<void> _load() async {
    try {
      await _banner.load();
    } on Object {
      _setState(BannerAdState.failed);
      await _releaseAd();
    }
  }

  void _setState(BannerAdState state) {
    if (_closed || _state == state) {
      return;
    }
    _state = state;
    notifyListeners();
  }

  Future<void> _releaseAd() {
    return _releaseFuture ??= _disposeAdSafely();
  }

  Future<void> _disposeAdSafely() async {
    try {
      await _banner.dispose();
    } on Object {
      // Banner cleanup is best effort.
    }
  }

  @override
  Widget buildAdWidget() {
    return SizedBox(
      width: _size.width.toDouble(),
      height: height,
      child: AdWidget(ad: _banner),
    );
  }

  @override
  Future<void> close() {
    if (!_closed) {
      _closed = true;
      super.dispose();
    }
    return _releaseAd();
  }
}

final class _FailedBannerAdHandle extends ChangeNotifier
    implements BannerAdHandle {
  bool _closed = false;

  @override
  double get height => AdSize.banner.height.toDouble();

  @override
  BannerAdState get value => BannerAdState.failed;

  @override
  Widget buildAdWidget() => const SizedBox();

  @override
  Future<void> close() {
    if (!_closed) {
      _closed = true;
      super.dispose();
    }
    return Future<void>.value();
  }
}
