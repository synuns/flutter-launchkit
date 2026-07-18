import 'dart:io';

import 'src/dev_command_runner.dart';

Future<void> main(List<String> arguments) async {
  exitCode = await DevCommandRunner(root: Directory.current).run(arguments);
}
