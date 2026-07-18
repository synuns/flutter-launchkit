import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../dev/src/release_check.dart';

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

void main() {
  late Directory sandbox;

  setUp(() {
    sandbox = Directory.systemTemp.createTempSync(
      'launchkit_release_check_test_',
    );
  });

  tearDown(() {
    if (sandbox.existsSync()) {
      sandbox.deleteSync(recursive: true);
    }
  });

  test(
    'reports template identity, default version, and debug signing blockers',
    () {
      _writeFixture(
        sandbox,
        projectName: _templateProjectName,
        version: '1.0.0+1',
        androidGradle:
            '''
applicationId = "$_templateApplicationId"
signingConfig = signingConfigs.getByName("debug")
''',
      );

      final report = ReleaseChecker(root: sandbox).run();

      expect(
        report.blockers.map((issue) => issue.code),
        containsAll(<String>[
          'template_identity',
          'default_version',
          'android_debug_signing',
        ]),
      );
      expect(report.isReady, isFalse);
    },
  );

  test(
    'uses harness manifest to surface integration-specific manual gates',
    () {
      _writeFixture(
        sandbox,
        projectName: 'sample_utility',
        version: '1.2.0+12',
        androidGradle: 'applicationId = "com.acme.sampleutility"\n',
        firebase: true,
        admob: true,
        billing: true,
      );

      final report = ReleaseChecker(root: sandbox).run();

      expect(report.blockers, isEmpty);
      expect(
        report.manualChecks.map((issue) => issue.code),
        containsAll(<String>[
          'firebase_console',
          'ad_consent',
          'store_billing',
          'server_entitlement',
          'store_metadata',
        ]),
      );
      expect(report.isReady, isTrue);
    },
  );

  test('missing harness manifest is a blocker', () {
    File('${sandbox.path}/pubspec.yaml')
      ..parent.createSync(recursive: true)
      ..writeAsStringSync('name: sample_utility\nversion: 1.2.0+12\n');

    final report = ReleaseChecker(root: sandbox).run();

    expect(
      report.blockers.map((issue) => issue.code),
      contains('harness_manifest_missing'),
    );
  });
}

void _writeFixture(
  Directory root, {
  required String projectName,
  required String version,
  required String androidGradle,
  bool firebase = false,
  bool admob = false,
  bool billing = false,
}) {
  File(
    '${root.path}/pubspec.yaml',
  ).writeAsStringSync('name: $projectName\nversion: $version\n');
  final manifest = File('${root.path}/$_harnessManifestPath');
  manifest.writeAsStringSync(
    const JsonEncoder.withIndent('  ').convert(<String, Object>{
      'schemaVersion': 1,
      'projectName': projectName,
      'flutterVersion': '3.44.4',
      'platforms': <String>['android'],
      'integrations': <String, bool>{
        'firebase': firebase,
        'admob': admob,
        'billing': billing,
        'localization': true,
      },
    }),
  );
  final gradle = File('${root.path}/android/app/build.gradle.kts');
  gradle.parent.createSync(recursive: true);
  gradle.writeAsStringSync(androidGradle);
}
