// ignore_for_file: implementation_imports

import 'dart:io';

import 'package:slang/src/builder/builder/raw_config_builder.dart';
import 'package:slang/src/builder/builder/slang_file_collection_builder.dart';
import 'package:slang/src/builder/builder/text/param_parser.dart';
import 'package:slang/src/builder/builder/translation_map_builder.dart';
import 'package:slang/src/builder/generator_facade.dart';
import 'package:slang/src/builder/model/slang_file_collection.dart';
import 'package:slang/src/builder/utils/node_utils.dart';
import 'package:slang/src/builder/utils/path_utils.dart';
import 'package:slang/src/builder/utils/string_interpolation_extensions.dart';
import 'package:yaml/yaml.dart';

const _frbPkgDirs = [
  'packages/foundation/fast_crypto',
  'packages/foundation/fast_image',
  'packages/foundation/fast_press',
  'packages/foundation/fast_zip',
  'packages/foundation/fast_core',
  'packages/foundation/fast_llama',
];

const _slangPkgDirs = [
  'packages/foundation/mui',
  'packages/core/moodiary_i18n',
  'mobile',
  'desktop',
];

const _forbiddenSharedNamespaces = {'desktop', 'picker'};

const _singleNamespaceDirs = [
  ('mui', 'packages/foundation/mui/lib/src/i18n'),
  ('picker', 'mobile/lib/app/picker/i18n'),
  ('desktop', 'desktop/lib/app/i18n'),
];

const _pluralBranchKeys = {'zero', 'one', 'two', 'few', 'many', 'other'};

Future<void> main() async {
  for (final dir in _frbPkgDirs) {
    _check(dir);
  }
  _checkConsistency();
  final version = RegExp(r'^version:\s*(\S+)', multiLine: true);
  String? appVersion(String app) => version
      .firstMatch(File('$app/pubspec.yaml').readAsStringSync())
      ?.group(1);
  final mobile = appVersion('mobile');
  final desktop = appVersion('desktop');
  if (mobile == null || mobile != desktop) {
    stderr.writeln(
      '✗ App versions must match (mobile $mobile, desktop $desktop).',
    );
    exit(1);
  }
  await _checkSlangFreshness();
  _checkBilingualYamlParity();
}

void _check(String pkgDir) {
  String? grab(String path, RegExp re) =>
      re.firstMatch(File(path).readAsStringSync())?.group(1);

  final pinned = grab(
    '$pkgDir/pubspec.yaml',
    RegExp(r'^\s*flutter_rust_bridge:\s*(\S+)(?:\s+#.*)?\s*$', multiLine: true),
  );
  if (pinned == null) {
    stderr.writeln('✗ 读不到 $pkgDir/pubspec.yaml 里的 flutter_rust_bridge 版本');
    exit(1);
  }

  final versions = {
    'rust/src/frb_generated.rs': grab(
      '$pkgDir/rust/src/frb_generated.rs',
      RegExp(r'FLUTTER_RUST_BRIDGE_CODEGEN_VERSION: &str = "([^"]+)"'),
    ),
    'lib/src/rust/frb_generated.dart': grab(
      '$pkgDir/lib/src/rust/frb_generated.dart',
      RegExp(r"codegenVersion => '([^']+)'"),
    ),
    'rust/Cargo.toml': grab(
      '$pkgDir/rust/Cargo.toml',
      RegExp(r'^flutter_rust_bridge = "=([^"]+)"', multiLine: true),
    ),
  };

  final stale = versions.entries.where((e) => e.value != pinned).toList();
  if (stale.isNotEmpty) {
    stderr.writeln(
      '✗ $pkgDir：生成物 / 钉版本与 pubspec 的 $pinned 不一致：\n'
      '${stale.map((e) => '    ${e.key} = ${e.value ?? '未知'}').join('\n')}\n'
      '  跑 `dart tool/task.dart gen-rust` 重新生成。',
    );
    exit(1);
  }

  final rustHash = grab(
    '$pkgDir/rust/src/frb_generated.rs',
    RegExp(r'FLUTTER_RUST_BRIDGE_CODEGEN_CONTENT_HASH: i32 = (-?\d+);'),
  );
  final dartHash = grab(
    '$pkgDir/lib/src/rust/frb_generated.dart',
    RegExp(r'rustContentHash => (-?\d+);'),
  );
  if (rustHash == null || dartHash == null) {
    stderr.writeln(
      '✗ 读不到 content hash（rust=${rustHash ?? '未知'} dart=${dartHash ?? '未知'}）——'
      '生成物格式变了，请同步更新本脚本的正则。',
    );
    exit(1);
  }
  if (rustHash != dartHash) {
    stderr.writeln(
      '✗ $pkgDir：两侧 content hash 不一致：rust=$rustHash dart=$dartHash\n'
      '  只提交了一半生成物。跑 `dart tool/task.dart gen-rust` 并把两份都提交。',
    );
    exit(1);
  }
}

