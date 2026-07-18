import 'dart:convert';
import 'dart:io';

import 'atomic_directory_publisher.dart';
import 'init_app_options.dart';
import 'process_runner.dart';

final class ProjectGenerationException implements Exception {
  const ProjectGenerationException(this.message);

  final String message;

  @override
  String toString() => message;
}

final class GenerationResult {
  const GenerationResult({
    required this.plan,
    required this.dryRun,
    required this.outputPath,
  });

  final List<String> plan;
  final bool dryRun;
  final String outputPath;
}

final class ProjectGenerator {
  ProjectGenerator({
    required Directory sourceDirectory,
    required this.processRunner,
    this.beforeAtomicPublish,
  }) : _sourceDirectory = sourceDirectory.absolute;

  static const String _templateProjectName = 'launchkit';
  static const String _templateDisplayName = 'LaunchKit';
  static const String _templateLocalizedDisplayName = '런치킷';
  static const String _templateOrganization = 'com.example';
  static const String _templateApplicationId = 'com.example.launchkit';
  static const String _templateSeedColor = '0xFF3559E0';
  static const String _applicationPathSentinel =
      '__LK_GENERATOR_APPLICATION_PATH_8F1D__';
  static const String _developmentApplicationIdSentinel =
      '__LK_GENERATOR_DEVELOPMENT_APPLICATION_ID_8F1D__';
  static const String _applicationIdSentinel =
      '__LK_GENERATOR_APPLICATION_ID_8F1D__';
  static const String _organizationSentinel =
      '__LK_GENERATOR_ORGANIZATION_8F1D__';
  static const String _premiumProductSentinel =
      '__LK_GENERATOR_PREMIUM_PRODUCT_8F1D__';
  static const String _projectNameSentinel =
      '__LK_GENERATOR_PROJECT_NAME_8F1D__';
  static const String _definePrefixSentinel =
      '__LK_GENERATOR_DEFINE_PREFIX_8F1D__';

  final Directory _sourceDirectory;
  final ProcessRunner processRunner;

  /// Deterministic race-window seam used by publication regression tests.
  final void Function(Directory staging, Directory target)? beforeAtomicPublish;

  Future<GenerationResult> generate(InitAppOptions options) async {
    final target = Directory(_normalizedAbsolutePath(options.outputPath));

    _validateDestination(options, target);
    _preflightSourceTree();
    _validateSourceInventory();
    final plan = List<String>.unmodifiable(_buildPlan(options, target));
    if (options.dryRun) {
      return GenerationResult(
        plan: plan,
        dryRun: true,
        outputPath: target.path,
      );
    }

    Directory? staging;
    try {
      target.parent.createSync(recursive: true);
      final ownedStaging = target.parent.createTempSync(
        '.${_basename(target.path)}.launchkit-staging-',
      );
      staging = ownedStaging;

      _copyTemplate(ownedStaging);
      _transformTextFiles(ownedStaging, options);
      _configureHarnessManifest(ownedStaging, options);
      _configureEntrypoints(ownedStaging, options);
      _configureCi(ownedStaging, options);
      _configureGeneratedDocumentation(ownedStaging, options);
      _updateFlutterMetadata(ownedStaging, options);
      _removeUnselectedPlatforms(ownedStaging, options);
      if (options.android) {
        _relocateAndroidActivity(ownedStaging, options);
      }

      for (final command in _commands(options)) {
        await _runCommand(command, ownedStaging);
      }
      _cleanGeneratedArtifacts(ownedStaging);

      _publishWithoutOverwrite(ownedStaging, target);
      staging = null;
      return GenerationResult(
        plan: plan,
        dryRun: false,
        outputPath: target.path,
      );
    } on ProjectGenerationException {
      rethrow;
    } catch (error) {
      throw ProjectGenerationException(
        'Generation failed for staging path '
        '"${staging?.path ?? target.parent.path}": $error',
      );
    } finally {
      if (staging != null && staging.existsSync()) {
        try {
          staging.deleteSync(recursive: true);
        } on FileSystemException {
          // Preserve the original error. Cleanup is deliberately limited to the
          // staging directory created by this invocation.
        }
      }
    }
  }

  void _validateDestination(InitAppOptions options, Directory target) {
    if (!options.android && !options.ios) {
      throw const ProjectGenerationException(
        'At least one of android or ios must be selected.',
      );
    }
    if (!_sourceDirectory.existsSync()) {
      throw ProjectGenerationException(
        'Source template path "${_sourceDirectory.path}" does not exist.',
      );
    }
    if (FileSystemEntity.typeSync(target.path, followLinks: false) !=
        FileSystemEntityType.notFound) {
      throw ProjectGenerationException(
        'Output target "${target.path}" already exists.',
      );
    }
    final invalidAncestor = _nonDirectoryExistingAncestor(target.parent);
    if (invalidAncestor != null) {
      throw ProjectGenerationException(
        'Output target "${target.path}" cannot be created because existing '
        'ancestor "$invalidAncestor" is not a directory.',
      );
    }
    final canonicalSource = _canonicalExistingPath(_sourceDirectory.path);
    final canonicalTarget = _canonicalPathForPotentiallyMissing(target.path);
    if (_isSameOrDescendant(canonicalTarget, canonicalSource)) {
      throw ProjectGenerationException(
        'Output target "${target.path}" must be outside source template '
        '"$canonicalSource".',
      );
    }
  }

