import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:launchkit/core/ads/ad_service.dart';
import 'package:launchkit/core/ads/no_op_ad_service.dart';

/// Safe until bootstrap replaces it with an initialized ad service.
final Provider<AdService> adServiceProvider = Provider<AdService>(
  (Ref ref) => const NoOpAdService(),
);