void _checkConsistency() {
  final dirs =
      Directory('packages/foundation')
          .listSync()
          .whereType<Directory>()
          .map((d) => d.path.replaceAll('\\', '/'))
          .where((p) => File('$p/rust/Cargo.toml').existsSync())
          .toList()
        ..sort();
  final depRe = RegExp(
    r'^([A-Za-z0-9_-]+)\s*=\s*(?:"=([^"]+)"|\{[^}]*?version\s*=\s*"=([^"]+)")',
    multiLine: true,
  );
  final pins = <String, Map<String, String>>{};
  final channels = <String, String>{};
  final frbPins = <String, String>{};
  final ffigenPins = <String, String>{};
  for (final dir in dirs) {
    final cargo = File('$dir/rust/Cargo.toml');
    if (!cargo.existsSync()) continue;
    for (final m in depRe.allMatches(cargo.readAsStringSync())) {
      pins.putIfAbsent(m.group(1)!, () => {})[dir] = m.group(2) ?? m.group(3)!;
    }
    final channel = RegExp(r'channel\s*=\s*"([^"]+)"')
        .firstMatch(File('$dir/rust/rust-toolchain.toml').readAsStringSync())
        ?.group(1);
    if (channel != null) channels[dir] = channel;
    if (File('$dir/flutter_rust_bridge.yaml').existsSync()) {
      final pubspec = File('$dir/pubspec.yaml').readAsStringSync();
      String? pin(String name) => RegExp(
        '^\\s*$name:\\s*(\\S+)(?:\\s+#.*)?\\s*\$',
        multiLine: true,
      ).firstMatch(pubspec)?.group(1);
      frbPins[dir] = pin('flutter_rust_bridge') ?? '?';
      ffigenPins[dir] = pin('ffigen') ?? '?';
    }
  }

  final drift = <String>[];
  void compare(String what, Map<String, String> byDir) {
    if (byDir.values.toSet().length > 1) {
      drift.add(
        '$what：${byDir.entries.map((e) => '${e.key.split('/').last}=${e.value}').join(' / ')}',
      );
    }
  }

  for (final e in pins.entries) {
    compare('crate ${e.key}', e.value);
  }
  compare('rust-toolchain channel', channels);
  compare('pubspec flutter_rust_bridge', frbPins);
  compare('pubspec ffigen', ffigenPins);
  if (drift.isNotEmpty) {
    stderr.writeln('✗ 原生库包之间的钉版本不一致（同一 crate 必须钉同一个版本）：');
    for (final d in drift) {
      stderr.writeln('    $d');
    }
    exit(1);
  }
}

String _normalizeNewlines(String text) => text.replaceAll('\r\n', '\n');

