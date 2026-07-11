import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final androidDirectory = Directory('android');
  if (!androidDirectory.existsSync()) {
    return;
  }

  group('Android Firebase native configuration', () {
    final settings = File('android/settings.gradle.kts').readAsStringSync();
    final appGradle = File('android/app/build.gradle.kts').readAsStringSync();

    test('declares current Google Services and Crashlytics plugins', () {
      expect(
        settings,
        contains(
          'id("com.google.gms.google-services") version "4.5.0" apply false',
        ),
      );
      expect(
        settings,
        contains(
          'id("com.google.firebase.crashlytics") version "3.0.7" apply false',
        ),
      );
    });

    test('applies both plugins only for a complete Firebase config', () {
      expect(appGradle, contains('file("google-services.json")'));
      expect(
        appGradle,
        contains('file("src/development/google-services.json")'),
      );
      expect(
        appGradle,
        contains('file("src/production/google-services.json")'),
      );
      expect(
        RegExp(
          r'val hasCompleteFlavorGoogleServicesConfig\s*=\s*'
          r'developmentGoogleServicesFile\.isFile\s*&&\s*'
          r'productionGoogleServicesFile\.isFile',
        ).hasMatch(appGradle),
        isTrue,
        reason: 'Both flavor files must be required as one complete config.',
      );
      expect(
        RegExp(
          r'val shouldApplyFirebasePlugins\s*=\s*'
          r'hasRootGoogleServicesConfig\s*\|\|\s*'
          r'hasCompleteFlavorGoogleServicesConfig',
        ).hasMatch(appGradle),
        isTrue,
        reason: 'Root config or both flavor configs may enable Firebase.',
      );
      expect(
        RegExp(
          r'check\(\s*!hasPartialFlavorGoogleServicesConfig\s*\|\|\s*'
          r'hasRootGoogleServicesConfig\s*\)',
        ).hasMatch(appGradle),
        isTrue,
        reason: 'A lone flavor config must fail instead of being ignored.',
      );

      final conditionalBlock = _bracedBlockAfter(
        appGradle,
        'if (shouldApplyFirebasePlugins)',
      );
      expect(
        conditionalBlock,
        contains('apply(plugin = "com.google.gms.google-services")'),
      );
      expect(
        conditionalBlock,
        contains('apply(plugin = "com.google.firebase.crashlytics")'),
      );
      expect(
        RegExp(
          r'apply\(plugin = "com\.google\.gms\.google-services"\)',
        ).allMatches(appGradle),
        hasLength(1),
      );
      expect(
        RegExp(
          r'apply\(plugin = "com\.google\.firebase\.crashlytics"\)',
        ).allMatches(appGradle),
        hasLength(1),
      );
    });

    test('ignores root and flavor Firebase credentials', () {
      final ignoredPatterns = File(
        '.gitignore',
      ).readAsLinesSync().map((line) => line.trim()).toSet();
      expect(ignoredPatterns, contains('google-services.json'));

      if (!Directory('.git').existsSync()) {
        return;
      }
      for (final path in <String>[
        'android/app/google-services.json',
        'android/app/src/development/google-services.json',
        'android/app/src/production/google-services.json',
      ]) {
        final result = Process.runSync('git', <String>[
          'check-ignore',
          '--no-index',
          '--quiet',
          path,
        ]);
        expect(result.exitCode, 0, reason: '$path must remain ignored');
      }
    });
  });
}

String _bracedBlockAfter(String source, String marker) {
  final markerIndex = source.indexOf(marker);
  if (markerIndex < 0) {
    return '';
  }
  final openingBrace = source.indexOf('{', markerIndex + marker.length);
  if (openingBrace < 0) {
    return '';
  }

  var depth = 0;
  for (var index = openingBrace; index < source.length; index += 1) {
    switch (source[index]) {
      case '{':
        depth += 1;
      case '}':
        depth -= 1;
        if (depth == 0) {
          return source.substring(openingBrace + 1, index);
        }
    }
  }
  return '';
}
