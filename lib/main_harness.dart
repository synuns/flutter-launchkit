import 'package:flutter/material.dart';
import 'package:launchkit/harness/harness_app.dart';
import 'package:launchkit/harness/harness_scenario.dart';

const String _scenarioName = String.fromEnvironment(
  'LAUNCHKIT_HARNESS_SCENARIO',
  defaultValue: 'ready',
);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(LaunchKitHarnessApp(scenario: HarnessScenario.parse(_scenarioName)));
}
