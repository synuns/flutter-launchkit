import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:launchkit/core/ads/ad_models.dart';

abstract interface class BannerAdHandle
    implements ValueListenable<BannerAdState> {
  double get height;

  Widget buildAdWidget();

  Future<void> close();
}

abstract interface class AdService {
  bool get isEnabled;

  Future<void> initialize();

  BannerAdHandle? createBannerHandle({required String placement});

  bool get isInterstitialReady;

  Future<void> preloadInterstitial();

  Future<AdShowResult> showInterstitial({required String placement});

  bool get isRewardedReady;

  Future<void> preloadRewarded();

  Future<AdShowResult> showRewarded({
    required String placement,
    required RewardEarnedCallback onReward,
  });

  Future<void> dispose();
}