  void _preflightSourceTree() {
    late final List<FileSystemEntity> entities;
    try {
      entities = _sourceDirectory.listSync(recursive: true, followLinks: false)
        ..sort((left, right) => left.path.compareTo(right.path));
    } on FileSystemException catch (error) {
      throw ProjectGenerationException(
        'Source preflight could not enumerate "${_sourceDirectory.path}": '
        '$error',
      );
    }

    for (final entity in entities) {
      final relativePath = _relativePath(
        _sourceDirectory,
        entity.path,
      ).replaceAll(Platform.pathSeparator, '/');
      if (_isExcluded(relativePath)) {
        continue;
      }
      if (entity is Link) {
        throw ProjectGenerationException(
          'Source preflight rejected symbolic link "$relativePath". Links '
          'cannot be copied transactionally.',
        );
      }
      if (entity is Directory) {
        continue;
      }
      if (entity is! File) {
        throw ProjectGenerationException(
          'Source preflight rejected unsupported entity "$relativePath".',
        );
      }

      late final List<int> bytes;
      try {
        bytes = entity.readAsBytesSync();
      } on FileSystemException catch (error) {
        throw ProjectGenerationException(
          'Source preflight could not read "$relativePath": $error',
        );
      }
      final transformable = _isTransformableText(relativePath);
      if (transformable && bytes.contains(0)) {
        throw ProjectGenerationException(
          'Source preflight rejected NUL-containing text file '
          '"$relativePath".',
        );
      }
      late final String contents;
      try {
        contents = utf8.decode(bytes);
      } on FormatException {
        if (!transformable) {
          continue;
        }
        throw ProjectGenerationException(
          'Source preflight rejected invalid UTF-8 text file '
          '"$relativePath".',
        );
      }
      final sensitiveContent = _sensitiveContentDescription(contents);
      if (sensitiveContent != null) {
        throw ProjectGenerationException(
          'Source preflight rejected $sensitiveContent in "$relativePath". '
          'Use a documented placeholder or ignored local configuration.',
        );
      }
      if (!transformable) {
        continue;
      }
      if (relativePath.toLowerCase().endsWith('.md')) {
        _validateTemplateOnlyBlocks(contents, relativePath);
      }
      if (contents.contains(_templateDisplayName) &&
          !_supportsDisplayReplacement(relativePath)) {
        throw ProjectGenerationException(
          'Source preflight found display-name marker '
          '"$_templateDisplayName" in unsupported text format '
          '"$relativePath".',
        );
      }
    }
  }

  void _validateSourceInventory() {
    final markers = <_SourceMarker>[
      _SourceMarker('pubspec.yaml', 'name: $_templateProjectName'),
      const _SourceMarker('.metadata', '- platform: android'),
      const _SourceMarker('.metadata', '- platform: ios'),
      _SourceMarker(
        'lib/app/config/app_config.dart',
        "String displayName = '$_templateDisplayName Dev'",
      ),
      _SourceMarker(
        'lib/app/config/app_config.dart',
        "String applicationId = '$_templateApplicationId.dev'",
      ),
      _SourceMarker(
        'lib/app/config/app_config.dart',
        "String displayName = '$_templateDisplayName'",
      ),
      _SourceMarker(
        'lib/app/config/app_config.dart',
        "String applicationId = '$_templateApplicationId'",
      ),
      _SourceMarker('lib/app/theme/app_colors.dart', _templateSeedColor),
      const _SourceMarker(
        'lib/main_development.dart',
        'AppConfig.development()',
      ),
      const _SourceMarker(
        'lib/main_production.dart',
        'bool localizationEnabled = true,',
      ),
      const _SourceMarker(
        'lib/main_production.dart',
        'LAUNCHKIT_FIREBASE_ENABLED',
      ),
      _SourceMarker(
        'android/app/build.gradle.kts',
        'namespace = "$_templateApplicationId"',
      ),
      _SourceMarker(
        'android/app/build.gradle.kts',
        'applicationId = "$_templateApplicationId"',
      ),
      _SourceMarker(
        'android/app/src/main/kotlin/'
            '${_templateApplicationId.replaceAll('.', '/')}/MainActivity.kt',
        'package $_templateApplicationId',
      ),
      _SourceMarker(
        'ios/Flutter/Debug-development.xcconfig',
        '$_templateApplicationId.dev',
      ),
      _SourceMarker(
        'ios/Flutter/Debug-production.xcconfig',
        _templateApplicationId,
      ),
      const _SourceMarker('l10n.yaml', 'arb-dir:'),
      _SourceMarker(
        'lib/l10n/app_en.arb',
        _templateDisplayName,
        expectedCount: null,
      ),
      _SourceMarker(
        'lib/l10n/app_ko.arb',
        _templateLocalizedDisplayName,
        expectedCount: null,
      ),
      _SourceMarker(
        'lib/l10n/generated/app_localizations.dart',
        _templateDisplayName,
        expectedCount: null,
      ),
      const _SourceMarker('tool/init_app.dart', 'main(List<String> arguments)'),
      const _SourceMarker('.fvmrc', '"flutter": "3.44.4"'),
      const _SourceMarker('.launchkit.json', '"schemaVersion": 1'),
      const _SourceMarker('AGENTS.md', '# LaunchKit agent guide'),
      const _SourceMarker(
        'dev/launchkit.dart',
        "import 'src/dev_command_runner.dart';",
      ),
      const _SourceMarker(
        'lib/main_harness.dart',
        'LAUNCHKIT_HARNESS_SCENARIO',
      ),
      const _SourceMarker(
        'test/support/launchkit_test_harness.dart',
        'final class LaunchKitTestHarness',
      ),
      const _SourceMarker(
        'integration_test/app_smoke_test.dart',
        'IntegrationTestWidgetsFlutterBinding.ensureInitialized()',
      ),
      const _SourceMarker(
        'README.md',
        '<!-- template-only:start -->',
        expectedCount: null,
      ),
      const _SourceMarker(
        'README.md',
        '<!-- template-only:end -->',
        expectedCount: null,
      ),
      const _SourceMarker('README.md', '<!-- generated-app-options -->'),
      const _SourceMarker('README.md', '<!-- platform-android:start -->'),
      const _SourceMarker('README.md', '<!-- platform-android:end -->'),
      const _SourceMarker('README.md', '<!-- platform-ios:start -->'),
      const _SourceMarker('README.md', '<!-- platform-ios:end -->'),
      const _SourceMarker('CONTRIBUTING.md', '<!-- template-only:start -->'),
      const _SourceMarker('CONTRIBUTING.md', '<!-- template-only:end -->'),
      const _SourceMarker(
        '.github/workflows/ci.yml',
        'flutter build apk --debug --flavor development '
            '-t lib/main_development.dart',
      ),
      const _SourceMarker(
        '.github/workflows/ci.yml',
        'flutter build apk --debug --flavor production '
            '-t lib/main_production.dart',
      ),
      const _SourceMarker('pubspec.yaml', '  ffi: ^2.2.0'),
    ];

    for (final marker in markers) {
      final file = File(_join(_sourceDirectory.path, marker.relativePath));
      if (!file.existsSync()) {
        throw ProjectGenerationException(
          'Source marker validation failed at "${marker.relativePath}": '
          'required file is missing.',
        );
      }
      late final String contents;
      try {
        contents = utf8.decode(file.readAsBytesSync());
      } on FormatException {
        throw ProjectGenerationException(
          'Source marker validation failed at "${marker.relativePath}": '
          'required text file is not valid UTF-8.',
        );
      }
      final count = _occurrenceCount(contents, marker.text);
      if (marker.expectedCount == null
          ? count < 1
          : count != marker.expectedCount) {
        final expectedDescription = marker.expectedCount == null
            ? 'at least 1 occurrence'
            : '${marker.expectedCount} occurrence(s)';
        throw ProjectGenerationException(
          'Source marker validation failed at "${marker.relativePath}": '
          'expected $expectedDescription of '
          '"${marker.text}", found $count.',
        );
      }
    }
  }

