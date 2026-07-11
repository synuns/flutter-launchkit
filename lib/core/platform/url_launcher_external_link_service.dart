import 'package:launchkit/core/platform/external_link_service.dart';
import 'package:url_launcher/url_launcher.dart' as url_launcher;

typedef ExternalUrlLauncher = Future<bool> Function(Uri uri);

final class UrlLauncherExternalLinkService implements ExternalLinkService {
  UrlLauncherExternalLinkService({ExternalUrlLauncher? launcher})
    : _launcher = launcher ?? _launchUrl;

  final ExternalUrlLauncher _launcher;

  static Future<bool> _launchUrl(Uri uri) {
    return url_launcher.launchUrl(uri);
  }

  @override
  Future<bool> open(Uri uri) async {
    try {
      return await _launcher(uri);
    } on Object {
      return false;
    }
  }
}
