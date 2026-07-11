import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:launchkit/core/platform/app_info.dart';
import 'package:package_info_plus/package_info_plus.dart';

void main() {
  test('AppInfo is an immutable value object', () {
    const first = AppInfo(
      appName: 'LaunchKit',
      packageName: 'com.example.launchkit',
      version: '1.2.3',
      buildNumber: '45',
    );
    const same = AppInfo(
      appName: 'LaunchKit',
      packageName: 'com.example.launchkit',
      version: '1.2.3',
      buildNumber: '45',
    );

    expect(first, same);
    expect(first.hashCode, same.hashCode);
  });

  test('PackageInfoAppInfoLoader maps all platform package fields', () async {
    final loader = PackageInfoAppInfoLoader(
      loadPackageInfo: () async => PackageInfo(
        appName: 'LaunchKit Test',
        packageName: 'com.example.launchkit.test',
        version: '9.8.7',
        buildNumber: '654',
      ),
    );

    final info = await loader.load();

    expect(
      info,
      const AppInfo(
        appName: 'LaunchKit Test',
        packageName: 'com.example.launchkit.test',
        version: '9.8.7',
        buildNumber: '654',
      ),
    );
  });

  test('appInfoProvider resolves through the configured loader', () async {
    const expected = AppInfo(
      appName: 'Provider Test',
      packageName: 'com.example.provider',
      version: '3.2.1',
      buildNumber: '7',
    );
    final container = ProviderContainer(
      overrides: [
        appInfoLoaderProvider.overrideWithValue(_FakeAppInfoLoader(expected)),
      ],
    );
    addTearDown(container.dispose);

    expect(await container.read(appInfoProvider.future), expected);
  });
}

final class _FakeAppInfoLoader implements AppInfoLoader {
  const _FakeAppInfoLoader(this.info);

  final AppInfo info;

  @override
  Future<AppInfo> load() async => info;
}