  List<String> _buildPlan(InitAppOptions options, Directory target) {
    final plan = <String>[
      'VALIDATE source marker inventory at ${_sourceDirectory.path}',
      'COPY template into owned sibling staging directory',
      'EXCLUDE VCS, caches, build output, secrets, signing material, private '
          'planning files, Pods, native user state, and ephemeral files',
      'REPLACE package $_templateProjectName -> ${options.projectName}',
      'REPLACE Dart identifier prefix $_templateDisplayName -> '
          '${options.dartIdentifierPrefix}',
      'REPLACE Dart define prefix LAUNCHKIT_ -> '
          '${options.projectName.toUpperCase()}_',
      'REPLACE application ID $_templateApplicationId -> '
          '${options.applicationId}',
      'REPLACE organization $_templateOrganization -> '
          '${options.organization}',
      'REPLACE display name $_templateDisplayName -> ${options.displayName}',
      'REPLACE brand color $_templateSeedColor -> ${options.seedColor}',
      'CONFIGURE development integrations: '
          'firebase=${options.firebase}, admob=${options.admob}, '
          'billing=${options.billing}',
      'CONFIGURE .launchkit.json platform and integration manifest',
      if (options.android) 'KEEP android/' else 'REMOVE android/',
      if (options.ios) 'KEEP ios/' else 'REMOVE ios/',
      if (!options.android) 'REMOVE Android APK build from CI',
      if (options.localization)
        'GENERATE localization from retained ARB scaffold'
      else
        'DISABLE user-selectable localization; keep compile-time strings',
      ..._commands(options).map((command) => 'RUN ${command.commandLine}'),
      'CLEAN transient validation artifacts from staging',
      'ATOMIC NO-REPLACE RENAME staging directory -> ${target.path}',
    ];
    return plan;
  }

  void _copyTemplate(Directory staging) {
    final entities = _sourceDirectory.listSync(
      recursive: true,
      followLinks: false,
    )..sort((left, right) => left.path.compareTo(right.path));

    for (final entity in entities) {
      final relativePath = _relativePath(_sourceDirectory, entity.path);
      if (_isExcluded(relativePath)) {
        continue;
      }
      final destination = _entityAt(staging, relativePath);
      if (entity is Directory) {
        Directory(destination).createSync(recursive: true);
      } else if (entity is File) {
        final destinationFile = File(destination);
        destinationFile.parent.createSync(recursive: true);
        entity.copySync(destinationFile.path);
      } else if (entity is Link) {
        throw ProjectGenerationException(
          'Cannot safely copy symbolic link "$relativePath" from source '
          'template "${_sourceDirectory.path}".',
        );
      }
    }
  }

  bool _isExcluded(String relativePath) {
    final normalized = relativePath.replaceAll(Platform.pathSeparator, '/');
    final segments = normalized.split('/');
    final lowerSegments = segments.map((segment) => segment.toLowerCase());
    if (segments.isEmpty) {
      return false;
    }
    final basename = segments.last;
    final lowerBasename = basename.toLowerCase();
    final lowerNormalized = normalized.toLowerCase();
    if (lowerSegments.any(
      <String>{
        '.git',
        '.dart_tool',
        '.pub',
        '.pub-cache',
        '.vscode',
        'build',
        'coverage',
        '.superpowers',
        '.idea',
        '.gradle',
        '.cxx',
        'pods',
        '.symlinks',
        'ephemeral',
        'xcuserdata',
        'deriveddata',
      }.contains,
    )) {
      return true;
    }
    if (<String>{
      '.flutter-plugins',
      '.flutter-plugins-dependencies',
      '.packages',
      '.DS_Store',
    }.contains(basename)) {
      return true;
    }
    if (<String>{
      'android/local.properties',
      'ios/Flutter/Generated.xcconfig',
      'ios/Flutter/flutter_export_environment.sh',
    }.contains(normalized)) {
      return true;
    }
    if (lowerBasename.endsWith('.iml') ||
        lowerBasename.endsWith('.xcuserstate') ||
        lowerBasename.startsWith('generatedpluginregistrant.')) {
      return true;
    }
    if (normalized == 'docs/superpowers' ||
        normalized.startsWith('docs/superpowers/')) {
      return true;
    }
    if (normalized == 'tool' || normalized.startsWith('tool/')) {
      return true;
    }
    if (normalized == 'test/tool' || normalized.startsWith('test/tool/')) {
      return true;
    }
    if (RegExp(r'^task-\d+-(?:report|review)\.md$').hasMatch(lowerBasename)) {
      return true;
    }
    if (_isSensitivePath(lowerNormalized, lowerBasename)) {
      return true;
    }
    return false;
  }

