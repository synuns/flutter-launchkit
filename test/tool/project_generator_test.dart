import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/src/init_app_options.dart';
import '../../tool/src/process_runner.dart';
import '../../tool/src/project_generator.dart';

void main() {
  late Directory sandbox;
  late Directory sourceDirectory;
  late String outputPath;

  setUp(() {
    sandbox = Directory.systemTemp.createTempSync('launchkit_generator_test_');
    sourceDirectory = Directory(
      '${sandbox.path}${Platform.pathSeparator}template',
    )..createSync();
    outputPath = '${sandbox.path}${Platform.pathSeparator}generated_app';
    _writeTemplateFixture(sourceDirectory);
  });

  tearDown(() {
    if (sandbox.existsSync()) {
      sandbox.deleteSync(recursive: true);
    }
  });

  group('ProjectGenerator', () {
    test(
      'dry-run validates and returns a deterministic plan without writes',
      () async {
        final runner = RecordingProcessRunner();
        final generator = ProjectGenerator(
          sourceDirectory: sourceDirectory,
          processRunner: runner,
        );
        final options = _options(outputPath: outputPath, dryRun: true);

        final first = await generator.generate(options);
        final second = await generator.generate(options);

        expect(first.dryRun, isTrue);
        expect(first.plan, second.plan);
        expect(
          first.plan,
          containsAllInOrder(<Object>[
            startsWith('VALIDATE '),
            'COPY template into owned sibling staging directory',
            'REPLACE package launchkit -> sample_utility',
            'REPLACE Dart identifier prefix LaunchKit -> SampleUtility',
            'REPLACE Dart define prefix LAUNCHKIT_ -> SAMPLE_UTILITY_',
            'REPLACE application ID com.example.launchkit -> '
                'com.acme.sampleutility',
            'REPLACE display name LaunchKit -> Sample Utility',
            'REPLACE brand color 0xFF3559E0 -> 0xFF006C4C',
            'REMOVE ios/',
            'DISABLE user-selectable localization; keep compile-time strings',
            r'RUN flutter pub get',
            r'RUN dart fix --apply',
            r'RUN dart format .',
            r'RUN flutter analyze --fatal-infos --fatal-warnings',
            r'RUN flutter test',
            'ATOMIC NO-REPLACE RENAME staging directory -> $outputPath',
          ]),
        );
        expect(Directory(outputPath).existsSync(), isFalse);
        expect(_stagingDirectories(sandbox), isEmpty);
        expect(runner.invocations, isEmpty);
      },
    );

    test(
      'dry-run rejects an output whose existing ancestor is not a directory',
      () async {
        final blockingFile = File(_join(sandbox.path, 'blocking-parent'))
          ..writeAsStringSync('not a directory');
        final runner = RecordingProcessRunner();
        final generator = ProjectGenerator(
          sourceDirectory: sourceDirectory,
          processRunner: runner,
        );

        await expectLater(
          generator.generate(
            _options(
              outputPath: _join(blockingFile.path, 'generated'),
              dryRun: true,
            ),
          ),
          throwsA(
            isA<ProjectGenerationException>().having(
              (error) => error.message,
              'message',
              allOf(contains(blockingFile.path), contains('directory')),
            ),
          ),
        );
        expect(runner.invocations, isEmpty);
      },
    );

    test(
      'does not claim or delete a foreign legacy publication lock',
      () async {
        final lock = File(
          _join(sandbox.path, '.generated_app.launchkit-publish.lock'),
        )..writeAsStringSync('foreign lock');
        final runner = RecordingProcessRunner();
        final generator = ProjectGenerator(
          sourceDirectory: sourceDirectory,
          processRunner: runner,
        );

        await generator.generate(_options(outputPath: outputPath));

        expect(lock.readAsStringSync(), 'foreign lock');
        expect(Directory(outputPath).existsSync(), isTrue);
        expect(runner.invocations, isNotEmpty);
      },
    );

    test('copies binary data, excludes ephemeral paths, transforms text, and '
        'removes an unselected platform', () async {
      final sourceSnapshot = _snapshot(sourceDirectory);
      final runner = RecordingProcessRunner();
      final generator = ProjectGenerator(
        sourceDirectory: sourceDirectory,
        processRunner: runner,
      );

      final result = await generator.generate(
        _options(
          outputPath: outputPath,
          ios: false,
          firebase: true,
          billing: true,
          localization: false,
        ),
      );

      final output = Directory(outputPath);
      expect(result.dryRun, isFalse);
      expect(result.outputPath, output.absolute.path);
      expect(output.existsSync(), isTrue);
      expect(_snapshot(sourceDirectory), sourceSnapshot);
      expect(_stagingDirectories(sandbox), isEmpty);

      for (final excluded in <String>[
        '.git/config',
        '.dart_tool/cache',
        'build/artifact',
        '.superpowers/sdd/brief.md',
        'docs/superpowers/spec.md',
        'ios/Pods/cache',
        'ios/.symlinks/plugin',
        'ios/Flutter/ephemeral/file',
        'ios/Flutter/Generated.xcconfig',
        'ios/Flutter/flutter_export_environment.sh',
        'android/local.properties',
        '.flutter-plugins-dependencies',
      ]) {
        expect(
          File(_join(output.path, excluded)).existsSync(),
          isFalse,
          reason: '$excluded must not be copied',
        );
      }

      expect(
        File(_join(output.path, 'assets/icon.bin')).readAsBytesSync(),
        <int>[0, 255, 1, 254, 2, 253],
      );
      if (!Platform.isWindows) {
        expect(
          File(_join(output.path, 'android/gradlew')).statSync().mode & 0x40,
          isNonZero,
          reason: 'executable source permissions must survive copying',
        );
      }
      expect(Directory(_join(output.path, 'ios')).existsSync(), isFalse);
      expect(Directory(_join(output.path, 'android')).existsSync(), isTrue);
      expect(
        Directory(_join(output.path, 'tool')).existsSync(),
        isFalse,
        reason: 'the initializer is owned by the source template only',
      );
      expect(
        Directory(_join(output.path, 'test/tool')).existsSync(),
        isFalse,
        reason: 'template-maintainer CLI tests must not be rebased into apps',
      );
      for (final retainedHarnessPath in <String>[
        'AGENTS.md',
        '.fvmrc',
        '.launchkit.json',
        'dev/launchkit.dart',
        'test/support/launchkit_test_harness.dart',
        'integration_test/app_smoke_test.dart',
        'lib/main_harness.dart',
      ]) {
        expect(
          File(_join(output.path, retainedHarnessPath)).existsSync(),
          isTrue,
          reason: '$retainedHarnessPath is part of every generated app',
        );
      }

      final harnessManifest =
          jsonDecode(
                File(_join(output.path, '.launchkit.json')).readAsStringSync(),
              )
              as Map<String, Object?>;
      expect(harnessManifest['projectName'], 'sample_utility');
      expect(harnessManifest['platforms'], <String>['android']);
      expect(harnessManifest['integrations'], <String, Object?>{
        'firebase': true,
        'admob': false,
        'billing': true,
        'localization': false,
      });
      final generatedReleaseCheck = File(
        _join(output.path, 'dev/src/release_check.dart'),
      ).readAsStringSync();
      expect(generatedReleaseCheck, contains("'.launch' 'kit.json'"));
      expect(generatedReleaseCheck, isNot(contains('.sample_utility.json')));

      expect(
        File(_join(output.path, 'pubspec.yaml')).readAsStringSync(),
        startsWith('name: sample_utility\n'),
      );
      final example = File(
        _join(output.path, 'lib/example.dart'),
      ).readAsStringSync();
      expect(example, contains('package:sample_utility/app/app.dart'));
      expect(example, contains("'Sample Utility'"));
      expect(example, contains("'com.acme.sampleutility'"));
      expect(example, contains("'sample_utility.persistent_key'"));
      expect(example, contains("'sample_utility_premium'"));
      expect(example, contains('final class SampleUtilityApp'));
      expect(example, contains('void runSampleUtility()'));
      expect(example, contains("'SampleUtilityTest'"));
      expect(example, isNot(contains('LaunchKitApp')));
      expect(example, isNot(contains('runLaunchKit')));
      expect(example, isNot(contains('LaunchKitTest')));
      expect(
        File(_join(output.path, 'template_paths.txt')).readAsStringSync(),
        contains(
          'android/app/src/main/kotlin/com/acme/sampleutility/'
          'MainActivity.kt',
        ),
      );
      final generatedReadme = File(
        _join(output.path, 'README.md'),
      ).readAsStringSync();
      final generatedContributing = File(
        _join(output.path, 'CONTRIBUTING.md'),
      ).readAsStringSync();
      for (final document in <String>[generatedReadme, generatedContributing]) {
        expect(document, isNot(contains('<!-- template-only:')));
        expect(document, isNot(contains('flutter test test/tool')));
        expect(
          RegExp(r'^```', multiLine: true).allMatches(document).length % 2,
          0,
          reason: 'generated Markdown must not contain a dangling code fence',
        );
      }
      expect(generatedReadme, isNot(contains('Transactional initializer')));
      expect(generatedReadme.toLowerCase(), isNot(contains('initializer')));
      expect(generatedReadme, contains('Generated app guidance after setup.'));
      expect(
        generatedReadme,
        contains(
          'Generated configuration: platforms=Android; firebase=true; '
          'admob=false; billing=true; localization=false.',
        ),
      );
      expect(
        generatedReadme,
        contains('SAMPLE_UTILITY_ANDROID_BANNER_AD_UNIT_ID'),
      );
      expect(
        generatedReadme,
        isNot(contains('SAMPLE_UTILITY_IOS_BANNER_AD_UNIT_ID')),
      );
      expect(generatedReadme, isNot(contains('LAUNCHKIT_')));
      expect(generatedContributing, isNot(contains('Initializer changes')));
      expect(generatedContributing, contains('Native changes follow.'));
      expect(
        File(_join(output.path, 'pubspec.yaml')).readAsStringSync(),
        isNot(contains('\n  ffi:')),
      );

      final colors = File(
        _join(output.path, 'lib/app/theme/app_colors.dart'),
      ).readAsStringSync();
      expect(colors, contains('Color(0xFF006C4C)'));
      expect(colors, isNot(contains('0xFF3559E0')));

      final developmentMain = File(
        _join(output.path, 'lib/main_development.dart'),
      ).readAsStringSync();
      expect(developmentMain, contains('firebaseEnabled: true'));
      expect(developmentMain, contains('analyticsEnabled: true'));
      expect(developmentMain, contains('crashReportingEnabled: true'));
      expect(developmentMain, contains('adsEnabled: false'));
      expect(developmentMain, contains('billingEnabled: true'));
      expect(developmentMain, contains('localizationEnabled: false'));
      expect(
        developmentMain,
        contains("premiumProductId: 'sample_utility_premium'"),
      );
      final productionMain = File(
        _join(output.path, 'lib/main_production.dart'),
      ).readAsStringSync();
      expect(productionMain, contains('bool localizationEnabled = false,'));
      expect(productionMain, contains('SAMPLE_UTILITY_FIREBASE_ENABLED'));
      expect(productionMain, isNot(contains('LAUNCHKIT_')));

      final androidGradle = File(
        _join(output.path, 'android/app/build.gradle.kts'),
      ).readAsStringSync();
      expect(androidGradle, contains('"com.acme.sampleutility"'));
      expect(androidGradle, contains('"Sample Utility Dev"'));
      expect(androidGradle, contains('"Sample Utility"'));
      final relocatedActivity = File(
        _join(
          output.path,
          'android/app/src/main/kotlin/com/acme/sampleutility/'
          'MainActivity.kt',
        ),
      );
      expect(relocatedActivity.existsSync(), isTrue);
      expect(
        relocatedActivity.readAsStringSync(),
        contains('package com.acme.sampleutility'),
      );
      expect(
        Directory(
          _join(output.path, 'android/app/src/main/kotlin/com/example'),
        ).existsSync(),
        isFalse,
      );
      expect(
        File(_join(output.path, '.github/workflows/ci.yml')).readAsStringSync(),
        contains(
          'flutter build apk --debug --flavor development '
          '-t lib/main_development.dart',
        ),
      );

      expect(
        File(_join(output.path, 'lib/l10n/app_en.arb')).existsSync(),
        isTrue,
        reason: 'localization=false retains the checked-in compile scaffold',
      );
      final koreanArb = File(
        _join(output.path, 'lib/l10n/app_ko.arb'),
      ).readAsStringSync();
      expect(koreanArb, contains('Sample Utility'));
      expect(koreanArb, isNot(contains('런치킷')));
      final generatedKorean = File(
        _join(output.path, 'lib/l10n/generated/app_localizations_ko.dart'),
      ).readAsStringSync();
      expect(generatedKorean, contains('Sample Utility'));
      expect(generatedKorean, isNot(contains('런치킷')));
      expect(
        File(
          _join(output.path, 'lib/l10n/generated/app_localizations.dart'),
        ).existsSync(),
        isTrue,
      );
      final metadata = File(_join(output.path, '.metadata')).readAsStringSync();
      expect(metadata, contains('platform: android'));
      expect(metadata, isNot(contains('platform: ios')));
      expect(
        runner.invocations.map((invocation) => invocation.commandLine),
        <String>[
          'flutter pub get',
          'dart fix --apply',
          'dart format .',
          'flutter analyze --fatal-infos --fatal-warnings',
          'flutter test',
        ],
      );
      expect(
        runner.invocations
            .map((invocation) => invocation.workingDirectory.path)
            .toSet(),
        hasLength(1),
      );
    });

    test(
      'keeps iOS, removes Android, and transforms every iOS identity',
      () async {
        final runner = RecordingProcessRunner();
        final generator = ProjectGenerator(
          sourceDirectory: sourceDirectory,
          processRunner: runner,
        );

        await generator.generate(
          _options(outputPath: outputPath, android: false, ios: true),
        );

        expect(Directory(_join(outputPath, 'android')).existsSync(), isFalse);
        expect(Directory(_join(outputPath, 'ios')).existsSync(), isTrue);
        final metadata = File(
          _join(outputPath, '.metadata'),
        ).readAsStringSync();
        expect(metadata, isNot(contains('platform: android')));
        expect(metadata, contains('platform: ios'));
        final developmentConfig = File(
          _join(outputPath, 'ios/Flutter/Debug-development.xcconfig'),
        ).readAsStringSync();
        expect(developmentConfig, contains('Sample Utility Dev'));
        expect(developmentConfig, contains('com.acme.sampleutility.dev'));
        final productionConfig = File(
          _join(outputPath, 'ios/Flutter/Debug-production.xcconfig'),
        ).readAsStringSync();
        expect(productionConfig, contains('Sample Utility'));
        expect(productionConfig, contains('com.acme.sampleutility'));
        final project = File(
          _join(outputPath, 'ios/Runner.xcodeproj/project.pbxproj'),
        ).readAsStringSync();
        expect(project, contains('com.acme.sampleutility.dev.RunnerTests'));
        expect(project, contains('com.acme.sampleutility.RunnerTests'));
        expect(
          File(
            _join(outputPath, '.github/workflows/ci.yml'),
          ).readAsStringSync(),
          isNot(contains('flutter build apk')),
        );
        final ci = File(
          _join(outputPath, '.github/workflows/ci.yml'),
        ).readAsStringSync();
        expect(ci, isNot(contains('actions/setup-java@')));
        expect(ci, isNot(contains('distribution: temurin')));
        expect(ci, isNot(contains('cache: gradle')));
        expect(ci, contains('subosito/flutter-action@'));
        final readme = File(_join(outputPath, 'README.md')).readAsStringSync();
        expect(
          readme,
          contains(
            'Generated configuration: platforms=iOS; firebase=false; '
            'admob=false; billing=false; localization=false.',
          ),
        );
        expect(readme, contains('SAMPLE_UTILITY_IOS_BANNER_AD_UNIT_ID'));
        expect(
          readme,
          isNot(contains('SAMPLE_UTILITY_ANDROID_BANNER_AD_UNIT_ID')),
        );
        expect(readme, isNot(contains('LAUNCHKIT_')));
      },
    );

    test(
      'runs localization generation only when localization is enabled',
      () async {
        final runner = RecordingProcessRunner();
        final generator = ProjectGenerator(
          sourceDirectory: sourceDirectory,
          processRunner: runner,
        );

        await generator.generate(
          _options(outputPath: outputPath, localization: true),
        );

        expect(
          File(
            _join(outputPath, 'lib/main_development.dart'),
          ).readAsStringSync(),
          contains('localizationEnabled: true'),
        );
        expect(
          File(
            _join(outputPath, 'lib/main_production.dart'),
          ).readAsStringSync(),
          contains('bool localizationEnabled = true,'),
        );

        expect(
          runner.invocations.map((invocation) => invocation.commandLine),
          <String>[
            'flutter pub get',
            'flutter gen-l10n',
            'dart fix --apply',
            'dart format .',
            'flutter analyze --fatal-infos --fatal-warnings',
            'flutter test',
          ],
        );
      },
    );

    test('removes the CLI-only dependency from a CRLF pubspec', () async {
      final pubspec = File(_join(sourceDirectory.path, 'pubspec.yaml'));
      pubspec.writeAsStringSync(
        pubspec.readAsStringSync().replaceAll('\n', '\r\n'),
      );
      final generator = ProjectGenerator(
        sourceDirectory: sourceDirectory,
        processRunner: RecordingProcessRunner(),
      );

      await generator.generate(_options(outputPath: outputPath));

      expect(
        File(_join(outputPath, 'pubspec.yaml')).readAsStringSync(),
        isNot(contains('ffi: ^2.2.0')),
      );
    });

    test('escapes a quoted display name for Dart, JSON, and Gradle', () async {
      const displayName = 'Maker\'s "Utility"';
      final runner = RecordingProcessRunner();
      final generator = ProjectGenerator(
        sourceDirectory: sourceDirectory,
        processRunner: runner,
      );

      await generator.generate(
        _options(outputPath: outputPath, displayName: displayName, ios: true),
      );

      final appConfig = File(
        _join(outputPath, 'lib/app/config/app_config.dart'),
      ).readAsStringSync();
      expect(appConfig, contains(r'''Maker\'s \"Utility\"'''));
      final arb =
          jsonDecode(
                File(
                  _join(outputPath, 'lib/l10n/app_en.arb'),
                ).readAsStringSync(),
              )
              as Map<String, dynamic>;
      expect(arb['appTitle'], displayName);
      expect(arb['welcome'], 'Welcome to $displayName');
      final gradle = File(
        _join(outputPath, 'android/app/build.gradle.kts'),
      ).readAsStringSync();
      expect(gradle, contains(r'''Maker's \"Utility\"'''));
      final xcconfig = File(
        _join(outputPath, 'ios/Flutter/Debug-development.xcconfig'),
      ).readAsStringSync();
      expect(
        xcconfig,
        contains(r'''APP_DISPLAY_NAME = "Maker's \"Utility\" Dev"'''),
      );
      final manifest = File(
        _join(outputPath, 'android/app/src/main/AndroidManifest.xml'),
      ).readAsStringSync();
      expect(
        manifest,
        contains(r'''android:label="Maker&apos;s &quot;Utility&quot; Dev"'''),
      );
      final project = File(
        _join(outputPath, 'ios/Runner.xcodeproj/project.pbxproj'),
      ).readAsStringSync();
      expect(project, contains(r'''PRODUCT_NAME = "Maker's \"Utility\"";'''));
    });

    for (final displayName in <String>['LaunchKit Pro', '런치킷 도구']) {
      test(
        'inserts marker-containing display name exactly once: $displayName',
        () async {
          final generator = ProjectGenerator(
            sourceDirectory: sourceDirectory,
            processRunner: RecordingProcessRunner(),
          );

          await generator.generate(
            _options(
              outputPath: outputPath,
              displayName: displayName,
              ios: true,
            ),
          );

          final appConfig = File(
            _join(outputPath, 'lib/app/config/app_config.dart'),
          ).readAsStringSync();
          expect(appConfig, contains("'$displayName'"));
          expect(appConfig, contains("'$displayName Dev'"));
          final arb =
              jsonDecode(
                    File(
                      _join(outputPath, 'lib/l10n/app_en.arb'),
                    ).readAsStringSync(),
                  )
                  as Map<String, dynamic>;
          expect(arb['appTitle'], displayName);
          expect(arb['welcome'], 'Welcome to $displayName');
          final koreanArb =
              jsonDecode(
                    File(
                      _join(outputPath, 'lib/l10n/app_ko.arb'),
                    ).readAsStringSync(),
                  )
                  as Map<String, dynamic>;
          expect(koreanArb['appTitle'], displayName);
          final xcconfig = File(
            _join(outputPath, 'ios/Flutter/Debug-production.xcconfig'),
          ).readAsStringSync();
          expect(xcconfig, contains('APP_DISPLAY_NAME = "$displayName"'));
          expect(
            <String>[
              appConfig,
              jsonEncode(arb),
              jsonEncode(koreanArb),
              xcconfig,
            ].join('\n'),
            isNot(contains('$displayName Pro')),
          );
        },
      );
    }

    test(
      'escapes adversarial display text in Kotlin and Java literals',
      () async {
        const displayName = 'Path \\ "\$value"\nnext\r\t\b\f';
        final generator = ProjectGenerator(
          sourceDirectory: sourceDirectory,
          processRunner: RecordingProcessRunner(),
        );

        await generator.generate(
          _options(outputPath: outputPath, displayName: displayName),
        );

        expect(
          File(_join(outputPath, 'android/AppLabel.kt')).readAsStringSync(),
          contains(r'''val appLabel = "Path \\ \"\$value\"\nnext\r\t\b\f"'''),
        );
        expect(
          File(_join(outputPath, 'android/AppLabel.java')).readAsStringSync(),
          contains(r'''String appLabel = "Path \\ \"$value\"\nnext\r\t\b\f"'''),
        );
      },
    );

    test(
      'never re-transforms user display text that matches a sentinel',
      () async {
        const displayName = '__LK_GENERATOR_APPLICATION_ID_8F1D__';
        final generator = ProjectGenerator(
          sourceDirectory: sourceDirectory,
          processRunner: RecordingProcessRunner(),
        );

        await generator.generate(
          _options(outputPath: outputPath, displayName: displayName, ios: true),
        );

        final appConfig = File(
          _join(outputPath, 'lib/app/config/app_config.dart'),
        ).readAsStringSync();
        expect(appConfig, contains("'$displayName'"));
        expect(appConfig, contains("'$displayName Dev'"));
        final arb =
            jsonDecode(
                  File(
                    _join(outputPath, 'lib/l10n/app_en.arb'),
                  ).readAsStringSync(),
                )
                as Map<String, dynamic>;
        expect(arb['appTitle'], displayName);
        expect(arb['welcome'], 'Welcome to $displayName');
      },
    );

    test(
      'replaces a define prefix once when project name contains it',
      () async {
        final generator = ProjectGenerator(
          sourceDirectory: sourceDirectory,
          processRunner: RecordingProcessRunner(),
        );

        await generator.generate(
          _options(outputPath: outputPath, projectName: 'launchkit_pro'),
        );

        final productionMain = File(
          _join(outputPath, 'lib/main_production.dart'),
        ).readAsStringSync();
        expect(productionMain, contains('LAUNCHKIT_PRO_FIREBASE_ENABLED'));
        expect(productionMain, isNot(contains('LAUNCHKIT_PRO_PRO_')));
      },
    );

    for (final identity in <({String organization, String applicationId})>[
      (organization: 'com.example', applicationId: 'com.example.utility'),
      (
        organization: 'com.examplecorp',
        applicationId: 'com.examplecorp.utility',
      ),
      (
        organization: 'com.example.launchkit',
        applicationId: 'com.example.launchkit.utility',
      ),
    ]) {
      test(
        'does not re-transform overlapping identity ${identity.applicationId}',
        () async {
          final target = _join(
            sandbox.path,
            'generated_${identity.organization.replaceAll('.', '_')}',
          );
          final generator = ProjectGenerator(
            sourceDirectory: sourceDirectory,
            processRunner: RecordingProcessRunner(),
          );

          await generator.generate(
            _options(
              outputPath: target,
              organization: identity.organization,
              applicationId: identity.applicationId,
              ios: true,
            ),
          );

          final appConfig = File(
            _join(target, 'lib/app/config/app_config.dart'),
          ).readAsStringSync();
          expect(appConfig, contains("'${identity.applicationId}.dev'"));
          expect(appConfig, contains("'${identity.applicationId}'"));
          final activity = File(
            _join(
              target,
              'android/app/src/main/kotlin/'
              '${identity.applicationId.replaceAll('.', '/')}/'
              'MainActivity.kt',
            ),
          );
          expect(activity.existsSync(), isTrue);
          expect(
            activity.readAsStringSync(),
            contains('package ${identity.applicationId}'),
          );
          final iosProject = File(
            _join(target, 'ios/Runner.xcodeproj/project.pbxproj'),
          ).readAsStringSync();
          expect(
            iosProject,
            contains('${identity.applicationId}.dev.RunnerTests'),
          );
          expect(iosProject, contains('${identity.applicationId}.RunnerTests'));
        },
      );
    }

    test('preserves UTF-8-decodable binary files byte for byte', () async {
      final bytes = <int>[
        0,
        ...utf8.encode('launchkit|LaunchKit|com.example.launchkit'),
        1,
      ];
      final sourceBinary = File(_join(sourceDirectory.path, 'assets/ascii.bin'))
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(bytes);
      final generator = ProjectGenerator(
        sourceDirectory: sourceDirectory,
        processRunner: RecordingProcessRunner(),
      );

      await generator.generate(_options(outputPath: outputPath));

      expect(
        File(_join(outputPath, 'assets/ascii.bin')).readAsBytesSync(),
        sourceBinary.readAsBytesSync(),
      );
    });

    test(
      'excludes nested secrets, signing material, and native user state',
      () async {
        final excluded = <String>[
          '.env',
          'config/.env.production',
          'android/key.properties',
          'android/app/upload.keystore',
          'android/app/release.jks',
          'android/app/google-services.json',
          'ios/Runner/GoogleService-Info.plist',
          'config/prod-credentials.json',
          'config/serviceAccount-prod.json',
          'config/firebase-adminsdk-live.json',
          'private_keys/notes.txt',
          'ios/signing/AuthKey_SAMPLE.p8',
          'ios/signing/distribution.pfx',
          'ios/signing/distribution.pkcs12',
          'ios/signing/profile.mobileprovision',
          'ios/Runner.xcodeproj/xcuserdata/user.xcuserdatad/UserInterfaceState.xcuserstate',
          'android/app/build/output.apk',
          'android/app/.cxx/cache.bin',
          'ios/build/Runner.app/file',
          '.vscode/settings.json',
          '.pub/cache/file',
          'coverage/lcov.info',
        ];
        for (final path in excluded) {
          _writeText(sourceDirectory, path, 'sensitive-$path');
        }
        _writeText(sourceDirectory, '.env.example', 'SAFE_PLACEHOLDER=true');
        final generator = ProjectGenerator(
          sourceDirectory: sourceDirectory,
          processRunner: RecordingProcessRunner(),
        );

        await generator.generate(
          _options(outputPath: outputPath, android: true, ios: true),
        );

        for (final path in excluded) {
          expect(
            File(_join(outputPath, path)).existsSync(),
            isFalse,
            reason: '$path must not reach generated output',
          );
        }
        expect(
          File(_join(outputPath, '.env.example')).readAsStringSync(),
          'SAFE_PLACEHOLDER=true',
        );
      },
    );

    test('dry-run rejects service-account credentials by content', () async {
      const privateKeyHeader =
          '-----BEGIN '
          'PRIVATE KEY-----';
      const privateKeyFooter =
          '-----END '
          'PRIVATE KEY-----';
      _writeText(sourceDirectory, 'config/public.json', '''
{
  "type": "service_account",
  "project_id": "live-project",
  "private_key": "$privateKeyHeader\\nsecret\\n$privateKeyFooter\\n"
}
''');
      final runner = RecordingProcessRunner();
      final generator = ProjectGenerator(
        sourceDirectory: sourceDirectory,
        processRunner: runner,
      );

      await expectLater(
        generator.generate(_options(outputPath: outputPath, dryRun: true)),
        throwsA(
          isA<ProjectGenerationException>().having(
            (error) => error.message,
            'message',
            allOf(contains('config/public.json'), contains('credential')),
          ),
        ),
      );
      expect(runner.invocations, isEmpty);
      expect(Directory(outputPath).existsSync(), isFalse);
    });

    for (final id in <String>[
      'ca-app-pub-'
          '1234567890123456/1234567890',
      'ca-app-pub-'
          '1234567890123456~1234567890',
    ]) {
      test('dry-run rejects non-test AdMob ID $id by content', () async {
        _writeText(sourceDirectory, 'config/public.data', 'identifier=$id\n');
        final runner = RecordingProcessRunner();
        final generator = ProjectGenerator(
          sourceDirectory: sourceDirectory,
          processRunner: runner,
        );

        await expectLater(
          generator.generate(_options(outputPath: outputPath, dryRun: true)),
          throwsA(
            isA<ProjectGenerationException>().having(
              (error) => error.message,
              'message',
              allOf(contains('config/public.data'), contains('AdMob')),
            ),
          ),
        );
        expect(runner.invocations, isEmpty);
        expect(Directory(outputPath).existsSync(), isFalse);
      });
    }

    test(
      'dry-run rejects a symbolic link during read-only preflight',
      () async {
        final targetFile = File(_join(sourceDirectory.path, 'safe.txt'))
          ..writeAsStringSync('safe');
        Link(
          _join(sourceDirectory.path, 'unsafe-link'),
        ).createSync(targetFile.path);
        final runner = RecordingProcessRunner();
        final generator = ProjectGenerator(
          sourceDirectory: sourceDirectory,
          processRunner: runner,
        );

        await expectLater(
          generator.generate(_options(outputPath: outputPath, dryRun: true)),
          throwsA(
            isA<ProjectGenerationException>().having(
              (error) => error.message,
              'message',
              allOf(contains('unsafe-link'), contains('symbolic link')),
            ),
          ),
        );
        expect(Directory(outputPath).existsSync(), isFalse);
        expect(_stagingDirectories(sandbox), isEmpty);
        expect(runner.invocations, isEmpty);
      },
      skip: Platform.isWindows,
    );

    test('dry-run rejects NUL bytes in an allow-listed text file', () async {
      File(
        _join(sourceDirectory.path, 'lib/nul.dart'),
      ).writeAsBytesSync(<int>[...utf8.encode('const value = '), 0, 59]);
      final runner = RecordingProcessRunner();
      final generator = ProjectGenerator(
        sourceDirectory: sourceDirectory,
        processRunner: runner,
      );

      await expectLater(
        generator.generate(_options(outputPath: outputPath, dryRun: true)),
        throwsA(
          isA<ProjectGenerationException>().having(
            (error) => error.message,
            'message',
            allOf(contains('lib/nul.dart'), contains('NUL')),
          ),
        ),
      );
      expect(Directory(outputPath).existsSync(), isFalse);
      expect(runner.invocations, isEmpty);
    });

    test('rejects an unclosed template-only Markdown block', () async {
      File(_join(sourceDirectory.path, 'README.md')).writeAsStringSync(
        '''
# LaunchKit

<!-- template-only:start -->
## Transactional initializer

```bash
flutter test test/tool
```
'''
            .trimLeft(),
      );
      final runner = RecordingProcessRunner();
      final generator = ProjectGenerator(
        sourceDirectory: sourceDirectory,
        processRunner: runner,
      );

      await expectLater(
        generator.generate(_options(outputPath: outputPath)),
        throwsA(
          isA<ProjectGenerationException>().having(
            (error) => error.message,
            'message',
            allOf(contains('README.md'), contains('unclosed')),
          ),
        ),
      );
      expect(Directory(outputPath).existsSync(), isFalse);
    });

    test('dry-run rejects a missing source marker before writing', () async {
      File(
        _join(sourceDirectory.path, 'lib/app/theme/app_colors.dart'),
      ).writeAsStringSync('const brand = 0xFF000000;\n');
      final runner = RecordingProcessRunner();
      final generator = ProjectGenerator(
        sourceDirectory: sourceDirectory,
        processRunner: runner,
      );

      await expectLater(
        generator.generate(_options(outputPath: outputPath, dryRun: true)),
        throwsA(
          isA<ProjectGenerationException>().having(
            (error) => error.message,
            'message',
            allOf(
              contains('lib/app/theme/app_colors.dart'),
              contains('0xFF3559E0'),
            ),
          ),
        ),
      );
      expect(Directory(outputPath).existsSync(), isFalse);
      expect(_stagingDirectories(sandbox), isEmpty);
      expect(runner.invocations, isEmpty);
    });

    test(
      'process failure removes owned staging and leaves target absent',
      () async {
        final sourceSnapshot = _snapshot(sourceDirectory);
        final runner = RecordingProcessRunner(
          failureIndex: 2,
          failureExitCode: 23,
          failureStderr: 'synthetic formatter failure',
        );
        final generator = ProjectGenerator(
          sourceDirectory: sourceDirectory,
          processRunner: runner,
        );

        await expectLater(
          generator.generate(_options(outputPath: outputPath)),
          throwsA(
            isA<ProjectGenerationException>().having(
              (error) => error.message,
              'message',
              allOf(
                contains('dart format .'),
                contains('synthetic formatter failure'),
                contains('staging'),
              ),
            ),
          ),
        );

        expect(Directory(outputPath).existsSync(), isFalse);
        expect(_stagingDirectories(sandbox), isEmpty);
        expect(_snapshot(sourceDirectory), sourceSnapshot);
      },
    );

    test(
      'removes command-generated transient artifacts before publish',
      () async {
        const generatedArtifacts = <String>[
          '.dart_tool/package_config.json',
          'build/test_cache/cache.dill',
          '.flutter-plugins-dependencies',
          '.packages',
          '.pub/cache/file',
          'coverage/lcov.info',
          'android/.gradle/cache/file',
          'android/local.properties',
          'ios/Pods/cache/file',
          'ios/.symlinks/plugin/file',
          'ios/Flutter/ephemeral/file',
          'ios/Flutter/Generated.xcconfig',
          'ios/Flutter/flutter_export_environment.sh',
        ];
        final runner = RecordingProcessRunner(
          onInvocation: (index, invocation) {
            if (invocation.commandLine != 'flutter test') {
              return;
            }
            for (final path in generatedArtifacts) {
              _writeText(
                invocation.workingDirectory,
                path,
                'generated in ${invocation.workingDirectory.path}',
              );
            }
          },
        );
        final generator = ProjectGenerator(
          sourceDirectory: sourceDirectory,
          processRunner: runner,
        );

        await generator.generate(
          _options(outputPath: outputPath, android: true, ios: true),
        );

        for (final path in generatedArtifacts) {
          expect(
            FileSystemEntity.typeSync(
              _join(outputPath, path),
              followLinks: false,
            ),
            FileSystemEntityType.notFound,
            reason: '$path must not retain a staging path or build cache',
          );
        }
        expect(File(_join(outputPath, 'pubspec.yaml')).existsSync(), isTrue);
        expect(Directory(_join(outputPath, 'android')).existsSync(), isTrue);
        expect(Directory(_join(outputPath, 'ios')).existsSync(), isTrue);
      },
    );

    test(
      'spawn failure reports command and path and rolls back staging',
      () async {
        final runner = RecordingProcessRunner(throwIndex: 0);
        final generator = ProjectGenerator(
          sourceDirectory: sourceDirectory,
          processRunner: runner,
        );

        await expectLater(
          generator.generate(_options(outputPath: outputPath)),
          throwsA(
            isA<ProjectGenerationException>().having(
              (error) => error.message,
              'message',
              allOf(
                contains('flutter pub get'),
                contains('could not start process'),
                contains('staging'),
              ),
            ),
          ),
        );
        expect(Directory(outputPath).existsSync(), isFalse);
        expect(_stagingDirectories(sandbox), isEmpty);
      },
    );

    test('refuses an output collision without touching the target', () async {
      final target = Directory(outputPath)..createSync();
      final sentinel = File(_join(target.path, 'sentinel.txt'))
        ..writeAsStringSync('keep');
      final runner = RecordingProcessRunner();
      final generator = ProjectGenerator(
        sourceDirectory: sourceDirectory,
        processRunner: runner,
      );

      await expectLater(
        generator.generate(_options(outputPath: outputPath)),
        throwsA(
          isA<ProjectGenerationException>().having(
            (error) => error.message,
            'message',
            allOf(contains(outputPath), contains('already exists')),
          ),
        ),
      );

      expect(sentinel.readAsStringSync(), 'keep');
      expect(_stagingDirectories(sandbox), isEmpty);
      expect(runner.invocations, isEmpty);
    });

    test(
      'does not reuse or delete a pre-existing legacy staging path',
      () async {
        final staging = Directory(
          '${sandbox.path}${Platform.pathSeparator}'
          '.generated_app.launchkit-staging',
        )..createSync();
        final sentinel = File(_join(staging.path, 'sentinel.txt'))
          ..writeAsStringSync('not owned');
        final runner = RecordingProcessRunner();
        final generator = ProjectGenerator(
          sourceDirectory: sourceDirectory,
          processRunner: runner,
        );

        await generator.generate(_options(outputPath: outputPath));

        expect(sentinel.readAsStringSync(), 'not owned');
        expect(Directory(outputPath).existsSync(), isTrue);
        expect(runner.invocations, isNotEmpty);
      },
    );

    test(
      'uses unique staging and preserves the winner under concurrency',
      () async {
        final runner = ConcurrentProcessRunner();
        final firstGenerator = ProjectGenerator(
          sourceDirectory: sourceDirectory,
          processRunner: runner,
        );
        final secondGenerator = ProjectGenerator(
          sourceDirectory: sourceDirectory,
          processRunner: runner,
        );

        final first = firstGenerator.generate(_options(outputPath: outputPath));
        await runner.waitForInvocationCount(1);
        final second = secondGenerator.generate(
          _options(outputPath: outputPath),
        );
        await Future.any<void>(<Future<void>>[
          runner.waitForInvocationCount(2),
          second.then<void>((_) {}).catchError((Object _) {}),
        ]);
        runner.release();
        final outcomes = await Future.wait<Object>(<Future<Object>>[
          first
              .then<Object>((value) => value)
              .catchError((Object error) => error),
          second
              .then<Object>((value) => value)
              .catchError((Object error) => error),
        ]);

        expect(outcomes.whereType<GenerationResult>(), hasLength(1));
        expect(outcomes.whereType<ProjectGenerationException>(), hasLength(1));
        expect(
          runner.invocations
              .map((invocation) => invocation.workingDirectory.path)
              .toSet(),
          hasLength(2),
        );
        expect(Directory(outputPath).existsSync(), isTrue);
        expect(_stagingDirectories(sandbox), isEmpty);
      },
    );

    test('preserves a foreign target created after commands', () async {
      late final File sentinel;
      final runner = RecordingProcessRunner(
        onInvocation: (index, _) {
          if (index == 3) {
            final target = Directory(outputPath)..createSync();
            sentinel = File(_join(target.path, 'sentinel.txt'))
              ..writeAsStringSync('foreign');
          }
        },
      );
      final generator = ProjectGenerator(
        sourceDirectory: sourceDirectory,
        processRunner: runner,
      );

      await expectLater(
        generator.generate(_options(outputPath: outputPath)),
        throwsA(
          isA<ProjectGenerationException>().having(
            (error) => error.message,
            'message',
            contains('already exists'),
          ),
        ),
      );

      expect(sentinel.readAsStringSync(), 'foreign');
      expect(_stagingDirectories(sandbox), isEmpty);
    });

    test(
      'atomic publication preserves target created in final rename window',
      () async {
        final generator = ProjectGenerator(
          sourceDirectory: sourceDirectory,
          processRunner: RecordingProcessRunner(),
          beforeAtomicPublish: (_, target) {
            target.createSync();
          },
        );

        await expectLater(
          generator.generate(_options(outputPath: outputPath)),
          throwsA(
            isA<ProjectGenerationException>().having(
              (error) => error.message,
              'message',
              allOf(contains(outputPath), contains('already exists')),
            ),
          ),
        );

        expect(Directory(outputPath).existsSync(), isTrue);
        expect(Directory(outputPath).listSync(), isEmpty);
        expect(_stagingDirectories(sandbox), isEmpty);
      },
    );

    test(
      'never deletes parent directories after a failed generation',
      () async {
        final nestedOutput = _join(sandbox.path, 'new/parent/generated_app');
        final existing = Directory(_join(sandbox.path, 'existing'))
          ..createSync();
        final generator = ProjectGenerator(
          sourceDirectory: sourceDirectory,
          processRunner: RecordingProcessRunner(failureIndex: 0),
        );

        await expectLater(
          generator.generate(_options(outputPath: nestedOutput)),
          throwsA(isA<ProjectGenerationException>()),
        );

        expect(Directory(_join(sandbox.path, 'new')).existsSync(), isTrue);
        expect(
          Directory(_join(sandbox.path, 'new/parent')).existsSync(),
          isTrue,
        );
        expect(existing.existsSync(), isTrue);
      },
    );
  });
}

