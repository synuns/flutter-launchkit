import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:launchkit/core/platform/external_link_service.dart';
import 'package:launchkit/core/platform/url_launcher_external_link_service.dart';

final Provider<ExternalLinkService> externalLinkServiceProvider =
    Provider<ExternalLinkService>(
      (Ref ref) => UrlLauncherExternalLinkService(),
    );