  void _transformTextFiles(Directory staging, InitAppOptions options) {
    final files =
        staging
            .listSync(recursive: true, followLinks: false)
            .whereType<File>()
            .toList()
          ..sort((left, right) => left.path.compareTo(right.path));

    for (final file in files) {
      final relativePath = _relativePath(
        staging,
        file.path,
      ).replaceAll(Platform.pathSeparator, '/');
      final bytes = file.readAsBytesSync();
      if (!_isTransformableText(relativePath)) {
        continue;
      }
      final original = utf8.decode(bytes);
      var transformed = original;
      transformed = transformed.replaceAll(
        RegExp(r'(?:(?<=[A-Za-z0-9_])LaunchKit|LaunchKit(?=[A-Za-z0-9_]))'),
        options.dartIdentifierPrefix,
      );
      transformed = transformed.replaceAll('LAUNCHKIT_', _definePrefixSentinel);
      transformed = transformed.replaceAll(
        _templateApplicationId.replaceAll('.', '/'),
        _applicationPathSentinel,
      );
      transformed = transformed.replaceAll(
        '$_templateApplicationId.dev',
        _developmentApplicationIdSentinel,
      );
      transformed = transformed.replaceAll(
        _templateApplicationId,
        _applicationIdSentinel,
      );
      transformed = transformed.replaceAll(
        _templateOrganization,
        _organizationSentinel,
      );
      transformed = transformed.replaceAll(
        _wholeTokenPattern('${_templateProjectName}_premium'),
        _premiumProductSentinel,
      );
      transformed = transformed.replaceAll(
        _wholeTokenPattern(_templateProjectName),
        _projectNameSentinel,
      );
      transformed = transformed.replaceAll(
        _templateSeedColor,
        options.seedColor,
      );
      transformed = transformed
          .replaceAll(
            _applicationPathSentinel,
            options.applicationId.replaceAll('.', '/'),
          )
          .replaceAll(
            _developmentApplicationIdSentinel,
            options.developmentApplicationId,
          )
          .replaceAll(_applicationIdSentinel, options.applicationId)
          .replaceAll(_organizationSentinel, options.organization)
          .replaceAll(_premiumProductSentinel, '${options.projectName}_premium')
          .replaceAll(_projectNameSentinel, options.projectName)
          .replaceAll(
            _definePrefixSentinel,
            '${options.projectName.toUpperCase()}_',
          );
      transformed = _replaceDisplayName(transformed, relativePath, options);
      if (relativePath.toLowerCase().endsWith('.md')) {
        transformed = _removeTemplateOnlyBlocks(transformed, relativePath);
      }
      if (transformed != original) {
        file.writeAsStringSync(transformed, flush: true);
      }
    }
  }

  void _configureEntrypoints(Directory staging, InitAppOptions options) {
    final mainFile = File(_join(staging.path, 'lib/main_development.dart'));
    final original = mainFile.readAsStringSync();
    const marker = 'AppConfig.development()';
    final replacement = StringBuffer('AppConfig.development(\n')
      ..writeln('  firebaseEnabled: ${options.firebase},')
      ..writeln('  analyticsEnabled: ${options.firebase},')
      ..writeln('  crashReportingEnabled: ${options.firebase},')
      ..writeln('  adsEnabled: ${options.admob},')
      ..writeln('  billingEnabled: ${options.billing},')
      ..writeln('  localizationEnabled: ${options.localization},');
    if (options.billing) {
      replacement.writeln(
        "  premiumProductId: '${options.projectName}_premium',",
      );
    }
    replacement.write(')');
    final count = _occurrenceCount(original, marker);
    if (count != 1) {
      throw ProjectGenerationException(
        'Transformation failed at "lib/main_development.dart": expected one '
        '"$marker" marker, found $count.',
      );
    }
    mainFile.writeAsStringSync(
      original.replaceFirst(marker, replacement.toString()),
      flush: true,
    );

    final productionFile = File(
      _join(staging.path, 'lib/main_production.dart'),
    );
    final productionOriginal = productionFile.readAsStringSync();
    const productionMarker = 'bool localizationEnabled = true,';
    final productionCount = _occurrenceCount(
      productionOriginal,
      productionMarker,
    );
    if (productionCount != 1) {
      throw ProjectGenerationException(
        'Transformation failed at "lib/main_production.dart": expected one '
        '"$productionMarker" marker, found $productionCount.',
      );
    }
    productionFile.writeAsStringSync(
      productionOriginal.replaceFirst(
        productionMarker,
        'bool localizationEnabled = ${options.localization},',
      ),
      flush: true,
    );
  }

  void _configureHarnessManifest(Directory staging, InitAppOptions options) {
    const relativePath = '.launchkit.json';
    final file = File(_join(staging.path, relativePath));
    late final Map<String, Object?> manifest;
    try {
      final decoded = jsonDecode(file.readAsStringSync());
      if (decoded is! Map<String, Object?>) {
        throw const FormatException('root must be a JSON object');
      }
      manifest = decoded;
    } on Object catch (error) {
      throw ProjectGenerationException(
        'Transformation failed at "$relativePath": $error',
      );
    }
    if (manifest['schemaVersion'] != 1 ||
        manifest['flutterVersion'] is! String) {
      throw const ProjectGenerationException(
        'Transformation failed at ".launchkit.json": unsupported or missing '
        'schema/toolchain metadata.',
      );
    }

    manifest['projectName'] = options.projectName;
    manifest['platforms'] = <String>[
      if (options.android) 'android',
      if (options.ios) 'ios',
    ];
    manifest['integrations'] = <String, Object?>{
      'firebase': options.firebase,
      'admob': options.admob,
      'billing': options.billing,
      'localization': options.localization,
    };
    file.writeAsStringSync(
      '${const JsonEncoder.withIndent('  ').convert(manifest)}\n',
      flush: true,
    );
  }

  void _configureCi(Directory staging, InitAppOptions options) {
    if (options.android) {
      return;
    }

    final workflow = File(_join(staging.path, '.github/workflows/ci.yml'));
    var lines = workflow.readAsLinesSync();
    lines = _removeYamlActionStep(
      lines,
      actionPrefix: 'actions/setup-java@',
      relativePath: '.github/workflows/ci.yml',
    );
    const commands = <String>{
      'flutter build apk --debug --flavor development '
          '-t lib/main_development.dart',
      'flutter build apk --debug --flavor production '
          '-t lib/main_production.dart',
    };
    final matchingIndexes = <int>[
      for (var index = 0; index < lines.length; index += 1)
        if (commands.any((command) => lines[index].trim() == '- run: $command'))
          index,
    ];
    if (matchingIndexes.length != commands.length) {
      throw ProjectGenerationException(
        'Transformation failed at ".github/workflows/ci.yml": expected '
        '${commands.length} Android build commands, found '
        '${matchingIndexes.length}.',
      );
    }
    for (final index in matchingIndexes.reversed) {
      lines.removeAt(index);
    }
    workflow.writeAsStringSync('${lines.join('\n')}\n', flush: true);
  }

