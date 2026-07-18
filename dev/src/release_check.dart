import 'dart:convert';
import 'dart:io';

const String _templateProjectName =
    'launch'
    'kit';
const String _templateApplicationId =
    'com.example.'
    'launch'
    'kit';
const String _harnessManifestPath =
    '.launch'
    'kit.json';

enum ReleaseCheckSeverity { blocker, manual }

final class ReleaseCheckIssue {
  const ReleaseCheckIssue({
    required this.code,
    required this.message,
    required this.severity,
  });

  final String code;
  final String message;
  final ReleaseCheckSeverity severity;
}

final class ReleaseCheckReport {
  ReleaseCheckReport(List<ReleaseCheckIssue> issues)
    : issues = List<ReleaseCheckIssue>.unmodifiable(issues);

  final List<ReleaseCheckIssue> issues;

  List<ReleaseCheckIssue> get blockers => issues
      .where((issue) => issue.severity == ReleaseCheckSeverity.blocker)
      .toList(growable: false);

  List<ReleaseCheckIssue> get manualChecks => issues
      .where((issue) => issue.severity == ReleaseCheckSeverity.manual)
      .toList(growable: false);

  bool get isReady => blockers.isEmpty;
}

final class ReleaseChecker {
  ReleaseChecker({required Directory root}) : root = root.absolute;

  final Directory root;

  ReleaseCheckReport run() {
    final issues = <ReleaseCheckIssue>[];
    final pubspec = _read('pubspec.yaml');
    final manifest = _readManifest(issues);
    final projectName = _yamlScalar(pubspec, 'name');
    final version = _yamlScalar(pubspec, 'version');

    final identityFiles = <String>[
      pubspec,
      _read('android/app/build.gradle.kts'),
      ..._existingIosConfigs().map((path) => _read(path)),
    ].join('\n');
    if (projectName == _templateProjectName ||
        identityFiles.contains(_templateApplicationId)) {
      issues.add(
        const ReleaseCheckIssue(
          code: 'template_identity',
          message: 'Replace LaunchKit package and application identifiers.',
          severity: ReleaseCheckSeverity.blocker,
        ),
      );
    }
    if (version == null || version == '1.0.0+1') {
      issues.add(
        const ReleaseCheckIssue(
          code: 'default_version',
          message: 'Set intentional store version and build number.',
          severity: ReleaseCheckSeverity.blocker,
        ),
      );
    }

    final androidGradle = _read('android/app/build.gradle.kts');
    if (androidGradle.contains('signingConfigs.getByName("debug")') ||
        androidGradle.contains("signingConfigs.getByName('debug')")) {
      issues.add(
        const ReleaseCheckIssue(
          code: 'android_debug_signing',
          message:
              'Replace Android release debug signing with protected release signing.',
          severity: ReleaseCheckSeverity.blocker,
        ),
      );
    }

    final integrations = manifest?['integrations'];
    final integrationMap = integrations is Map<String, Object?>
        ? integrations
        : const <String, Object?>{};
    if (integrationMap['admob'] == true &&
        _allNativeConfigText().contains('ca-app-pub-0000000000000000')) {
      issues.add(
        const ReleaseCheckIssue(
          code: 'admob_placeholder',
          message: 'Replace production AdMob application identifiers.',
          severity: ReleaseCheckSeverity.blocker,
        ),
      );
    }

    issues.add(
      const ReleaseCheckIssue(
        code: 'store_metadata',
        message:
            'Confirm privacy/terms URLs, support contact, screenshots, and store disclosures.',
        severity: ReleaseCheckSeverity.manual,
      ),
    );
    if (_platforms(manifest).contains('ios')) {
      issues.add(
        const ReleaseCheckIssue(
          code: 'apple_signing',
          message:
              'Confirm Apple team, provisioning, capabilities, and archive signing.',
          severity: ReleaseCheckSeverity.manual,
        ),
      );
    }
    if (integrationMap['firebase'] == true) {
      issues.add(
        const ReleaseCheckIssue(
          code: 'firebase_console',
          message:
              'Confirm production Firebase apps, native config, and data collection settings.',
          severity: ReleaseCheckSeverity.manual,
        ),
      );
    }
    if (integrationMap['admob'] == true) {
      issues.add(
        const ReleaseCheckIssue(
          code: 'ad_consent',
          message:
              'Verify consent flow, ATT decision, data-safety labels, and test-device behavior.',
          severity: ReleaseCheckSeverity.manual,
        ),
      );
    }
    if (integrationMap['billing'] == true) {
      issues.addAll(const <ReleaseCheckIssue>[
        ReleaseCheckIssue(
          code: 'store_billing',
          message:
              'Verify product availability and purchase/restore flows in both store sandboxes.',
          severity: ReleaseCheckSeverity.manual,
        ),
        ReleaseCheckIssue(
          code: 'server_entitlement',
          message:
              'Decide whether premium value requires server-side receipt verification.',
          severity: ReleaseCheckSeverity.manual,
        ),
      ]);
    }
    return ReleaseCheckReport(issues);
  }

  Map<String, Object?>? _readManifest(List<ReleaseCheckIssue> issues) {
    final file = File(_path(_harnessManifestPath));
    if (!file.existsSync()) {
      issues.add(
        const ReleaseCheckIssue(
          code: 'harness_manifest_missing',
          message:
              'Restore $_harnessManifestPath so automated checks know selected platforms and integrations.',
          severity: ReleaseCheckSeverity.blocker,
        ),
      );
      return null;
    }
    try {
      return jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
    } on Object catch (error) {
      issues.add(
        ReleaseCheckIssue(
          code: 'harness_manifest_invalid',
          message: 'Repair $_harnessManifestPath: $error',
          severity: ReleaseCheckSeverity.blocker,
        ),
      );
      return null;
    }
  }

  Set<String> _platforms(Map<String, Object?>? manifest) {
    final values = manifest?['platforms'];
    if (values is! List<Object?>) {
      return const <String>{};
    }
    return values.whereType<String>().toSet();
  }

  Iterable<String> _existingIosConfigs() sync* {
    final directory = Directory(_path('ios/Flutter'));
    if (!directory.existsSync()) {
      return;
    }
    for (final file in directory.listSync().whereType<File>()) {
      if (file.path.endsWith('.xcconfig')) {
        yield _relative(file.path);
      }
    }
  }

  String _allNativeConfigText() {
    final paths = <String>[
      'android/app/build.gradle.kts',
      ..._existingIosConfigs(),
    ];
    return paths.map(_read).join('\n');
  }

  String? _yamlScalar(String contents, String key) {
    final match = RegExp(
      '^${RegExp.escape(key)}:\\s*["\']?([^"\'\\r\\n]+)',
      multiLine: true,
    ).firstMatch(contents);
    return match?.group(1)?.trim();
  }

  String _read(String relativePath) {
    final file = File(_path(relativePath));
    return file.existsSync() ? file.readAsStringSync() : '';
  }

  String _path(String relativePath) =>
      '${root.path}${Platform.pathSeparator}${relativePath.replaceAll('/', Platform.pathSeparator)}';

  String _relative(String path) => path
      .substring(root.path.length + 1)
      .replaceAll(Platform.pathSeparator, '/');
}
