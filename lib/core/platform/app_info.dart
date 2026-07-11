import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

final class AppInfo {
  const AppInfo({
    required this.appName,
    required this.packageName,
    required this.version,
    required this.buildNumber,
  });

  final String appName;
  final String packageName;
  final String version;
  final String buildNumber;

  @override
  bool operator ==(Object other) {
    return other is AppInfo &&
        other.appName == appName &&
        other.packageName == packageName &&
        other.version == version &&
        other.buildNumber == buildNumber;
  }

  @override
  int get hashCode => Object.hash(appName, packageName, version, buildNumber);
}

abstract interface class AppInfoLoader {
  Future<AppInfo> load();
}

typedef PlatformPackageInfoLoader = Future<PackageInfo> Function();

final class PackageInfoAppInfoLoader implements AppInfoLoader {
  PackageInfoAppInfoLoader({PlatformPackageInfoLoader? loadPackageInfo})
    : _loadPackageInfo = loadPackageInfo ?? PackageInfo.fromPlatform;

  final PlatformPackageInfoLoader _loadPackageInfo;

  @override
  Future<AppInfo> load() async {
    final packageInfo = await _loadPackageInfo();
    return AppInfo(
      appName: packageInfo.appName,
      packageName: packageInfo.packageName,
      version: packageInfo.version,
      buildNumber: packageInfo.buildNumber,
    );
  }
}

final Provider<AppInfoLoader> appInfoLoaderProvider = Provider<AppInfoLoader>(
  (Ref ref) => PackageInfoAppInfoLoader(),
);

final FutureProvider<AppInfo> appInfoProvider = FutureProvider<AppInfo>(
  (Ref ref) => ref.watch(appInfoLoaderProvider).load(),
);