  void _configureGeneratedDocumentation(
    Directory staging,
    InitAppOptions options,
  ) {
    final readme = File(_join(staging.path, 'README.md'));
    var contents = readme.readAsStringSync();
    const optionsMarker = '<!-- generated-app-options -->';
    final optionsMarkerCount = _occurrenceCount(contents, optionsMarker);
    if (optionsMarkerCount != 1) {
      throw ProjectGenerationException(
        'Transformation failed at "README.md": expected one '
        '"$optionsMarker" marker, found $optionsMarkerCount.',
      );
    }
    final platforms = <String>[
      if (options.android) 'Android',
      if (options.ios) 'iOS',
    ].join('+');
    contents = contents.replaceFirst(
      optionsMarker,
      'Generated configuration: platforms=$platforms; '
      'firebase=${options.firebase}; admob=${options.admob}; '
      'billing=${options.billing}; localization=${options.localization}.',
    );
    contents = _configureMarkdownPlatformBlock(
      contents,
      platform: 'android',
      keep: options.android,
      relativePath: 'README.md',
    );
    contents = _configureMarkdownPlatformBlock(
      contents,
      platform: 'ios',
      keep: options.ios,
      relativePath: 'README.md',
    );
    readme.writeAsStringSync(contents, flush: true);

    final pubspec = File(_join(staging.path, 'pubspec.yaml'));
    final pubspecContents = pubspec.readAsStringSync();
    const ffiDependency = '  ffi: ^2.2.0';
    final pubspecLines = const LineSplitter().convert(pubspecContents);
    final ffiIndexes = <int>[
      for (var index = 0; index < pubspecLines.length; index += 1)
        if (pubspecLines[index] == ffiDependency) index,
    ];
    if (ffiIndexes.length != 1) {
      throw ProjectGenerationException(
        'Transformation failed at "pubspec.yaml": expected one CLI-only '
        'dependency "$ffiDependency", found ${ffiIndexes.length}.',
      );
    }
    pubspecLines.removeAt(ffiIndexes.single);
    final newline = pubspecContents.contains('\r\n') ? '\r\n' : '\n';
    pubspec.writeAsStringSync(
      '${pubspecLines.join(newline)}$newline',
      flush: true,
    );
  }

  void _removeUnselectedPlatforms(Directory staging, InitAppOptions options) {
    if (!options.android) {
      _deleteDirectoryIfPresent(Directory(_join(staging.path, 'android')));
    }
    if (!options.ios) {
      _deleteDirectoryIfPresent(Directory(_join(staging.path, 'ios')));
    }
  }

  void _updateFlutterMetadata(Directory staging, InitAppOptions options) {
    final metadata = File(_join(staging.path, '.metadata'));
    var contents = metadata.readAsStringSync();
    if (!options.android) {
      contents = _removeMetadataPlatform(contents, 'android');
    }
    if (!options.ios) {
      contents = _removeMetadataPlatform(contents, 'ios');
    }
    metadata.writeAsStringSync(contents, flush: true);
  }

  void _relocateAndroidActivity(Directory staging, InitAppOptions options) {
    final sourceRelative =
        'android/app/src/main/kotlin/'
        '${_templateApplicationId.replaceAll('.', '/')}/MainActivity.kt';
    final targetRelative =
        'android/app/src/main/kotlin/'
        '${options.applicationId.replaceAll('.', '/')}/MainActivity.kt';
    final source = File(_join(staging.path, sourceRelative));
    if (!source.existsSync()) {
      throw ProjectGenerationException(
        'Transformation failed at "$sourceRelative": MainActivity source '
        'path is missing.',
      );
    }
    final target = File(_join(staging.path, targetRelative));
    target.parent.createSync(recursive: true);
    source.renameSync(target.path);
    _deleteEmptyParents(
      source.parent,
      Directory(_join(staging.path, 'android/app/src/main/kotlin')),
    );
  }

  Future<void> _runCommand(_PlannedCommand command, Directory staging) async {
    late final ProcessRunResult result;
    try {
      result = await processRunner.run(
        command.executable,
        command.arguments,
        workingDirectory: staging,
      );
    } catch (error) {
      throw ProjectGenerationException(
        'Command "${command.commandLine}" could not start in staging path '
        '"${staging.path}": $error',
      );
    }
    if (result.exitCode != 0) {
      final details = <String>[
        if (result.stdout.trim().isNotEmpty) 'stdout:\n${result.stdout.trim()}',
        if (result.stderr.trim().isNotEmpty) 'stderr:\n${result.stderr.trim()}',
      ].join('\n');
      throw ProjectGenerationException(
        'Command "${command.commandLine}" failed with exit code '
        '${result.exitCode} in staging path "${staging.path}".'
        '${details.isEmpty ? '' : '\n$details'}',
      );
    }
  }

  void _cleanGeneratedArtifacts(Directory staging) {
    const relativePaths = <String>[
      '.dart_tool',
      '.pub',
      '.packages',
      '.flutter-plugins',
      '.flutter-plugins-dependencies',
      'build',
      'coverage',
      'android/.gradle',
      'android/.cxx',
      'android/local.properties',
      'ios/Pods',
      'ios/.symlinks',
      'ios/Flutter/ephemeral',
      'ios/Flutter/Generated.xcconfig',
      'ios/Flutter/flutter_export_environment.sh',
      'ios/Flutter/.last_build_id',
    ];
    for (final relativePath in relativePaths) {
      _deleteEntityIfPresent(_join(staging.path, relativePath));
    }
  }

  List<_PlannedCommand> _commands(InitAppOptions options) {
    return <_PlannedCommand>[
      const _PlannedCommand('flutter', <String>['pub', 'get']),
      if (options.localization)
        const _PlannedCommand('flutter', <String>['gen-l10n']),
      const _PlannedCommand('dart', <String>['fix', '--apply']),
      const _PlannedCommand('dart', <String>['format', '.']),
      const _PlannedCommand('flutter', <String>[
        'analyze',
        '--fatal-infos',
        '--fatal-warnings',
      ]),
      const _PlannedCommand('flutter', <String>['test']),
    ];
  }

  void _publishWithoutOverwrite(Directory staging, Directory target) {
    if (FileSystemEntity.typeSync(target.path, followLinks: false) !=
        FileSystemEntityType.notFound) {
      throw ProjectGenerationException(
        'Cannot publish staging path "${staging.path}" because target '
        '"${target.path}" already exists.',
      );
    }

    try {
      if (FileSystemEntity.typeSync(target.path, followLinks: false) !=
          FileSystemEntityType.notFound) {
        throw ProjectGenerationException(
          'Cannot publish staging path "${staging.path}" because target '
          '"${target.path}" already exists.',
        );
      }
      beforeAtomicPublish?.call(staging, target);
      atomicRenameDirectoryNoReplace(staging, target);
    } on AtomicDirectoryPublishException catch (error) {
      if (error.targetExists) {
        throw ProjectGenerationException(
          'Cannot publish staging path "${staging.path}" because target '
          '"${target.path}" already exists.',
        );
      }
      throw ProjectGenerationException(
        'Cannot atomically publish staging path "${staging.path}" to target '
        '"${target.path}": ${error.message}',
      );
    }
  }
}