Future<void> _checkSlangFreshness() async {
  final issues = <String>[];
  for (final pkgDir in _slangPkgDirs) {
    final configFile = File('$pkgDir/slang.yaml');
    if (!configFile.existsSync()) {
      issues.add('$pkgDir/slang.yaml does not exist');
      continue;
    }
    final config = RawConfigBuilder.fromYaml(
      configFile.readAsStringSync(),
      true,
    );
    if (config == null) {
      issues.add('$pkgDir/slang.yaml could not be parsed');
      continue;
    }
    config.validate();

    final configuredInput = config.inputDirectory;
    final configuredOutput = config.outputDirectory;
    if (configuredInput == null || configuredOutput == null) {
      issues.add(
        '$pkgDir/slang.yaml must set both input_directory and output_directory',
      );
      continue;
    }

    final inputDir = Directory('$pkgDir/$configuredInput');
    if (!inputDir.existsSync()) {
      issues.add('$pkgDir: input directory not found ($configuredInput)');
      continue;
    }
    final normalizedInputPrefix = '${inputDir.path.replaceAll('\\', '/')}/';
    final sourceFiles =
        inputDir
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => f.path.endsWith(config.inputFilePattern))
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path));

    final fileCollection = SlangFileCollectionBuilder.fromFileModel(
      config: config,
      showWarning: false,
      files: sourceFiles.map((file) {
        final normalizedPath = file.path.replaceAll('\\', '/');
        final relToInput = normalizedPath.substring(
          normalizedInputPrefix.length,
        );
        return PlainTranslationFile(
          path: '$configuredInput/$relToInput',
          read: () async => file.readAsStringSync(),
        );
      }),
    );

    if (fileCollection.files.isEmpty) {
      issues.add(
        '$pkgDir: no ${config.inputFilePattern} files found in $configuredInput',
      );
      continue;
    }

    final translationMap = await TranslationMapBuilder.build(
      fileCollection: fileCollection,
    );
    final result = GeneratorFacade.generate(
      rawConfig: fileCollection.config,
      translationMap: translationMap,
      inputDirectoryHint: fileCollection.determineInputPath(),
    );

    final outputPath = fileCollection.determineOutputPath();
    final expected = <String, String>{
      BuildResultPaths.mainPath(outputPath): result.main,
      for (final entry in result.translations.entries)
        BuildResultPaths.localePath(outputPath: outputPath, locale: entry.key):
            entry.value,
    };

    for (final entry in expected.entries) {
      final diskFile = File('$pkgDir/${entry.key}');
      if (!diskFile.existsSync()) {
        issues.add('$pkgDir/${entry.key}: missing generated file');
        continue;
      }
      final actual = _normalizeNewlines(diskFile.readAsStringSync());
      final want = _normalizeNewlines(entry.value);
      if (actual != want) {
        issues.add('$pkgDir/${entry.key}: out of date');
      }
    }

    final outputDir = Directory('$pkgDir/$configuredOutput');
    if (outputDir.existsSync()) {
      final base = PathUtils.getFileNameNoExtension(config.outputFileName);
      final ext = PathUtils.getFullFileExtension(config.outputFileName);
      final expectedNames = expected.keys.map(PathUtils.getFileName).toSet();
      final diskFiles =
          outputDir.listSync(recursive: false).whereType<File>().toList()
            ..sort((a, b) => a.path.compareTo(b.path));
      for (final file in diskFiles) {
        final name = PathUtils.getFileName(file.path);
        final isSlangOutput =
            name == config.outputFileName ||
            (name.startsWith('${base}_') && name.endsWith('.$ext'));
        if (isSlangOutput && !expectedNames.contains(name)) {
          issues.add('$pkgDir/$configuredOutput/$name: stale generated file');
        }
      }
    }
  }

  if (issues.isNotEmpty) {
    stderr.writeln('✗ Slang 生成物与翻译源文件不一致：');
    for (final issue in issues) {
      stderr.writeln('    $issue');
    }
    stderr.writeln('  请运行 `fvm dart tool/task.dart i18n` 重新生成。');
    exit(1);
  }
  stdout.writeln('✅ Slang 生成物与 YAML 源文件一致。');
}

enum _YamlNodeKind { string, plural, object, list, invalid }

