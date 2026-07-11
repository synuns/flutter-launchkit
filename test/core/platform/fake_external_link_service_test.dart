import 'package:flutter_test/flutter_test.dart';
import 'package:launchkit/core/platform/fake_external_link_service.dart';
import 'package:launchkit/core/platform/no_op_external_link_service.dart';
import 'package:launchkit/core/platform/url_launcher_external_link_service.dart';

void main() {
  final destination = Uri.parse('https://example.com/destination');

  group('FakeExternalLinkService', () {
    test('captures opened URIs and returns the configured result', () async {
      final service = FakeExternalLinkService(defaultResult: false);

      final result = await service.open(destination);

      expect(result, isFalse);
      expect(service.openedUris, <Uri>[destination]);
    });

    test('uses a configured result for a specific URI', () async {
      final other = Uri.parse('https://example.com/other');
      final service = FakeExternalLinkService(
        defaultResult: false,
        results: <Uri, bool>{destination: true},
      );

      expect(await service.open(destination), isTrue);
      expect(await service.open(other), isFalse);
      expect(service.openedUris, <Uri>[destination, other]);
    });

    test('can simulate an unexpected callback exception', () async {
      final service = FakeExternalLinkService(error: StateError('failed'));

      expect(service.open(destination), throwsStateError);
      expect(service.openedUris, <Uri>[destination]);
    });
  });

  test(
    'NoOpExternalLinkService reports that it did not open the URI',
    () async {
      const service = NoOpExternalLinkService();

      expect(await service.open(destination), isFalse);
    },
  );

  group('UrlLauncherExternalLinkService', () {
    test('forwards the URI and returns the launcher result', () async {
      Uri? launchedUri;
      final service = UrlLauncherExternalLinkService(
        launcher: (Uri uri) async {
          launchedUri = uri;
          return true;
        },
      );

      expect(await service.open(destination), isTrue);
      expect(launchedUri, destination);
    });

    test('returns false when the launcher reports failure', () async {
      final service = UrlLauncherExternalLinkService(
        launcher: (Uri uri) async => false,
      );

      expect(await service.open(destination), isFalse);
    });

    test('returns false when the launcher throws', () async {
      final service = UrlLauncherExternalLinkService(
        launcher: (Uri uri) async => throw StateError('plugin failure'),
      );

      expect(await service.open(destination), isFalse);
    });
  });
}