String? _nonDirectoryExistingAncestor(Directory start) {
  var current = start.absolute;
  while (true) {
    final followedType = FileSystemEntity.typeSync(
      current.path,
      followLinks: true,
    );
    if (followedType == FileSystemEntityType.directory) {
      return null;
    }
    if (followedType != FileSystemEntityType.notFound ||
        FileSystemEntity.typeSync(current.path, followLinks: false) ==
            FileSystemEntityType.link) {
      return current.path;
    }
    final parent = current.parent;
    if (parent.path == current.path) {
      return current.path;
    }
    current = parent;
  }
}

final class _SourceMarker {
  const _SourceMarker(this.relativePath, this.text, {this.expectedCount = 1});

  final String relativePath;
  final String text;
  final int? expectedCount;
}

final class _PlannedCommand {
  const _PlannedCommand(this.executable, this.arguments);

  final String executable;
  final List<String> arguments;

  String get commandLine {
    return <String>[executable, ...arguments.map(_quoteArgument)].join(' ');
  }
}

String _quoteArgument(String argument) {
  if (RegExp(r'^[A-Za-z0-9_./:=+-]+$').hasMatch(argument)) {
    return argument;
  }
  return '"${argument.replaceAll('"', '\\"')}"';
}

RegExp _wholeTokenPattern(String value) {
  return RegExp('(?<![A-Za-z0-9_])${RegExp.escape(value)}(?![A-Za-z0-9_])');
}

String _replaceDisplayName(
  String contents,
  String relativePath,
  InitAppOptions options,
) {
  final lowerPath = relativePath.toLowerCase();
  if (lowerPath.endsWith('.xcconfig')) {
    return contents.replaceAllMapped(
      RegExp(
        r'^(APP_DISPLAY_NAME\s*=\s*)(LaunchKit Dev|LaunchKit)\s*$',
        multiLine: true,
      ),
      (match) =>
          '${match.group(1)}${_quoteXcconfig(match.group(2) == 'LaunchKit Dev' ? options.developmentDisplayName : options.displayName)}',
    );
  }
  if (lowerPath.endsWith('.pbxproj')) {
    return contents.replaceAllMapped(
      RegExp(r'(=\s*)(LaunchKit Dev|LaunchKit)(\s*;)'),
      (match) =>
          '${match.group(1)}${_quotePbxValue(match.group(2) == 'LaunchKit Dev' ? options.developmentDisplayName : options.displayName)}${match.group(3)}',
    );
  }

  final developmentReplacement = _displayFragment(
    lowerPath,
    options.developmentDisplayName,
  );
  final productionReplacement = _displayFragment(
    lowerPath,
    options.displayName,
  );
  final displayPattern = RegExp(
    '${RegExp.escape(ProjectGenerator._templateLocalizedDisplayName)}|'
    '(?<![A-Za-z0-9_])'
    '${RegExp.escape('${ProjectGenerator._templateDisplayName} Dev')}'
    '(?![A-Za-z0-9_])|'
    '(?<![A-Za-z0-9_])'
    '${RegExp.escape(ProjectGenerator._templateDisplayName)}'
    '(?![A-Za-z0-9_])',
  );
  return contents.replaceAllMapped(
    displayPattern,
    (match) => match.group(0) == '${ProjectGenerator._templateDisplayName} Dev'
        ? developmentReplacement
        : productionReplacement,
  );
}