void _checkBilingualYamlParity() {
  final errors = <String>[];

  if (Directory('i18n').existsSync()) {
    errors.add(
      'i18n/: root i18n directory is forbidden; '
      'keep app YAML catalogs in packages/core/moodiary_i18n/lib/src/i18n/',
    );
  }

  // 1. App namespaces under packages/core/moodiary_i18n/lib/src/i18n/
  const appI18nPath = 'packages/core/moodiary_i18n/lib/src/i18n';
  final appDir = Directory(appI18nPath);
  if (!appDir.existsSync()) {
    errors.add('$appI18nPath: directory not found');
  } else {
    final entries = appDir.listSync(recursive: false).whereType<File>().toList()
      ..sort((a, b) => a.path.compareTo(b.path));
    final byNamespace = <String, Map<String, File>>{};
    final yamlNameRe = RegExp(r'^([a-zA-Z0-9]+)_(zh|en)\.i18n\.yaml$');
    for (final file in entries) {
      final name = PathUtils.getFileName(file.path);
      if (name.endsWith('.i18n.json')) {
        errors.add(
          '$appI18nPath/$name: legacy .i18n.json file must be removed',
        );
        continue;
      }
      if (!name.endsWith('.i18n.yaml')) continue;
      final match = yamlNameRe.firstMatch(name);
      if (match == null) {
        errors.add(
          '$appI18nPath/$name: expected <namespace>_{zh,en}.i18n.yaml',
        );
        continue;
      }
      final ns = match.group(1)!;
      if (_forbiddenSharedNamespaces.contains(ns)) {
        errors.add(
          '$appI18nPath/$name: host-exclusive namespace "$ns" is forbidden in '
          'moodiary_i18n (use desktop/lib/app/i18n/ or mobile/lib/app/picker/i18n/)',
        );
        continue;
      }
      byNamespace.putIfAbsent(ns, () => {})[match.group(2)!] = file;
    }

    final namespaces = byNamespace.keys.toList()..sort();
    for (final ns in namespaces) {
      final pair = byNamespace[ns]!;
      final zhFile = pair['zh'];
      final enFile = pair['en'];
      if (zhFile == null) {
        errors.add('$appI18nPath/${ns}_zh.i18n.yaml: missing zh locale file');
        continue;
      }
      if (enFile == null) {
        errors.add('$appI18nPath/${ns}_en.i18n.yaml: missing en locale file');
        continue;
      }
      _compareYamlFiles(ns, zhFile, enFile, errors);
    }
  }

  // 2. Single-namespace catalogs (mui, mobile picker, desktop shell).
  for (final (label, dirPath) in _singleNamespaceDirs) {
    _checkSingleNamespaceDir(label, dirPath, errors);
  }

  if (errors.isNotEmpty) {
    stderr.writeln('✗ 中英 YAML 翻译结构 / 参数一致性检查失败（${errors.length} 处）：');
    for (final error in errors) {
      stderr.writeln('    $error');
    }
    exit(1);
  }
  stdout.writeln('✅ 中英 YAML 翻译结构与插值参数完全一致。');
}

void _checkSingleNamespaceDir(
  String label,
  String dirPath,
  List<String> errors,
) {
  final dir = Directory(dirPath);
  if (!dir.existsSync()) {
    errors.add('$dirPath: directory not found');
    return;
  }
  final files = dir.listSync(recursive: false).whereType<File>().toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  for (final file in files) {
    final name = PathUtils.getFileName(file.path);
    if (name.endsWith('.i18n.json')) {
      errors.add('$dirPath/$name: legacy .i18n.json file must be removed');
    } else if (name.endsWith('.i18n.yaml') &&
        name != 'zh.i18n.yaml' &&
        name != 'en.i18n.yaml') {
      errors.add('$dirPath/$name: expected zh.i18n.yaml or en.i18n.yaml');
    }
  }
  final zhFile = File('$dirPath/zh.i18n.yaml');
  final enFile = File('$dirPath/en.i18n.yaml');
  if (!zhFile.existsSync()) {
    errors.add('${zhFile.path}: missing zh locale file');
  } else if (!enFile.existsSync()) {
    errors.add('${enFile.path}: missing en locale file');
  } else {
    _compareYamlFiles(label, zhFile, enFile, errors);
  }
}

void _compareYamlFiles(
  String prefix,
  File zhFile,
  File enFile,
  List<String> errors,
) {
  final zhDoc = loadYaml(zhFile.readAsStringSync());
  final enDoc = loadYaml(enFile.readAsStringSync());
  if (zhDoc is! YamlMap) {
    errors.add('${zhFile.path}: root must be a YAML map');
    return;
  }
  if (enDoc is! YamlMap) {
    errors.add('${enFile.path}: root must be a YAML map');
    return;
  }
  _compareYamlMaps(prefix, zhDoc, enDoc, errors);
}

