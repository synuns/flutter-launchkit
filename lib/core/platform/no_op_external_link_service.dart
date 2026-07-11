import 'package:launchkit/core/platform/external_link_service.dart';

final class NoOpExternalLinkService implements ExternalLinkService {
  const NoOpExternalLinkService();

  @override
  Future<bool> open(Uri uri) async => false;
}