String _displayFragment(String lowerPath, String value) {
  if (lowerPath.endsWith('.dart')) {
    return value
        .replaceAll(r'\', r'\\')
        .replaceAll("'", r"\'")
        .replaceAll('"', r'\"')
        .replaceAll(r'$', r'\$')
        .replaceAll('\r', r'\r')
        .replaceAll('\n', r'\n');
  }
  if (lowerPath.endsWith('.arb') || lowerPath.endsWith('.json')) {
    final encoded = jsonEncode(value);
    return encoded.substring(1, encoded.length - 1);
  }
  if (lowerPath.endsWith('.kt') ||
      lowerPath.endsWith('.kts') ||
      lowerPath.endsWith('.gradle')) {
    return _escapeJvmString(value, escapeDollar: true);
  }
  if (lowerPath.endsWith('.java')) {
    return _escapeJvmString(value, escapeDollar: false);
  }
  if (lowerPath.endsWith('.xml') ||
      lowerPath.endsWith('.plist') ||
      lowerPath.endsWith('.xcscheme')) {
    return value
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&apos;');
  }
  if (lowerPath.endsWith('.yaml') || lowerPath.endsWith('.yml')) {
    final encoded = jsonEncode(value);
    return encoded.substring(1, encoded.length - 1);
  }
  return value;
}

String _quoteXcconfig(String value) {
  final escaped = value.replaceAll(r'\', r'\\').replaceAll('"', r'\"');
  return '"$escaped"';
}

String _quotePbxValue(String value) => _quoteXcconfig(value);

String _escapeJvmString(String value, {required bool escapeDollar}) {
  final output = StringBuffer();
  for (final rune in value.runes) {
    switch (rune) {
      case 0x08:
        output.write(r'\b');
      case 0x09:
        output.write(r'\t');
      case 0x0A:
        output.write(r'\n');
      case 0x0C:
        output.write(r'\f');
      case 0x0D:
        output.write(r'\r');
      case 0x22:
        output.write(r'\"');
      case 0x24 when escapeDollar:
        output.write(r'\$');
      case 0x5C:
        output.write(r'\\');
      case < 0x20:
      case 0x7F:
        output
          ..write(r'\u')
          ..write(rune.toRadixString(16).padLeft(4, '0'));
      default:
        output.writeCharCode(rune);
    }
  }
  return output.toString();
}

List<String> _removeYamlActionStep(
  List<String> lines, {
  required String actionPrefix,
  required String relativePath,
}) {
  final indexes = <int>[
    for (var index = 0; index < lines.length; index += 1)
      if (lines[index].trimLeft().startsWith('- uses: $actionPrefix')) index,
  ];
  if (indexes.length != 1) {
    throw ProjectGenerationException(
      'Transformation failed at "$relativePath": expected one action step '
      'using "$actionPrefix", found ${indexes.length}.',
    );
  }

  final start = indexes.single;
  final indent = lines[start].length - lines[start].trimLeft().length;
  var end = start + 1;
  while (end < lines.length) {
    final line = lines[end];
    final trimmed = line.trimLeft();
    final lineIndent = line.length - trimmed.length;
    if (lineIndent == indent && trimmed.startsWith('- ')) {
      break;
    }
    end += 1;
  }
  return <String>[...lines.take(start), ...lines.skip(end)];
}

const _templateOnlyStart = '<!-- template-only:start -->';
const _templateOnlyEnd = '<!-- template-only:end -->';

void _validateTemplateOnlyBlocks(String contents, String relativePath) {
  var offset = 0;
  while (true) {
    final start = contents.indexOf(_templateOnlyStart, offset);
    final end = contents.indexOf(_templateOnlyEnd, offset);
    if (start < 0 && end < 0) {
      return;
    }
    if (start < 0) {
      throw ProjectGenerationException(
        'Source preflight found unmatched template-only end marker in '
        '"$relativePath".',
      );
    }
    if (end < 0) {
      throw ProjectGenerationException(
        'Source preflight found unclosed template-only block in '
        '"$relativePath".',
      );
    }
    if (end < start) {
      throw ProjectGenerationException(
        'Source preflight found template-only markers out of order in '
        '"$relativePath".',
      );
    }
    final nestedStart = contents.indexOf(
      _templateOnlyStart,
      start + _templateOnlyStart.length,
    );
    if (nestedStart >= 0 && nestedStart < end) {
      throw ProjectGenerationException(
        'Source preflight found nested template-only blocks in '
        '"$relativePath".',
      );
    }
    offset = end + _templateOnlyEnd.length;
  }
}

String _removeTemplateOnlyBlocks(String contents, String relativePath) {
  _validateTemplateOnlyBlocks(contents, relativePath);
  var output = contents;
  while (true) {
    final start = output.indexOf(_templateOnlyStart);
    if (start < 0) {
      return output;
    }
    final end = output.indexOf(_templateOnlyEnd, start);
    var removalEnd = end + _templateOnlyEnd.length;
    if (removalEnd < output.length && output[removalEnd] == '\r') {
      removalEnd += 1;
    }
    if (removalEnd < output.length && output[removalEnd] == '\n') {
      removalEnd += 1;
    }
    output = output.replaceRange(start, removalEnd, '');
  }
}

String _configureMarkdownPlatformBlock(
  String contents, {
  required String platform,
  required bool keep,
  required String relativePath,
}) {
  final startMarker = '<!-- platform-$platform:start -->';
  final endMarker = '<!-- platform-$platform:end -->';
  final start = contents.indexOf(startMarker);
  final end = contents.indexOf(endMarker);
  if (start < 0 || end < start) {
    throw ProjectGenerationException(
      'Transformation failed at "$relativePath": expected ordered '
      '"$startMarker" and "$endMarker" markers.',
    );
  }
  if (contents.indexOf(startMarker, start + startMarker.length) >= 0 ||
      contents.indexOf(endMarker, end + endMarker.length) >= 0) {
    throw ProjectGenerationException(
      'Transformation failed at "$relativePath": platform "$platform" '
      'markers must occur exactly once.',
    );
  }

  if (keep) {
    return contents.replaceFirst(startMarker, '').replaceFirst(endMarker, '');
  }
  var removalEnd = end + endMarker.length;
  if (removalEnd < contents.length && contents[removalEnd] == '\r') {
    removalEnd += 1;
  }
  if (removalEnd < contents.length && contents[removalEnd] == '\n') {
    removalEnd += 1;
  }
  return contents.replaceRange(start, removalEnd, '');
}

String? _sensitiveContentDescription(String contents) {
  if (RegExp(
    r'"type"\s*:\s*"service_account"',
    caseSensitive: false,
  ).hasMatch(contents)) {
    return 'service-account credential content';
  }
  if (RegExp(
        r'"private_key"\s*:\s*"[^"\r\n]*(?:BEGIN|PRIVATE)',
        caseSensitive: false,
      ).hasMatch(contents) ||
      RegExp(r'-----BEGIN [A-Z0-9 ]*PRIVATE KEY-----').hasMatch(contents)) {
    return 'private-key credential content';
  }

  final adMobIds = RegExp(
    r'ca-app-pub-([0-9]{16})[~/]([0-9]{10})',
  ).allMatches(contents);
  for (final match in adMobIds) {
    final publisher = match.group(1);
    if (publisher != '3940256099942544' && publisher != '0000000000000000') {
      return 'live AdMob identifier';
    }
  }
  return null;
}

bool _isTransformableText(String relativePath) {
  final normalized = relativePath.replaceAll(Platform.pathSeparator, '/');
  final basename = normalized.split('/').last;
  final lowerBasename = basename.toLowerCase();
  if (<String>{
    '.gitignore',
    '.gitattributes',
    '.metadata',
    'gemfile',
    'license',
    'podfile',
    'readme',
    'gradlew',
  }.contains(lowerBasename)) {
    return true;
  }
  final dot = lowerBasename.lastIndexOf('.');
  if (dot < 0) {
    return false;
  }
  return <String>{
    '.arb',
    '.bat',
    '.c',
    '.cc',
    '.cmake',
    '.cpp',
    '.dart',
    '.gradle',
    '.h',
    '.html',
    '.java',
    '.json',
    '.kt',
    '.kts',
    '.lock',
    '.m',
    '.md',
    '.mm',
    '.pbxproj',
    '.plist',
    '.properties',
    '.ps1',
    '.sh',
    '.swift',
    '.txt',
    '.xcconfig',
    '.xcscheme',
    '.xml',
    '.yaml',
    '.yml',
  }.contains(lowerBasename.substring(dot));
}

bool _supportsDisplayReplacement(String relativePath) {
  final lowerPath = relativePath.toLowerCase();
  if (<String>{'readme', 'license'}.contains(lowerPath.split('/').last)) {
    return true;
  }
  return <String>{
    '.arb',
    '.dart',
    '.gradle',
    '.java',
    '.json',
    '.kt',
    '.kts',
    '.md',
    '.pbxproj',
    '.plist',
    '.txt',
    '.xcconfig',
    '.xcscheme',
    '.xml',
    '.yaml',
    '.yml',
  }.any(lowerPath.endsWith);
}

bool _isSensitivePath(String lowerNormalized, String lowerBasename) {
  final isExample =
      lowerBasename == '.env.example' ||
      lowerBasename.endsWith('.example') ||
      lowerBasename.contains('.example.');
  if (isExample) {
    return false;
  }
  if (lowerBasename == '.env' || lowerBasename.startsWith('.env.')) {
    return true;
  }
  if (<String>{
    'key.properties',
    'signing.properties',
    'keystore.properties',
    'google-services.json',
    'googleservice-info.plist',
    'firebase_options.dart',
    'credentials.json',
  }.contains(lowerBasename)) {
    return true;
  }
  if ((lowerBasename.contains('service-account') ||
          lowerBasename.contains('service_account') ||
          lowerBasename.contains('serviceaccount') ||
          lowerBasename.contains('firebase-adminsdk')) &&
      lowerBasename.endsWith('.json')) {
    return true;
  }
  if (lowerBasename.contains('credential') && lowerBasename.endsWith('.json')) {
    return true;
  }
  if (lowerBasename.startsWith('authkey_') && lowerBasename.endsWith('.p8')) {
    return true;
  }
  if (<String>{
    '.jks',
    '.keystore',
    '.p8',
    '.p12',
    '.pfx',
    '.pkcs12',
    '.pem',
    '.key',
    '.cer',
    '.crt',
    '.mobileprovision',
    '.provisionprofile',
  }.any(lowerBasename.endsWith)) {
    return true;
  }
  return lowerNormalized.split('/').contains('private_keys');
}

void _deleteDirectoryIfPresent(Directory directory) {
  if (directory.existsSync()) {
    directory.deleteSync(recursive: true);
  }
}

void _deleteEntityIfPresent(String path) {
  switch (FileSystemEntity.typeSync(path, followLinks: false)) {
    case FileSystemEntityType.directory:
      Directory(path).deleteSync(recursive: true);
    case FileSystemEntityType.file:
      File(path).deleteSync();
    case FileSystemEntityType.link:
      Link(path).deleteSync();
    case FileSystemEntityType.notFound:
    case FileSystemEntityType.pipe:
    case FileSystemEntityType.unixDomainSock:
      return;
  }
}

void _deleteEmptyParents(Directory directory, Directory stopAt) {
  var current = directory;
  while (current.path != stopAt.path && current.existsSync()) {
    if (current.listSync(followLinks: false).isNotEmpty) {
      return;
    }
    final parent = current.parent;
    current.deleteSync();
    current = parent;
  }
}

int _occurrenceCount(String contents, String marker) {
  if (marker.isEmpty) {
    return 0;
  }
  var count = 0;
  var start = 0;
  while (true) {
    final index = contents.indexOf(marker, start);
    if (index < 0) {
      return count;
    }
    count += 1;
    start = index + marker.length;
  }
}

String _removeMetadataPlatform(String contents, String platform) {
  final lines = contents.split('\n');
  final output = <String>[];
  final marker = '- platform: $platform';
  var index = 0;
  var removed = false;
  while (index < lines.length) {
    final line = lines[index];
    if (line.trim() != marker) {
      output.add(line);
      index += 1;
      continue;
    }

    removed = true;
    final markerIndent = line.length - line.trimLeft().length;
    index += 1;
    while (index < lines.length) {
      final next = lines[index];
      if (next.trim().isEmpty) {
        break;
      }
      final nextIndent = next.length - next.trimLeft().length;
      if (nextIndent <= markerIndent) {
        break;
      }
      index += 1;
    }
  }
  if (!removed) {
    throw ProjectGenerationException(
      'Transformation failed at ".metadata": platform marker "$marker" '
      'is missing.',
    );
  }
  return output.join('\n');
}

String _relativePath(Directory root, String entityPath) {
  final rootPath = _normalizedAbsolutePath(root.path);
  final normalizedEntityPath = _normalizedAbsolutePath(entityPath);
  return normalizedEntityPath.substring(rootPath.length + 1);
}

String _entityAt(Directory root, String relativePath) {
  return _join(root.path, relativePath.replaceAll(Platform.pathSeparator, '/'));
}

String _join(String root, String relativePath) {
  return <String>[
    root,
    ...relativePath.split('/'),
  ].join(Platform.pathSeparator);
}

String _normalizedAbsolutePath(String path) {
  return File(path).absolute.uri.normalizePath().toFilePath();
}

String _canonicalExistingPath(String path) {
  try {
    return _normalizedAbsolutePath(Directory(path).resolveSymbolicLinksSync());
  } on FileSystemException {
    return _normalizedAbsolutePath(path);
  }
}

String _canonicalPathForPotentiallyMissing(String path) {
  var existingAncestor = _normalizedAbsolutePath(path);
  final missingSegments = <String>[];
  while (FileSystemEntity.typeSync(existingAncestor, followLinks: false) ==
      FileSystemEntityType.notFound) {
    missingSegments.add(_basename(existingAncestor));
    final parent = FileSystemEntity.parentOf(existingAncestor);
    if (parent == existingAncestor) {
      break;
    }
    existingAncestor = parent;
  }

  try {
    existingAncestor = Directory(existingAncestor).resolveSymbolicLinksSync();
  } on FileSystemException {
    return _normalizedAbsolutePath(path);
  }
  var result = _normalizedAbsolutePath(existingAncestor);
  for (final segment in missingSegments.reversed) {
    result = _join(result, segment);
  }
  return _normalizedAbsolutePath(result);
}

String _basename(String path) {
  final normalized = _normalizedAbsolutePath(path);
  final separatorIndex = normalized.lastIndexOf(Platform.pathSeparator);
  return separatorIndex < 0
      ? normalized
      : normalized.substring(separatorIndex + 1);
}

bool _isSameOrDescendant(String candidatePath, String parentPath) {
  final candidate = _pathForComparison(candidatePath);
  final parent = _pathForComparison(parentPath);
  if (candidate == parent) {
    return true;
  }
  return candidate.startsWith('$parent${Platform.pathSeparator}');
}

String _pathForComparison(String path) {
  final normalized = _normalizedAbsolutePath(path);
  return Platform.isWindows ? normalized.toLowerCase() : normalized;
}