final class RecordingProcessRunner implements ProcessRunner {
  RecordingProcessRunner({
    this.failureIndex,
    this.failureExitCode = 1,
    this.failureStderr = 'failed',
    this.throwIndex,
    this.onInvocation,
  });

  final int? failureIndex;
  final int failureExitCode;
  final String failureStderr;
  final int? throwIndex;
  final void Function(int index, RecordedInvocation invocation)? onInvocation;
  final List<RecordedInvocation> invocations = <RecordedInvocation>[];

  @override
  Future<ProcessRunResult> run(
    String executable,
    List<String> arguments, {
    required Directory workingDirectory,
  }) async {
    final index = invocations.length;
    invocations.add(
      RecordedInvocation(
        executable: executable,
        arguments: List<String>.unmodifiable(arguments),
        workingDirectory: workingDirectory,
      ),
    );
    onInvocation?.call(index, invocations.last);
    if (throwIndex == index) {
      throw ProcessException(executable, arguments, 'could not start process');
    }
    if (failureIndex == index) {
      return ProcessRunResult(
        exitCode: failureExitCode,
        stdout: '',
        stderr: failureStderr,
      );
    }
    return const ProcessRunResult(exitCode: 0, stdout: '', stderr: '');
  }
}

final class ConcurrentProcessRunner implements ProcessRunner {
  final List<RecordedInvocation> invocations = <RecordedInvocation>[];
  final List<Completer<void>> _waiters = <Completer<void>>[];
  final Completer<void> _release = Completer<void>();