void _parseKeyEntries(
  String prefix,
  String locale,
  YamlMap map,
  Map<String, ({Map<String, String> modifiers, Object? value})> out,
  List<String> errors,
) {
  for (final entry in map.entries) {
    final rawKey = entry.key.toString();
    final info = NodeUtils.parseModifiers(rawKey);
    if (out.containsKey(info.path)) {
      errors.add('$prefix.${info.path} ($locale): duplicate key "$rawKey"');
      continue;
    }
    out[info.path] = (modifiers: info.modifiers, value: entry.value);
  }
}

_YamlNodeKind _classifyYamlNode(Object? value, Map<String, String> modifiers) {
  if (value is String) return _YamlNodeKind.string;
  if (value is YamlList) return _YamlNodeKind.list;
  if (value is YamlMap) {
    final isPluralMap =
        !modifiers.containsKey('map') &&
        value.isNotEmpty &&
        value.keys.every((k) => _pluralBranchKeys.contains(k.toString()));
    return isPluralMap ? _YamlNodeKind.plural : _YamlNodeKind.object;
  }
  return _YamlNodeKind.invalid;
}

Map<String, String> _normalizedModifiers(
  Map<String, String> modifiers,
  _YamlNodeKind kind,
) {
  if (kind != _YamlNodeKind.plural) return modifiers;
  return {
    for (final entry in modifiers.entries)
      if (entry.key != 'plural' && entry.key != 'cardinal')
        entry.key: entry.value,
  };
}

bool _mapsEqual(Map<String, String> a, Map<String, String> b) {
  if (a.length != b.length) return false;
  for (final entry in a.entries) {
    if (b[entry.key] != entry.value) return false;
  }
  return true;
}

void _compareYamlMaps(
  String prefix,
  YamlMap zhMap,
  YamlMap enMap,
  List<String> errors,
) {
  final zhEntries =
      <String, ({Map<String, String> modifiers, Object? value})>{};
  final enEntries =
      <String, ({Map<String, String> modifiers, Object? value})>{};
  _parseKeyEntries(prefix, 'zh', zhMap, zhEntries, errors);
  _parseKeyEntries(prefix, 'en', enMap, enEntries, errors);

  final allKeys = {...zhEntries.keys, ...enEntries.keys}.toList()..sort();
  for (final key in allKeys) {
    final path = '$prefix.$key';
    final zh = zhEntries[key];
    final en = enEntries[key];
    if (zh == null) {
      errors.add('$path: missing in zh');
      continue;
    }
    if (en == null) {
      errors.add('$path: missing in en');
      continue;
    }

    _compareYamlValues(
      path,
      zh.value,
      zh.modifiers,
      en.value,
      en.modifiers,
      errors,
    );
  }
}

void _compareYamlValues(
  String path,
  Object? zhValue,
  Map<String, String> zhModifiers,
  Object? enValue,
  Map<String, String> enModifiers,
  List<String> errors,
) {
  final zhKind = _classifyYamlNode(zhValue, zhModifiers);
  final enKind = _classifyYamlNode(enValue, enModifiers);
  if (zhKind != enKind) {
    errors.add(
      '$path: node kind mismatch (zh=${zhKind.name}, en=${enKind.name})',
    );
    return;
  }
  if (zhKind == _YamlNodeKind.invalid) {
    errors.add('$path: unsupported YAML value type (${zhValue.runtimeType})');
    return;
  }

  final normZhMods = _normalizedModifiers(zhModifiers, zhKind);
  final normEnMods = _normalizedModifiers(enModifiers, enKind);
  if (!_mapsEqual(normZhMods, normEnMods)) {
    errors.add('$path: modifier mismatch (zh=$normZhMods, en=$normEnMods)');
  }

  final isRich =
      normZhMods.containsKey('rich') || normEnMods.containsKey('rich');
  switch (zhKind) {
    case _YamlNodeKind.string:
      final zhParams = _extractBracesParams(
        zhValue as String,
        isRich: isRich,
        path: '$path (zh)',
        errors: errors,
      );
      final enParams = _extractBracesParams(
        enValue as String,
        isRich: isRich,
        path: '$path (en)',
        errors: errors,
      );
      _compareParamMaps(path, zhParams, enParams, errors);
    case _YamlNodeKind.plural:
      final zhParams = _extractPluralParams(
        '$path (zh)',
        zhValue as YamlMap,
        isRich: isRich,
        errors: errors,
      );
      final enParams = _extractPluralParams(
        '$path (en)',
        enValue as YamlMap,
        isRich: isRich,
        errors: errors,
      );
      _compareParamMaps(path, zhParams, enParams, errors);
    case _YamlNodeKind.object:
      _compareYamlMaps(path, zhValue as YamlMap, enValue as YamlMap, errors);
    case _YamlNodeKind.list:
      final zhList = zhValue as YamlList;
      final enList = enValue as YamlList;
      if (zhList.length != enList.length) {
        errors.add(
          '$path: list length mismatch (zh=${zhList.length}, en=${enList.length})',
        );
        return;
      }
      for (var i = 0; i < zhList.length; i++) {
        _compareYamlValues(
          '$path[$i]',
          zhList[i],
          const {},
          enList[i],
          const {},
          errors,
        );
      }
    case _YamlNodeKind.invalid:
      break;
  }
}

