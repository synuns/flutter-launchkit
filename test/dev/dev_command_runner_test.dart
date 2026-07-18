import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../dev/src/dev_command_runner.dart';

void main() {
  late Directory sandbox;
  late List<String> output;
  late List<String> errors;

  setUp(() {
    sandbox = Directory.systemTemp.createTempSync('launchkit_dev_runner_test_');
    output = <String>[];
    errors = <String>[];
  });

  tearDown(() {
    if (sandbox.existsSync()) {
      sandbox.deleteSync(recursive: true);
    }
  });

  test('verify runs one canonical quality gate in fail-fast order', () async {
    final executor = _RecordingExecutor();
    final runner = DevCommandRunner(
      root: sandbox,
      executor: executor,
      writeOutput: output.add,
      writeError: errors.add,
    );

    final exitCode = await runner.run(const <String>['verify']);

    expect(exitCode, 0);
    expect(errors, isEmpty);
    expect(executor.commands, <String>[
      'flutter pub get',
      'flutter gen-l10n',
      'dart format --output=none --set-exit-if-changed .',
      'flutter analyze --fatal-infos --fatal-warnings',
      'flutter test',
    ]);
    expect(executor.workingDirectories, everyElement(sandbox.absolute.path));
  });

  test(
    'verify stops at first failing command and returns its exit code',
    () async {
      final executor = _RecordingExecutor(failureIndex: 2, failureExitCode: 17);
      final runner = DevCommandRunner(
        root: sandbox,
        executor: executor,
        writeOutput: output.add,
        writeError: errors.add,
      );

      final exitCode = await runner.run(const <String>['verify']);

      expect(exitCode, 17);
      expect(executor.commands, hasLength(3));
      expect(errors.join('\n'), contains('dart format'));
    },
  );

  test('doctor rejects Flutter version different from .fvmrc', () async {
    File(
      '${sandbox.path}/.fvmrc',
    ).writeAsStringSync(jsonEncode(<String, Object>{'flutter': '3.44.4'}));
    final executor = _RecordingExecutor(
      results: <DevProcessResult>[
        DevProcessResult(
          exitCode: 0,
          stdout: jsonEncode(<String, Object>{
            'frameworkVersion': '3.44.1',
            'dartSdkVersion': '3.12.1',
          }),
          stderr: '',
        ),
      ],
    );
    final runner = DevCommandRunner(
      root: sandbox,
      executor: executor,
      writeOutput: output.add,
      writeError: errors.add,
    );

    final exitCode = await runner.run(const <String>['doctor']);

    expect(exitCode, isNonZero);
    expect(executor.commands, <String>['flutter --version --machine']);
    expect(errors.join('\n'), contains('expected 3.44.4'));
    expect(errors.join('\n'), contains('found 3.44.1'));
  });

  test('smoke forwards an optional device to integration_test', () async {
    final executor = _RecordingExecutor();
    final runner = DevCommandRunner(
      root: sandbox,
      executor: executor,
      writeOutput: output.add,
      writeError: errors.add,
    );

    final exitCode = await runner.run(const <String>[
      'smoke',
      '--device',
      'emulator-5554',
    ]);

    expect(exitCode, 0);
    expect(executor.commands, <String>[
      'flutter test integration_test/app_smoke_test.dart '
          '--flavor development -d emulator-5554',
    ]);
  });
}

final class _RecordingExecutor implements DevProcessExecutor {
  _RecordingExecutor({
    this.failureIndex,
    this.failureExitCode = 1,
    this.results = const <DevProcessResult>[],
  });

  final int? failureIndex;
  final int failureExitCode;
  final List<DevProcessResult> results;
  final List<String> commands = <String>[];
  final List<String> workingDirectories = <String>[];

  @override
  Future<DevProcessResult> run(
    String executable,
    List<String> arguments, {
    required Directory workingDirectory,
  }) async {
    final index = commands.length;
    commands.add(<String>[executable, ...arguments].join(' '));
    workingDirectories.add(workingDirectory.absolute.path);
    if (failureIndex == index) {
      return DevProcessResult(
        exitCode: failureExitCode,
        stdout: '',
        stderr: 'intentional failure',
      );
    }
    if (index < results.length) {
      return results[index];
    }
    return const DevProcessResult(exitCode: 0, stdout: '', stderr: '');
  }
}
