import 'dart:io';

final class InitAppOptions {
  const InitAppOptions({
    required this.projectName,
    required this.displayName,
    required this.organization,
    required this.applicationId,
    required this.outputPath,
    required this.android,
    required this.ios,
    required this.firebase,
    required this.admob,
    required this.billing,
    required this.localization,
    required this.seedColor,
    required this.dryRun,
  });

  final String projectName;
  final String displayName;
  final String organization;
  final String applicationId;
  final String outputPath;
  final bool android;
  final bool ios;
  final bool firebase;
  final bool admob;
  final bool billing;
  final bool localization;
  final String seedColor;
  final bool dryRun;

  Directory get outputDirectory => Directory(outputPath);

  String get developmentApplicationId => '$applicationId.dev';

  String get developmentDisplayName => '$displayName Dev';

  String get dartIdentifierPrefix => projectName
      .split('_')
      .map((segment) => '${segment[0].toUpperCase()}${segment.substring(1)}')
      .join();
}
