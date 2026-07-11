import 'dart:io';

import 'init_app_options.dart';

const int usageExitCode = 64;

final class InitAppUsageException implements Exception {
  const InitAppUsageException(this.message);

  final String message;
  int get exitCode => usageExitCode;

  @override
  String toString() => message;
}

final class InitAppParseResult {
  const InitAppParseResult._({
    required this.options,
    required this.showHelp,
    required this.usage,
  });

  factory InitAppParseResult.help(String usage) {
    return InitAppParseResult._(options: null, showHelp: true, usage: usage);
  }

  factory InitAppParseResult.options(InitAppOptions options, String usage) {
    return InitAppParseResult._(
      options: options,
      showHelp: false,
      usage: usage,
    );
  }

  final InitAppOptions? options;
  final bool showHelp;
  final String usage;
}

final class InitAppParser {
  InitAppParser({required Directory sourceDirectory})
    : _sourceDirectory = sourceDirectory.absolute;

  static const Set<String> _valueOptions = <String>{
    '--project-name',
    '--display-name',
    '--organization',
    '--application-id',
    '--output',
    '--android',
    '--ios',
    '--firebase',
    '--admob',
    '--billing',
    '--localization',
    '--seed-color',
  };

  static const Set<String> _dartReservedWords = <String>{
    'abstract',
    'as',
    'assert',
    'async',
    'await',
    'base',
    'break',
    'case',
    'catch',
    'class',
    'const',
    'continue',
    'covariant',
    'default',
    'deferred',
    'do',
    'dynamic',
    'else',
    'enum',
    'export',
    'extends',
    'extension',
    'external',
    'factory',
    'false',
    'final',
    'finally',
    'for',
    'get',
    'hide',
    'if',
    'implements',
    'import',
    'in',
    'interface',
    'is',
    'late',
    'library',
    'mixin',
    'new',
    'null',
    'of',
    'on',
    'operator',
    'part',
    'required',
    'rethrow',
    'return',
    'sealed',
    'set',
    'show',
    'static',
    'super',
    'switch',
    'sync',
    'this',
    'throw',
    'true',
    'try',
    'typedef',
    'var',
    'void',
    'when',
    'while',
    'with',
    'yield',
  };

  static const Set<String> _androidReservedPackageSegments = <String>{
    'abstract',
    'actual',
    'annotation',
    'as',
    'assert',
    'boolean',
    'break',
    'by',
    'byte',
    'case',
    'catch',
    'char',
    'class',
    'companion',
    'const',
    'constructor',
    'continue',
    'crossinline',
    'data',
    'default',
    'delegate',
    'do',
    'double',
    'dynamic',
    'else',
    'enum',
    'expect',
    'extends',
    'external',
    'false',
    'field',
    'file',
    'final',
    'finally',
    'float',
    'for',
    'fun',
    'get',
    'goto',
    'if',
    'implements',
    'import',
    'in',
    'infix',
    'init',
    'inline',
    'inner',
    'instanceof',
    'int',
    'interface',
    'internal',
    'is',
    'lateinit',
    'long',
    'native',
    'new',
    'noinline',
    'null',
    'object',
    'open',
    'operator',
    'out',
    'override',
    'package',
    'param',
    'private',
    'property',
    'protected',
    'public',
    'receiver',
    'reified',
    'return',
    'sealed',
    'set',
    'setparam',
    'short',
    'static',
    'strictfp',
    'super',
    'suspend',
    'switch',
    'synchronized',
    'tailrec',
    'this',
    'throw',
    'throws',
    'transient',
    'true',
    'try',
    'typealias',
    'typeof',
    'val',
    'var',
    'vararg',
    'void',
    'volatile',
    'when',
    'where',
    'while',
  };

