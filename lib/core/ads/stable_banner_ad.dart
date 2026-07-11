import 'package:flutter/widgets.dart';
import 'package:launchkit/core/ads/ad_models.dart';
import 'package:launchkit/core/ads/ad_service.dart';

final class StableBannerAd extends StatelessWidget {
  const StableBannerAd({
    required this.enabled,
    required this.isPremium,
    required this.handle,
    super.key,
  });

  static const Key slotKey = Key('stable_banner_ad_slot');

  final bool enabled;
  final bool isPremium;
  final BannerAdHandle? handle;

  @override
  Widget build(BuildContext context) {
    final banner = handle;
    if (!enabled || isPremium || banner == null) {
      return const SizedBox.shrink();
    }

    return ValueListenableBuilder<BannerAdState>(
      valueListenable: banner,
      builder: (BuildContext context, BannerAdState state, Widget? child) {
        return SizedBox(
          key: slotKey,
          width: double.infinity,
          height: banner.height,
          child: state == BannerAdState.loaded
              ? Center(child: banner.buildAdWidget())
              : null,
        );
      },
    );
  }
}
