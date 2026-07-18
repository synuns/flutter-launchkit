import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('repository ignores credentials and signing material', () {
    final ignoredPatterns = File(
      '.gitignore',
    ).readAsLinesSync().map((line) => line.trim()).toSet();

    for (final pattern in <String>{
      'google-services.json',
      'GoogleService-Info.plist',
      'firebase_options.dart',
      '**/*.keystore',
      '**/*.jks',
      '**/*.p8',
      '**/*.p12',
      '**/*.pfx',
      '**/*.pkcs12',
      '**/*.pem',
      '**/*.key',
      '**/*.mobileprovision',
      '**/key.properties',
      '**/signing.properties',
      '**/keystore.properties',
      '**/*service-account*.json',
      '**/*service_account*.json',
      '**/*serviceAccount*.json',
      '**/*serviceaccount*.json',
      '**/*firebase-adminsdk*.json',
      '**/*credentials*.json',
      '**/.env',
      '**/.env.*',
    }) {
      expect(
        ignoredPatterns,
        contains(pattern),
        reason: '$pattern must stay out of source control',
      );
    }
  });

  test('CI actions are pinned to immutable full commit SHAs', () {
    final workflow = File('.github/workflows/ci.yml').readAsStringSync();
    for (final action in <String>{
      'actions/checkout',
      'subosito/flutter-action',
      if (Directory('android').existsSync()) 'actions/setup-java',
    }) {
      expect(
        RegExp(
          'uses:\\s+${RegExp.escape(action)}@[0-9a-f]{40}(?:\\s+#.*)?\$',
          multiLine: true,
        ).hasMatch(workflow),
        isTrue,
        reason: '$action must use a full commit SHA',
      );
    }
    expect(
      RegExp(r'uses:\s+[^\s@]+@(?:v\d|main|master)').hasMatch(workflow),
      isFalse,
      reason: 'mutable action refs must not execute in CI',
    );
  });

  test('Dependabot updates commit-pinned GitHub Actions', () {
    final dependabot = File('.github/dependabot.yml').readAsStringSync();
    expect(dependabot, contains('package-ecosystem: github-actions'));
    expect(dependabot, contains('directory: /'));
    expect(dependabot, contains('interval: weekly'));
  });

  test('repository text contains no private keys or live AdMob IDs', () {
    const privateKeyHeader =
        '-----BEGIN '
        'PRIVATE KEY-----';
    final files = Directory.current
        .listSync(recursive: true, followLinks: false)
        .whereType<File>()
        .where((file) {
          final path = file.path.replaceAll('\\', '/');
          return !<String>[
            '/.git/',
            '/.dart_tool/',
            '/build/',
            '/coverage/',
            '/ios/Pods/',
            '/ios/.symlinks/',
            '/android/.gradle/',
          ].any(path.contains);
        });
    final liveAdMobId = RegExp(r'ca-app-pub-([0-9]{16})[~/]([0-9]{10})');
    for (final file in files) {
      String contents;
      try {
        contents = file.readAsStringSync();
      } on FileSystemException {
        continue;
      } on FormatException {
        continue;
      }
      expect(contents, isNot(contains(privateKeyHeader)), reason: file.path);
      for (final match in liveAdMobId.allMatches(contents)) {
        expect(
          <String>{'3940256099942544', '0000000000000000'},
          contains(match.group(1)),
          reason: 'live AdMob ID in ${file.path}',
        );
      }
    }
  });
}