  Future<void> waitForInvocationCount(int count) {
    if (invocations.length >= count) {
      return Future<void>.value();
    }
    final waiter = Completer<void>();
    _waiters.add(waiter);
    return waiter.future;
  }

  void release() {
    if (!_release.isCompleted) {
      _release.complete();
    }
  }

  @override
  Future<ProcessRunResult> run(
    String executable,
    List<String> arguments, {
    required Directory workingDirectory,
  }) async {
    invocations.add(
      RecordedInvocation(
        executable: executable,
        arguments: List<String>.unmodifiable(arguments),
        workingDirectory: workingDirectory,
      ),
    );
    for (final waiter in _waiters.toList()) {
      if (!waiter.isCompleted) {
        waiter.complete();
      }
    }
    _waiters.clear();
    await _release.future;
    return const ProcessRunResult(exitCode: 0, stdout: '', stderr: '');
  }
}

final class RecordedInvocation {
  const RecordedInvocation({
    required this.executable,
    required this.arguments,
    required this.workingDirectory,
  });

  final String executable;
  final List<String> arguments;
  final Directory workingDirectory;

  String get commandLine => <String>[executable, ...arguments].join(' ');
}

InitAppOptions _options({
  required String outputPath,
  String projectName = 'sample_utility',
  String displayName = 'Sample Utility',
  String organization = 'com.acme',
  String applicationId = 'com.acme.sampleutility',
  bool android = true,
  bool ios = false,
  bool firebase = false,
  bool admob = false,
  bool billing = false,
  bool localization = false,
  bool dryRun = false,
}) {
  return InitAppOptions(
    projectName: projectName,
    displayName: displayName,
    organization: organization,
    applicationId: applicationId,
    outputPath: Directory(outputPath).absolute.path,
    android: android,
    ios: ios,
    firebase: firebase,
    admob: admob,
    billing: billing,
    localization: localization,
    seedColor: '0xFF006C4C',
    dryRun: dryRun,
  );
}

