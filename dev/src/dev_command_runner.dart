import 'dart:convert';
import 'dart:io';

import 'release_check.dart';

typedef DevLineWriter = void Function(String line);

abstract interface class DevProcessExecutor {
  Future<DevProcessResult> run(
    String executable,
    List<String> arguments, {
    required Directory workingDirectory,
  });
}

final class DevProcessResult {
  const DevProcessResult({
    required this.exitCode,
    required this.stdout,
    required this.stderr,
  });

  final int exitCode;
  final String stdout;
  final String stderr;
}

final class SystemDevProcessExecutor implements DevProcessExecutor {
  const SystemDevProcessExecutor();

  @override
  Future<DevProcessResult> run(
    String executable,
    List<String> arguments, {
    required Directory workingDirectory,
  }) async {
    final result = await Process.run(
      executable,
      arguments,
      workingDirectory: workingDirectory.absolute.path,
      runInShell: Platform.isWindows,
    );
    return DevProcessResult(
      exitCode: result.exitCode,
      stdout: result.stdout.toString(),
      stderr: result.stderr.toString(),
    );
  }
}

final class DevCommandRunner {
  DevCommandRunner({
    required Directory root,
    this.executor = const SystemDevProcessExecutor(),
    DevLineWriter? writeOutput,
    DevLineWriter? writeError,
  }) : root = root.absolute,
       _writeOutput = writeOutput ?? stdout.writeln,
       _writeError = writeError ?? stderr.writeln;

  static const String usage = '''
LaunchKit development harness.

Usage:
  dart run dev/launchkit.dart doctor
  dart run dev/launchkit.dart verify
  dart run dev/launchkit.dart smoke [--device <device-id>]
  dart run dev/launchkit.dart release-check
''';

  final Directory root;
  final DevProcessExecutor executor;
  final DevLineWriter _writeOutput;
  final DevLineWriter _writeError;

  Future<int> run(List<String> arguments) async {
    if (arguments.isEmpty || arguments.singleOrNull == '--help') {
      _writeOutput(usage);
      return arguments.isEmpty ? 64 : 0;
    }

    return switch (arguments.first) {
      'doctor' when arguments.length == 1 => _doctor(),
      'verify' when arguments.length == 1 => _runCommands(_verifyCommands),
      'smoke' => _smoke(arguments.skip(1).toList(growable: false)),
      'release-check' when arguments.length == 1 => _releaseCheck(),
      _ => _usageError('Unknown or malformed command: ${arguments.join(' ')}'),
    };
  }

  static const List<_DevCommand> _verifyCommands = <_DevCommand>[
    _DevCommand('flutter', <String>['pub', 'get']),
    _DevCommand('flutter', <String>['gen-l10n']),
    _DevCommand('dart', <String>[
      'format',
      '--output=none',
      '--set-exit-if-changed',
      '.',
    ]),
    _DevCommand('flutter', <String>[
      'analyze',
      '--fatal-infos',
      '--fatal-warnings',
    ]),
    _DevCommand('flutter', <String>['test']),
  ];

  Future<int> _doctor() async {
    final fvmFile = File('${root.path}${Platform.pathSeparator}.fvmrc');
    if (!fvmFile.existsSync()) {
      return _error('Missing .fvmrc. Toolchain version is not pinned.');
    }

    late final String expectedVersion;
    try {
      final config =
          jsonDecode(fvmFile.readAsStringSync()) as Map<String, Object?>;
      expectedVersion = config['flutter'] as String;
    } on Object catch (error) {
      return _error('Invalid .fvmrc: $error');
    }

    final result = await executor.run('flutter', const <String>[
      '--version',
      '--machine',
    ], workingDirectory: root);
    if (result.exitCode != 0) {
      return _processFailure(
        const _DevCommand('flutter', <String>['--version', '--machine']),
        result,
      );
    }

    late final Map<String, Object?> version;
    try {
      version = jsonDecode(result.stdout) as Map<String, Object?>;
    } on Object catch (error) {
      return _error('Could not parse flutter --version --machine: $error');
    }
    final actualVersion = version['frameworkVersion'];
    if (actualVersion != expectedVersion) {
      return _error(
        'Flutter version mismatch: expected $expectedVersion, '
        'found $actualVersion. Run through FVM or install pinned Flutter.',
      );
    }
    _writeOutput(
      'Toolchain OK: Flutter $actualVersion, Dart ${version['dartSdkVersion']}.',
    );
    return 0;
  }

  Future<int> _smoke(List<String> arguments) {
    final commandArguments = <String>[
      'test',
      'integration_test/app_smoke_test.dart',
      '--flavor',
      'development',
    ];
    if (arguments.isNotEmpty) {
      if (arguments.length != 2 || arguments.first != '--device') {
        return Future<int>.value(
          _usageError('smoke accepts only --device <device-id>.'),
        );
      }
      commandArguments.addAll(<String>['-d', arguments.last]);
    }
    return _runCommands(<_DevCommand>[
      _DevCommand('flutter', commandArguments),
    ]);
  }

  int _releaseCheck() {
    final report = ReleaseChecker(root: root).run();
    for (final issue in report.blockers) {
      _writeError('[BLOCKER] ${issue.code}: ${issue.message}');
    }
    for (final issue in report.manualChecks) {
      _writeOutput('[MANUAL] ${issue.code}: ${issue.message}');
    }
    if (!report.isReady) {
      _writeError(
        'Release check failed with ${report.blockers.length} blocker(s).',
      );
      return 1;
    }
    _writeOutput(
      'Release check has no automated blockers. Complete manual gates.',
    );
    return 0;
  }

  Future<int> _runCommands(List<_DevCommand> commands) async {
    for (final command in commands) {
      _writeOutput('RUN ${command.commandLine}');
      final result = await executor.run(
        command.executable,
        command.arguments,
        workingDirectory: root,
      );
      if (result.exitCode != 0) {
        return _processFailure(command, result);
      }
      if (result.stdout.trim().isNotEmpty) {
        _writeOutput(result.stdout.trim());
      }
    }
    return 0;
  }

  int _processFailure(_DevCommand command, DevProcessResult result) {
    _writeError('Command failed (${result.exitCode}): ${command.commandLine}');
    if (result.stdout.trim().isNotEmpty) {
      _writeError(result.stdout.trim());
    }
    if (result.stderr.trim().isNotEmpty) {
      _writeError(result.stderr.trim());
    }
    return result.exitCode == 0 ? 1 : result.exitCode;
  }

  int _usageError(String message) {
    _writeError(message);
    _writeError(usage);
    return 64;
  }

  int _error(String message) {
    _writeError(message);
    return 1;
  }
}

final class _DevCommand {
  const _DevCommand(this.executable, this.arguments);

  final String executable;
  final List<String> arguments;

  String get commandLine => <String>[executable, ...arguments].join(' ');
}

extension<T> on List<T> {
  T? get singleOrNull => length == 1 ? single : null;
}
