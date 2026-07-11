import 'package:launchkit/core/platform/external_link_service.dart';

final class FakeExternalLinkService implements ExternalLinkService {
  FakeExternalLinkService({
    this.defaultResult = true,
    Map<Uri, bool> results = const <Uri, bool>{},
    this.error,
  }) : _results = Map<Uri, bool>.of(results);

  final bool defaultResult;
  final Object? error;
  final Map<Uri, bool> _results;
  final List<Uri> _openedUris = <Uri>[];

  List<Uri> get openedUris => List<Uri>.unmodifiable(_openedUris);

  @override
  Future<bool> open(Uri uri) async {
    _openedUris.add(uri);
    final configuredError = error;
    if (configuredError != null) {
      Error.throwWithStackTrace(configuredError, StackTrace.current);
    }
    return _results[uri] ?? defaultResult;
  }
}