void _writeTemplateFixture(Directory root) {
  _writeText(root, 'pubspec.yaml', '''
name: launchkit
description: fixture

dev_dependencies:
  ffi: ^2.2.0
''');
  _writeText(
    root,
    'tool/init_app.dart',
    'Future<void> main(List<String> arguments) async {}\n',
  );
  _writeText(
    root,
    'test/tool/project_generator_test.dart',
    "const templateName = 'launchkit';\n",
  );
  _writeText(root, '.fvmrc', '{"flutter": "3.44.4"}\n');
  _writeText(root, '.launchkit.json', '''
{
  "schemaVersion": 1,
  "projectName": "launchkit",
  "flutterVersion": "3.44.4",
  "platforms": ["android", "ios"],
  "integrations": {
    "firebase": false,
    "admob": false,
    "billing": false,
    "localization": true
  }
}
''');
  _writeText(root, 'AGENTS.md', '# LaunchKit agent guide\n');
  _writeText(
    root,
    'dev/launchkit.dart',
    "import 'src/dev_command_runner.dart';\nvoid main() {}\n",
  );
  _writeText(
    root,
    'dev/src/release_check.dart',
    "const manifestPath = '.launch' 'kit.json';\n",
  );
  _writeText(
    root,
    'test/support/launchkit_test_harness.dart',
    "final class LaunchKitTestHarness {}\nconst packageName = 'launchkit';\n",
  );
  _writeText(
    root,
    'integration_test/app_smoke_test.dart',
    "void smoke() { IntegrationTestWidgetsFlutterBinding.ensureInitialized(); }\n"
        "const packageName = 'launchkit';\n",
  );
  _writeText(
    root,
    'lib/main_harness.dart',
    "import 'package:launchkit/app/app.dart';\n"
        "const scenario = 'LAUNCHKIT_HARNESS_SCENARIO';\n",
  );
  _writeText(
    root,
    'template_paths.txt',
    'android/app/src/main/kotlin/com/example/launchkit/MainActivity.kt\n',
  );
  _writeText(root, 'README.md', '''
# LaunchKit

Generated app guidance before setup.

<!-- generated-app-options -->

<!-- platform-android:start -->
LAUNCHKIT_ANDROID_BANNER_AD_UNIT_ID
<!-- platform-android:end -->

<!-- platform-ios:start -->
LAUNCHKIT_IOS_BANNER_AD_UNIT_ID
<!-- platform-ios:end -->

<!-- template-only:start -->
## Transactional initializer

Template maintainers run:

```bash
dart run tool/init_app.dart --help
flutter test test/tool
```
<!-- template-only:end -->

Generated app guidance after setup.
''');
  _writeText(root, 'CONTRIBUTING.md', '''
# Contributing to LaunchKit

Shared contribution guidance.

<!-- template-only:start -->
## Initializer changes

```bash
flutter test test/tool
```
<!-- template-only:end -->

## Native changes follow.
''');
  _writeText(root, '.metadata', '''
migration:
  platforms:
    - platform: root
      create_revision: root
      base_revision: root
    - platform: android
      create_revision: android
      base_revision: android
    - platform: ios
      create_revision: ios
      base_revision: ios
''');
  _writeText(root, 'lib/example.dart', '''
import 'package:launchkit/app/app.dart';

const displayName = 'LaunchKit';
const applicationId = 'com.example.launchkit';
const storageKey = 'launchkit.persistent_key';
const productId = 'launchkit_premium';
final class LaunchKitApp {}
void runLaunchKit() {}
const loggerName = 'LaunchKitTest';
''');
  _writeText(root, 'lib/app/config/app_config.dart', '''
factory AppConfig.development({
  String displayName = 'LaunchKit Dev',
  String applicationId = 'com.example.launchkit.dev',
});
factory AppConfig.production({
  String displayName = 'LaunchKit',
  String applicationId = 'com.example.launchkit',
});
''');
  _writeText(root, 'lib/main_development.dart', '''
import 'package:launchkit/app/config/app_config.dart';

final config = AppConfig.development();
''');
  _writeText(root, 'lib/main_production.dart', '''
import 'package:launchkit/app/config/app_config.dart';

AppConfig productionAppConfig({
  bool localizationEnabled = true,
}) => AppConfig.production(localizationEnabled: localizationEnabled);

const firebaseEnabled = bool.fromEnvironment('LAUNCHKIT_FIREBASE_ENABLED');
''');
  _writeText(root, 'lib/app/theme/app_colors.dart', '''
const brand = Color(0xFF3559E0);
''');
  _writeText(root, 'l10n.yaml', 'arb-dir: lib/l10n\n');
  _writeText(root, 'lib/l10n/app_en.arb', '''
{"appTitle":"LaunchKit","welcome":"Welcome to LaunchKit"}
''');
  _writeText(root, 'lib/l10n/app_ko.arb', '''
{"appTitle":"런치킷","welcome":"런치킷에 오신 것을 환영해요"}
''');
  _writeText(root, 'lib/l10n/generated/app_localizations.dart', '''
const appTitle = 'LaunchKit';
''');
  _writeText(root, 'lib/l10n/generated/app_localizations_ko.dart', '''
const appTitle = '런치킷';
''');
  _writeText(root, '.github/workflows/ci.yml', '''
steps:
  - uses: actions/checkout@0123456789abcdef0123456789abcdef01234567
  - uses: actions/setup-java@0123456789abcdef0123456789abcdef01234567
    with:
      distribution: temurin
      java-version: '17'
      cache: gradle
  - uses: subosito/flutter-action@0123456789abcdef0123456789abcdef01234567
    with:
      flutter-version: '3.44.4'
      cache: true
  - run: flutter pub get
  - run: flutter build apk --debug --flavor development -t lib/main_development.dart
  - run: flutter build apk --debug --flavor production -t lib/main_production.dart
''');
  _writeText(root, 'android/app/build.gradle.kts', '''
namespace = "com.example.launchkit"
applicationId = "com.example.launchkit"
manifestPlaceholders["appName"] = "LaunchKit Dev"
manifestPlaceholders["appName"] = "LaunchKit"
''');
  _writeText(root, 'android/app/src/main/AndroidManifest.xml', '''
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
  <application android:label="LaunchKit Dev" />
</manifest>
''');
  _writeText(root, 'android/AppLabel.kt', '''
object AppLabel {
  const val appLabel = "LaunchKit"
}
''');
  _writeText(root, 'android/AppLabel.java', '''
final class AppLabel {
  static final String appLabel = "LaunchKit";
}
''');
  _writeText(
    root,
    'android/app/src/main/kotlin/com/example/launchkit/MainActivity.kt',
    'package com.example.launchkit\nclass MainActivity\n',
  );
  _writeText(root, 'ios/Flutter/Debug-development.xcconfig', '''
APP_DISPLAY_NAME = LaunchKit Dev
PRODUCT_BUNDLE_IDENTIFIER = com.example.launchkit.dev
''');
  _writeText(root, 'ios/Flutter/Debug-production.xcconfig', '''
APP_DISPLAY_NAME = LaunchKit
PRODUCT_BUNDLE_IDENTIFIER = com.example.launchkit
''');
  _writeText(root, 'ios/Runner.xcodeproj/project.pbxproj', '''
PRODUCT_BUNDLE_IDENTIFIER = com.example.launchkit.dev.RunnerTests;
PRODUCT_BUNDLE_IDENTIFIER = com.example.launchkit.RunnerTests;
PRODUCT_NAME = LaunchKit;
''');
  _writeText(root, '.git/config', 'secret git state');
  _writeText(root, '.dart_tool/cache', 'dart cache');
  _writeText(root, 'build/artifact', 'build output');
  _writeText(root, '.superpowers/sdd/brief.md', 'private planning state');
  _writeText(root, 'docs/superpowers/spec.md', 'planning document');
  _writeText(root, 'ios/Pods/cache', 'pod cache');
  _writeText(root, 'ios/.symlinks/plugin', 'pod symlink cache');
  _writeText(root, 'ios/Flutter/ephemeral/file', 'flutter ephemeral');
  _writeText(
    root,
    'ios/Flutter/Generated.xcconfig',
    'FLUTTER_APPLICATION_PATH=/private/source',
  );
  _writeText(
    root,
    'ios/Flutter/flutter_export_environment.sh',
    'export FLUTTER_APPLICATION_PATH=/private/source',
  );
  _writeText(root, 'android/local.properties', 'sdk.dir=/private/sdk');
  _writeText(root, '.flutter-plugins-dependencies', 'generated plugin state');
  final gradlew = File(_join(root.path, 'android/gradlew'));
  gradlew.writeAsStringSync('#!/usr/bin/env sh\n');
  if (!Platform.isWindows) {
    final chmod = Process.runSync('chmod', <String>['755', gradlew.path]);
    if (chmod.exitCode != 0) {
      throw StateError('Could not make fixture gradlew executable.');
    }
  }
  final binary = File(_join(root.path, 'assets/icon.bin'));
  binary.parent.createSync(recursive: true);
  binary.writeAsBytesSync(<int>[0, 255, 1, 254, 2, 253]);
}

void _writeText(Directory root, String relativePath, String contents) {
  final file = File(_join(root.path, relativePath));
  file.parent.createSync(recursive: true);
  file.writeAsStringSync(contents.trimLeft());
}

Map<String, String> _snapshot(Directory directory) {
  final snapshot = <String, String>{};
  final entities = directory.listSync(recursive: true, followLinks: false)
    ..sort((left, right) => left.path.compareTo(right.path));
  for (final entity in entities) {
    if (entity is File) {
      final relativePath = entity.path.substring(directory.path.length + 1);
      snapshot[relativePath] = base64Encode(entity.readAsBytesSync());
    }
  }
  return snapshot;
}

List<FileSystemEntity> _stagingDirectories(Directory parent) {
  return parent
      .listSync(followLinks: false)
      .where(
        (entity) =>
            _basename(
              entity.path,
            ).startsWith('.generated_app.launchkit-staging-') ||
            _basename(entity.path) == '.generated_app.launchkit-staging',
      )
      .toList();
}

String _basename(String path) => path.split(Platform.pathSeparator).last;

String _join(String root, String relativePath) {
  return <String>[
    root,
    ...relativePath.split('/'),
  ].join(Platform.pathSeparator);
}
