import 'dart:io';

import 'src/init_app_parser.dart';
import 'src/process_runner.dart';
import 'src/project_generator.dart';

typedef LineWriter = void Function(String line);

Future<void> main(List<String> arguments) async {
  exitCode = await runInitApp(arguments);
}

Future<int> runInitApp(
  List<String> arguments, {
  Directory? sourceDirectory,
  ProcessRunner? processRunner,
  LineWriter? writeOutput,
  LineWriter? writeError,
}) async {
  final source = sourceDirectory ?? _sourceDirectoryForScript();
  final output = writeOutput ?? stdout.writeln;
  final errorOutput = writeError ?? stderr.writeln;
  final parser = InitAppParser(sourceDirectory: source);

  try {
    final parsed = parser.parse(arguments);
    if (parsed.showHelp) {
      output(parsed.usage);
      return 0;
    }

    final options = parsed.options!;
    final generator = ProjectGenerator(
      sourceDirectory: source,
      processRunner: processRunner ?? const SystemProcessRunner(),
    );
    final result = await generator.generate(options);
    if (result.dryRun) {
      output('DRY RUN - validated plan; no files written or commands run.');
    }
    for (final operation in result.plan) {
      output(operation);
    }
    if (!result.dryRun) {
      output('Generated project at ${result.outputPath}');
    }
    return 0;
  } on InitAppUsageException catch (error) {
    errorOutput('Error: ${error.message}');
    errorOutput(InitAppParser.usage);
    return error.exitCode;
  } on ProjectGenerationException catch (error) {
    errorOutput('Error: ${error.message}');
    return 1;
  } catch (error) {
    errorOutput(
      'Error: initializer failed for source "${source.path}": $error',
    );
    return 1;
  }
}

Directory _sourceDirectoryForScript() {
  final script = File.fromUri(Platform.script).absolute;
  return script.parent.parent;
}