Map<String, String> _extractPluralParams(
  String path,
  YamlMap pluralMap, {
  required bool isRich,
  required List<String> errors,
}) {
  if (!pluralMap.containsKey('other')) {
    errors.add('$path: plural map must contain an "other" branch');
  }
  final union = <String, String>{};
  for (final entry in pluralMap.entries) {
    final branch = entry.key.toString();
    final value = entry.value;
    if (value is! String) {
      errors.add('$path.$branch: plural branch value must be a string');
      continue;
    }
    final branchParams = _extractBracesParams(
      value,
      isRich: isRich,
      path: '$path.$branch',
      errors: errors,
    );
    for (final param in branchParams.entries) {
      final prev = union[param.key];
      if (prev != null && prev != param.value) {
        errors.add(
          '$path.$branch: conflicting type annotations for {${param.key}} '
          '(${_fmtType(prev)} vs ${_fmtType(param.value)})',
        );
      } else {
        union[param.key] = param.value;
      }
    }
  }
  return union;
}

Map<String, String> _extractBracesParams(
  String text, {
  required bool isRich,
  required String path,
  required List<String> errors,
}) {
  final params = <String, String>{};
  text.replaceBracesInterpolation(
    replacer: (match) {
      final rawParam = match.substring(1, match.length - 1);
      final String name;
      final String type;
      if (isRich) {
        final colonIndex = rawParam.indexOf(':');
        final parenIndex = rawParam.indexOf('(');
        if (colonIndex != -1 && (parenIndex == -1 || colonIndex < parenIndex)) {
          name = rawParam.substring(0, colonIndex).trim();
          final end = parenIndex == -1 ? rawParam.length : parenIndex;
          type = rawParam.substring(colonIndex + 1, end).trim();
        } else if (parenIndex != -1) {
          name = rawParam.substring(0, parenIndex).trim();
          type = '';
        } else {
          name = rawParam.trim();
          type = '';
        }
      } else {
        final parsed = parseParam(
          rawParam: rawParam,
          defaultType: '',
          caseStyle: null,
        );
        name = parsed.paramName;
        type = parsed.paramType;
      }
      final prev = params[name];
      if (prev != null && prev != type) {
        errors.add(
          '$path: conflicting type annotations for {$name} '
          '(${_fmtType(prev)} vs ${_fmtType(type)})',
        );
      } else {
        params[name] = type;
      }
      return match;
    },
  );
  return params;
}

String _fmtType(String type) => type.isEmpty ? '<untyped>' : type;

String _fmtParamMap(Map<String, String> params) {
  final keys = params.keys.toList()..sort();
  return '{${keys.map((k) => params[k]!.isEmpty ? k : '$k: ${params[k]}').join(', ')}}';
}

void _compareParamMaps(
  String path,
  Map<String, String> zhParams,
  Map<String, String> enParams,
  List<String> errors,
) {
  if (!_mapsEqual(zhParams, enParams)) {
    errors.add(
      '$path: placeholder mismatch (zh=${_fmtParamMap(zhParams)}, en=${_fmtParamMap(enParams)})',
    );
  }
}