  static const String usage = '''
Generate a customized Flutter LaunchKit project transactionally.

Usage:
  dart run tool/init_app.dart \\
    --project-name <snake_case> \\
    --display-name <single-line non-blank name> \\
    --organization <reverse.domain> \\
    --application-id <reverse.domain.app> \\
    --output <new path outside this template> \\
    --android <true|false> \\
    --ios <true|false> \\
    --firebase <true|false> \\
    --admob <true|false> \\
    --billing <true|false> \\
    --localization <true|false> \\
    --seed-color <#RRGGBB|0xAARRGGBB> [--dry-run]

Options:
  --dry-run  Validate the source and print the deterministic plan only.
  --help     Show this help and exit successfully.
''';

  final Directory _sourceDirectory;

  InitAppParseResult parse(List<String> arguments) {
    if (arguments.contains('--help') || arguments.contains('-h')) {
      return InitAppParseResult.help(usage);
    }

    final values = <String, String>{};
    var dryRun = false;

    for (var index = 0; index < arguments.length; index += 1) {
      final argument = arguments[index];
      if (argument == '--dry-run') {
        if (dryRun) {
          throw const InitAppUsageException(
            'Option --dry-run may be provided only once.',
          );
        }
        dryRun = true;
        continue;
      }

      if (!_valueOptions.contains(argument)) {
        throw InitAppUsageException(
          'Unknown option "$argument". Run with --help for accepted options.',
        );
      }
      if (values.containsKey(argument)) {
        throw InitAppUsageException(
          'Option $argument may be provided only once.',
        );
      }
      if (index + 1 >= arguments.length ||
          arguments[index + 1].startsWith('--')) {
        throw InitAppUsageException('Option $argument requires a value.');
      }
      values[argument] = arguments[index + 1];
      index += 1;
    }

    for (final option in _valueOptions) {
      if (!values.containsKey(option)) {
        throw InitAppUsageException('Option $option is required.');
      }
    }

    final projectName = values['--project-name']!;
    if (!RegExp(r'^[a-z][a-z0-9]*(?:_[a-z0-9]+)*$').hasMatch(projectName)) {
      throw const InitAppUsageException(
        'Option --project-name must be lower snake_case, for example '
        'sample_utility.',
      );
    }
    if (_dartReservedWords.contains(projectName)) {
      throw const InitAppUsageException(
        'Option --project-name cannot be a Dart reserved word.',
      );
    }

    final rawDisplayName = values['--display-name']!;
    if (rawDisplayName.contains('\n') || rawDisplayName.contains('\r')) {
      throw const InitAppUsageException(
        'Option --display-name must be a single line.',
      );
    }
    final displayName = rawDisplayName.trim();
    if (displayName.isEmpty) {
      throw const InitAppUsageException(
        'Option --display-name must be non-blank.',
      );
    }
    if (displayName.contains(r'$') ||
        displayName.contains('//') ||
        displayName.codeUnits.any((unit) => unit < 0x20 || unit == 0x7F)) {
      throw const InitAppUsageException(
        'Option --display-name contains characters unsafe for native config '
        'files. Control characters, dollar signs, and // are not supported.',
      );
    }
    final organization = values['--organization']!.trim();
    if (!_isReverseDomain(organization)) {
      throw const InitAppUsageException(
        'Option --organization must be a lowercase reverse-domain value, '
        'for example com.acme.',
      );
    }

    final applicationId = values['--application-id']!.trim();
    if (!_isReverseDomain(applicationId)) {
      throw const InitAppUsageException(
        'Option --application-id must be a lowercase reverse-domain value, '
        'for example com.acme.sampleutility.',
      );
    }
    if (!applicationId.startsWith('$organization.')) {
      throw InitAppUsageException(
        'Option --application-id must begin with "$organization." so it is '
        'compatible with --organization.',
      );
    }

    final outputPath = _normalizedAbsolutePath(values['--output']!);
    if (FileSystemEntity.typeSync(outputPath, followLinks: false) !=
        FileSystemEntityType.notFound) {
      throw InitAppUsageException(
        'Option --output points to "$outputPath", which already exists.',
      );
    }
    final sourcePath = _canonicalSourcePath();
    final canonicalOutputPath = _canonicalPathForPotentiallyMissing(outputPath);
    if (_isSameOrDescendant(canonicalOutputPath, sourcePath)) {
      throw InitAppUsageException(
        'Option --output must be outside the source template at '
        '"$sourcePath".',
      );
    }

    final android = _parseBoolean('--android', values['--android']!);
    final ios = _parseBoolean('--ios', values['--ios']!);
    if (!android && !ios) {
      throw const InitAppUsageException(
        'At least one of --android or --ios must be true.',
      );
    }
    if (android) {
      for (final segment in applicationId.split('.')) {
        if (_androidReservedPackageSegments.contains(segment) ||
            _isWindowsReservedPathSegment(segment)) {
          throw InitAppUsageException(
            'Option --application-id segment "$segment" is reserved for '
            'Android source packages or cross-platform paths.',
          );
        }
      }
    }

    final seedColor = _parseSeedColor(values['--seed-color']!);

    return InitAppParseResult.options(
      InitAppOptions(
        projectName: projectName,
        displayName: displayName,
        organization: organization,
        applicationId: applicationId,
        outputPath: outputPath,
        android: android,
        ios: ios,
        firebase: _parseBoolean('--firebase', values['--firebase']!),
        admob: _parseBoolean('--admob', values['--admob']!),
        billing: _parseBoolean('--billing', values['--billing']!),
        localization: _parseBoolean(
          '--localization',
          values['--localization']!,
        ),
        seedColor: seedColor,
        dryRun: dryRun,
      ),
      usage,
    );
  }

