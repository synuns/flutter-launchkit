import 'package:launchkit/core/ads/ad_models.dart';
import 'package:launchkit/core/ads/ad_service.dart';

final class NoOpAdService implements AdService {
  const NoOpAdService();

  @override
  bool get isEnabled => false;

  @override
  bool get isInterstitialReady => false;

  @override
  bool get isRewardedReady => false;

  @override
  Future<void> initialize() async {}

  @override
  BannerAdHandle? createBannerHandle({required String placement}) => null;

  @override
  Future<void> preloadInterstitial() async {}

  @override
  Future<void> preloadRewarded() async {}

  @override
  Future<AdShowResult> showInterstitial({required String placement}) async {
    return AdShowResult.disabled;
  }

  @override
  Future<AdShowResult> showRewarded({
    required String placement,
    required RewardEarnedCallback onReward,
  }) async {
    return AdShowResult.disabled;
  }

  @override
  Future<void> dispose() async {}
}
