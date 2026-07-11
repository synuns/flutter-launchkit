import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/init_app.dart' as cli;
import '../../tool/src/init_app_parser.dart';

void main() {
  late Directory sourceDirectory;
  late String outputPath;

  setUp(() {
    sourceDirectory = Directory.systemTemp.createTempSync(
      'launchkit_parser_source_',
    );
    outputPath = _unusedSiblingPath(sourceDirectory, 'generated_app');
  });

  tearDown(() {
    if (sourceDirectory.existsSync()) {
      sourceDirectory.deleteSync(recursive: true);
    }
    final output = Directory(outputPath);
    if (output.existsSync()) {
      output.deleteSync(recursive: true);
    }
  });

  InitAppParser parser() => InitAppParser(sourceDirectory: sourceDirectory);

  group('InitAppParser', () {
    test('parses and normalizes every supported option', () {
      final result = parser().parse(
        _validArguments(outputPath: outputPath, seedColor: '#006c4c'),
      );

      expect(result.showHelp, isFalse);
      final options = result.options!;
      expect(options.projectName, 'sample_utility');
      expect(options.displayName, 'Sample Utility');
      expect(options.organization, 'com.acme');
      expect(options.applicationId, 'com.acme.sampleutility');
      expect(options.outputPath, Directory(outputPath).absolute.path);
      expect(options.android, isTrue);
      expect(options.ios, isFalse);
      expect(options.firebase, isTrue);
      expect(options.admob, isFalse);
      expect(options.billing, isTrue);
      expect(options.localization, isFalse);
      expect(options.seedColor, '0xFF006C4C');
      expect(options.dryRun, isFalse);
    });

    test('accepts an explicit ARGB seed color', () {
      final result = parser().parse(
        _validArguments(outputPath: outputPath, seedColor: '0x7f123aBc'),
      );

      expect(result.options!.seedColor, '0x7F123ABC');
    });

    test('accepts dry-run as a valueless switch', () {
      final result = parser().parse(<String>[
        ..._validArguments(outputPath: outputPath),
        '--dry-run',
      ]);

      expect(result.options!.dryRun, isTrue);
    });

    test('returns help without requiring generation options', () {
      final result = parser().parse(const <String>['--help']);

      expect(result.showHelp, isTrue);
      expect(result.options, isNull);
      expect(result.usage, contains('dart run tool/init_app.dart'));
      expect(result.usage, contains('--project-name <snake_case>'));
    });

    for (final invalidName in <String>[
      'SampleUtility',
      'sample-utility',
      'sample__utility',
      '_sample',
      '9sample',
      'sample_',
    ]) {
      test('rejects non-snake-case project name "$invalidName"', () {
        expect(
          () => parser().parse(
            _validArguments(outputPath: outputPath, projectName: invalidName),
          ),
          throwsA(
            isA<InitAppUsageException>()
                .having((error) => error.exitCode, 'exitCode', 64)
                .having(
                  (error) => error.message,
                  'message',
                  allOf(contains('--project-name'), contains('snake_case')),
                ),
          ),
        );
      });
    }

    test('rejects a Dart reserved word as the project name', () {
      expect(
        () => parser().parse(
          _validArguments(outputPath: outputPath, projectName: 'class'),
        ),
        throwsA(
          isA<InitAppUsageException>().having(
            (error) => error.message,
            'message',
            allOf(contains('--project-name'), contains('reserved')),
          ),
        ),
      );
    });

    test('rejects a blank display name', () {
      expect(
        () => parser().parse(
          _validArguments(outputPath: outputPath, displayName: '   '),
        ),
        throwsA(
          isA<InitAppUsageException>().having(
            (error) => error.message,
            'message',
            allOf(contains('--display-name'), contains('non-blank')),
          ),
        ),
      );
    });

    test('rejects a multiline display name', () {
      expect(
        () => parser().parse(
          _validArguments(
            outputPath: outputPath,
            displayName: 'Line one\nLine two',
          ),
        ),
        throwsA(
          isA<InitAppUsageException>().having(
            (error) => error.message,
            'message',
            allOf(contains('--display-name'), contains('single line')),
          ),
        ),
      );
    });

    for (final displayName in <String>[
      '\nSample Utility',
      'Sample Utility\n',
      '\rSample Utility',
      'Sample Utility\r',
    ]) {
      test('rejects raw leading or trailing newline in display name', () {
        expect(
          () => parser().parse(
            _validArguments(outputPath: outputPath, displayName: displayName),
          ),
          throwsA(
            isA<InitAppUsageException>().having(
              (error) => error.message,
              'message',
              allOf(contains('--display-name'), contains('single line')),
            ),
          ),
        );
      });
    }

    for (final displayName in <String>[
      r'Sample $(HOME)',
      'Sample // injected',
      'Sample\u0000Utility',
    ]) {
      test('rejects display name unsafe for native configuration', () {
        expect(
          () => parser().parse(
            _validArguments(outputPath: outputPath, displayName: displayName),
          ),
          throwsA(
            isA<InitAppUsageException>().having(
              (error) => error.message,
              'message',
              allOf(contains('--display-name'), contains('native config')),
            ),
          ),
        );
      });
    }

    for (final invalidOrganization in <String>[
      'acme',
      'Com.acme',
      'com.acme-tools',
      'com..acme',
      'com.9acme',
    ]) {
      test(
        'rejects invalid reverse-domain organization "$invalidOrganization"',
        () {
          expect(
            () => parser().parse(
              _validArguments(
                outputPath: outputPath,
                organization: invalidOrganization,
              ),
            ),
            throwsA(
              isA<InitAppUsageException>().having(
                (error) => error.message,
                'message',
                allOf(contains('--organization'), contains('reverse-domain')),
              ),
            ),
          );
        },
      );
    }

    test('rejects an invalid reverse-domain application ID', () {
      expect(
        () => parser().parse(
          _validArguments(
            outputPath: outputPath,
            applicationId: 'com.acme.sample-utility',
          ),
        ),
        throwsA(
          isA<InitAppUsageException>().having(
            (error) => error.message,
            'message',
            allOf(contains('--application-id'), contains('reverse-domain')),
          ),
        ),
      );
    });

    test('requires the application ID to begin with the organization', () {
      expect(
        () => parser().parse(
          _validArguments(
            outputPath: outputPath,
            organization: 'com.acme',
            applicationId: 'com.other.sampleutility',
          ),
        ),
        throwsA(
          isA<InitAppUsageException>().having(
            (error) => error.message,
            'message',
            allOf(contains('--application-id'), contains('com.acme.')),
          ),
        ),
      );
    });

    test('rejects an existing output path', () {
      Directory(outputPath).createSync();

      expect(
        () => parser().parse(_validArguments(outputPath: outputPath)),
        throwsA(
          isA<InitAppUsageException>().having(
            (error) => error.message,
            'message',
            allOf(
              contains('--output'),
              contains(outputPath),
              contains('exist'),
            ),
          ),
        ),
      );
    });

    test('rejects an output path inside the source template', () {
      final nestedOutput =
          '${sourceDirectory.path}${Platform.pathSeparator}out';

      expect(
        () => parser().parse(_validArguments(outputPath: nestedOutput)),
        throwsA(
          isA<InitAppUsageException>().having(
            (error) => error.message,
            'message',
            allOf(contains('--output'), contains('outside')),
          ),
        ),
      );
    });

    test('requires at least one selected mobile platform', () {
      expect(
        () => parser().parse(
          _validArguments(
            outputPath: outputPath,
            android: 'false',
            ios: 'false',
          ),
        ),
        throwsA(
          isA<InitAppUsageException>().having(
            (error) => error.message,
            'message',
            allOf(contains('--android'), contains('--ios'), contains('true')),
          ),
        ),
      );
    });

    for (final reservedSegment in <String>['class', 'when', 'con', 'com1']) {
      test('rejects Android application ID segment "$reservedSegment"', () {
        expect(
          () => parser().parse(
            _validArguments(
              outputPath: outputPath,
              applicationId: 'com.acme.$reservedSegment',
            ),
          ),
          throwsA(
            isA<InitAppUsageException>().having(
              (error) => error.message,
              'message',
              allOf(
                contains('--application-id'),
                contains(reservedSegment),
                contains('Android'),
              ),
            ),
          ),
        );
      });
    }

    test('allows an iOS-only bundle ID that is reserved only by Android', () {
      final result = parser().parse(
        _validArguments(
          outputPath: outputPath,
          applicationId: 'com.acme.class',
          android: 'false',
          ios: 'true',
        ),
      );

      expect(result.options!.applicationId, 'com.acme.class');
    });

    for (final invalidBoolean in <String>['TRUE', 'False', 'yes', '1', '']) {
      test('rejects non-exact boolean "$invalidBoolean"', () {
        expect(
          () => parser().parse(
            _validArguments(outputPath: outputPath, firebase: invalidBoolean),
          ),
          throwsA(
            isA<InitAppUsageException>().having(
              (error) => error.message,
              'message',
              allOf(contains('--firebase'), contains('true or false')),
            ),
          ),
        );
      });
    }

    for (final invalidColor in <String>[
      '006C4C',
      '#006C4',
      '#GG6C4C',
      '0x006C4C',
      '0XFF006C4C',
    ]) {
      test('rejects unsupported seed color "$invalidColor"', () {
        expect(
          () => parser().parse(
            _validArguments(outputPath: outputPath, seedColor: invalidColor),
          ),
          throwsA(
            isA<InitAppUsageException>().having(
              (error) => error.message,
              'message',
              allOf(
                contains('--seed-color'),
                contains('#RRGGBB'),
                contains('0xAARRGGBB'),
              ),
            ),
          ),
        );
      });
    }

    test('rejects an unknown option', () {
      expect(
        () => parser().parse(<String>[
          ..._validArguments(outputPath: outputPath),
          '--mystery',
          'value',
        ]),
        throwsA(
          isA<InitAppUsageException>().having(
            (error) => error.message,
            'message',
            allOf(contains('--mystery'), contains('Unknown option')),
          ),
        ),
      );
    });

    test('rejects a missing option value', () {
      final arguments = _validArguments(outputPath: outputPath);
      arguments
        ..removeLast()
        ..removeLast()
        ..add('--seed-color');

      expect(
        () => parser().parse(arguments),
        throwsA(
          isA<InitAppUsageException>().having(
            (error) => error.message,
            'message',
            allOf(contains('--seed-color'), contains('requires a value')),
          ),
        ),
      );
    });

    test('rejects a missing required option', () {
      final arguments = _validArguments(outputPath: outputPath);
      final optionIndex = arguments.indexOf('--organization');
      arguments.removeRange(optionIndex, optionIndex + 2);

      expect(
        () => parser().parse(arguments),
        throwsA(
          isA<InitAppUsageException>().having(
            (error) => error.message,
            'message',
            allOf(contains('--organization'), contains('required')),
          ),
        ),
      );
    });

    test('rejects a duplicate option', () {
      expect(
        () => parser().parse(<String>[
          ..._validArguments(outputPath: outputPath),
          '--project-name',
          'another_name',
        ]),
        throwsA(
          isA<InitAppUsageException>().having(
            (error) => error.message,
            'message',
            allOf(contains('--project-name'), contains('once')),
          ),
        ),
      );
    });
  });

  group('initializer CLI', () {
    test('prints help and returns exit code zero', () async {
      final output = <String>[];
      final errors = <String>[];

      final code = await cli.runInitApp(
        const <String>['--help'],
        sourceDirectory: sourceDirectory,
        writeOutput: output.add,
        writeError: errors.add,
      );

      expect(code, 0);
      expect(output.join('\n'), contains('dart run tool/init_app.dart'));
      expect(errors, isEmpty);
    });

    test('prints usage validation errors and returns exit code 64', () async {
      final output = <String>[];
      final errors = <String>[];

      final code = await cli.runInitApp(
        const <String>['--unknown'],
        sourceDirectory: sourceDirectory,
        writeOutput: output.add,
        writeError: errors.add,
      );

      expect(code, 64);
      expect(output, isEmpty);
      expect(errors.join('\n'), contains('Unknown option "--unknown"'));
      expect(errors.join('\n'), contains('dart run tool/init_app.dart'));
    });

    test('prints generator path errors and returns exit code one', () async {
      final output = <String>[];
      final errors = <String>[];

      final code = await cli.runInitApp(
        <String>[..._validArguments(outputPath: outputPath), '--dry-run'],
        sourceDirectory: sourceDirectory,
        writeOutput: output.add,
        writeError: errors.add,
      );

      expect(code, 1);
      expect(output, isEmpty);
      expect(errors.join('\n'), contains('pubspec.yaml'));
      expect(errors.join('\n'), contains('required file is missing'));
      expect(Directory(outputPath).existsSync(), isFalse);
    });
  });
}

List<String> _validArguments({
  required String outputPath,
  String projectName = 'sample_utility',
  String displayName = 'Sample Utility',
  String organization = 'com.acme',
  String applicationId = 'com.acme.sampleutility',
  String android = 'true',
  String ios = 'false',
  String firebase = 'true',
  String admob = 'false',
  String billing = 'true',
  String localization = 'false',
  String seedColor = '#006C4C',
}) {
  return <String>[
    '--project-name',
    projectName,
    '--display-name',
    displayName,
    '--organization',
    organization,
    '--application-id',
    applicationId,
    '--output',
    outputPath,
    '--android',
    android,
    '--ios',
    ios,
    '--firebase',
    firebase,
    '--admob',
    admob,
    '--billing',
    billing,
    '--localization',
    localization,
    '--seed-color',
    seedColor,
  ];
}

String _unusedSiblingPath(Directory source, String name) {
  return '${source.parent.path}${Platform.pathSeparator}'
      '${name}_${DateTime.now().microsecondsSinceEpoch}';
}