  static bool _parseBoolean(String option, String value) {
    return switch (value) {
      'true' => true,
      'false' => false,
      _ => throw InitAppUsageException(
        'Option $option must be exactly true or false.',
      ),
    };
  }

  static String _parseSeedColor(String value) {
    final rgbMatch = RegExp(r'^#([0-9a-fA-F]{6})$').firstMatch(value);
    if (rgbMatch != null) {
      return '0xFF${rgbMatch.group(1)!.toUpperCase()}';
    }
    final argbMatch = RegExp(r'^0x([0-9a-fA-F]{8})$').firstMatch(value);
    if (argbMatch != null) {
      return '0x${argbMatch.group(1)!.toUpperCase()}';
    }
    throw const InitAppUsageException(
      'Option --seed-color must use #RRGGBB or 0xAARRGGBB.',
    );
  }

  static bool _isReverseDomain(String value) {
    return RegExp(r'^[a-z][a-z0-9]*(?:\.[a-z][a-z0-9]*)+$').hasMatch(value);
  }

  static bool _isWindowsReservedPathSegment(String value) {
    return value == 'con' ||
        value == 'prn' ||
        value == 'aux' ||
        value == 'nul' ||
        value == r'clock$' ||
        RegExp(r'^(?:com|lpt)[1-9]$').hasMatch(value);
  }

  String _canonicalSourcePath() {
    try {
      return _normalizedAbsolutePath(
        _sourceDirectory.resolveSymbolicLinksSync(),
      );
    } on FileSystemException {
      return _normalizedAbsolutePath(_sourceDirectory.path);
    }
  }
}

String _normalizedAbsolutePath(String path) {
  return File(path).absolute.uri.normalizePath().toFilePath();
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
    result = '$result${Platform.pathSeparator}$segment';
  }
  return _normalizedAbsolutePath(result);
}

String _basename(String path) {
  final separatorIndex = path.lastIndexOf(Platform.pathSeparator);
  return separatorIndex < 0 ? path : path.substring(separatorIndex + 1);
}

bool _isSameOrDescendant(String candidatePath, String parentPath) {
  final normalizedCandidate = _pathForComparison(candidatePath);
  final normalizedParent = _pathForComparison(parentPath);
  if (normalizedCandidate == normalizedParent) {
    return true;
  }
  final parentWithSeparator = normalizedParent.endsWith(Platform.pathSeparator)
      ? normalizedParent
      : '$normalizedParent${Platform.pathSeparator}';
  return normalizedCandidate.startsWith(parentWithSeparator);
}

String _pathForComparison(String path) {
  final normalized = _normalizedAbsolutePath(path);
  return Platform.isWindows ? normalized.toLowerCase() : normalized;
}
