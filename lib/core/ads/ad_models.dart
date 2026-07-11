enum AdShowResult { shown, notReady, disabled, failed }

enum AdFormat { banner, interstitial, rewarded }

enum BannerAdState { loading, loaded, failed }

typedef RewardEarnedCallback = void Function(AdReward reward);

final class AdReward {
  const AdReward({required this.type, required this.amount});

  final String type;
  final num amount;

  @override
  bool operator ==(Object other) {
    return other is AdReward && other.type == type && other.amount == amount;
  }

  @override
  int get hashCode => Object.hash(type, amount);

  @override
  String toString() => 'AdReward(type: $type, amount: $amount)';
}
