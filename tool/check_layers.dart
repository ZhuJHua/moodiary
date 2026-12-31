import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/source/line_info.dart';
import 'package:yaml/yaml.dart';

const String _baselinePath = 'tool/layer_baseline.txt';
final _directiveUriRe = RegExp(
  r'''^\s*(?:import|export)\s+['"]([^'"]+)['"]''',
  multiLine: true,
);

Iterable<String> appImportTargets(
  String rel,
  String content,
  String pubName,
) sync* {
  final prefix = 'package:$pubName/';
  final base = Uri(path: '/$rel');
  for (final match in _directiveUriRe.allMatches(content)) {
    final uri = match[1]!;
    if (uri.startsWith(prefix)) {
      yield uri.substring(prefix.length);
    } else if (!uri.contains(':')) {
      final resolved = base.resolve(uri).path;
      yield resolved.startsWith('/') ? resolved.substring(1) : resolved;
    }
  }
}

({int layer, String module}) classifyAppFile(String rel) {
  final parts = rel.split('/');
  final module = switch (parts) {
    ['app', 'di', 'app_startup.dart' || 'app_startup.g.dart'] =>
      'app/di/app_startup',
    ['app', final directory, _, ...] when directory != 'di' => 'app/$directory',
    _ => rel,
  };
  final layer = switch (module) {
    'app/build_badge.dart' || 'app/i18n' => 0,
    'app/media' || 'app/picker' || 'app/window' => 1,
    'app/home' || 'app/me' || 'app/settings' => 2,
    'app/shell' => 3,
    'app/router' => 4,
    'app/di/app_startup' => 5,
    'app/di/overrides.dart' => 6,
    'main.dart' => 7,
    _ => -1,
  };
  return (layer: layer, module: module);
}

List<Violation> checkAppImport(String rel, String target) {
  final src = classifyAppFile(rel), dst = classifyAppFile(target);
  if (src.layer >= 0 &&
      dst.layer >= 0 &&
      (dst.layer < src.layer || src.module == dst.module))
    return [];
  return [Violation(rel, dst.module)];
}

class Violation {
  final String src;
  final String dstModule;
  Violation(this.src, this.dstModule);
  String get key => '$src -> $dstModule';
}

const Map<String, int> _pkgLayers = {
  'foundation': 0,
  'core': 1,
  'feature_base': 2,
  'feature': 3,
  'app': 4,
};

const Map<String, int> _featureBaseOrder = {
  'moodiary_models': 0,
  'moodiary_content': 0,
  'moodiary_data': 1,
  'moodiary_components': 2,
  'moodiary_migration': 2,
  'moodiary_preferences': 2,
  'moodiary_tools': 3,
  'moodiary_agent': 4,
  'moodiary_editor': 3,
  'moodiary_startup': 3,
};

const Map<String, int> _coreOrder = {
  'moodiary_i18n': 0,
  'moodiary_router': 0,
  'moodiary_native': 0,
  'moodiary_http': 0,
  'moodiary_storage': 0,
  'moodiary_platform': 1,
  'moodiary_files': 2,
  'moodiary_theme': 3,
};

final RegExp _pkgDepRe = RegExp(
  r'^\s{2}((?:moodiary|fast)_[a-z0-9_]+|mui|mhaptics|flutter_tiptap|license_hook|rust_hook):',
  multiLine: true,
);

List<String> _checkPackageLayers() {
  final layerOf = <String, String>{};
  final depsOf = <String, List<String>>{};

  void collect(String pubspecPath, String layer) {
    final f = File(pubspecPath);
    if (!f.existsSync()) return;
    final text = f.readAsStringSync();
    final name = RegExp(
      r'^name:\s*(\S+)',
      multiLine: true,
    ).firstMatch(text)?.group(1);
    if (name == null) return;
    layerOf[name] = layer;
    final main = text
        .split(RegExp(r'^dev_dependencies:', multiLine: true))
        .first;
    depsOf[name] = _pkgDepRe.allMatches(main).map((m) => m.group(1)!).toList();
  }

  for (final dir in Directory('packages').listSync().whereType<Directory>()) {
    final layer = dir.path.split(Platform.pathSeparator).last;
    if (!_pkgLayers.containsKey(layer)) continue;
    for (final pkg in dir.listSync().whereType<Directory>()) {
      collect('${pkg.path}/pubspec.yaml', layer);
    }
  }
  for (final dir in _appDirs) {
    if (File('$dir/pubspec.yaml').existsSync()) {
      collect('$dir/pubspec.yaml', 'app');
    }
  }

  final out = <String>[];
  for (final entry in depsOf.entries) {
    final src = entry.key;
    final srcLayer = _pkgLayers[layerOf[src]]!;
    for (final dst in entry.value) {
      final dstLayerName = layerOf[dst];
      if (dstLayerName == null) {
        out.add('$src -> $dst（依赖了不在 workspace 里的本地包）');
        continue;
      }
      final dstLayer = _pkgLayers[dstLayerName]!;
      if (dstLayer < srcLayer) continue;
      if (dstLayer > srcLayer) {
        out.add('$src（${layerOf[src]}）-> $dst（$dstLayerName）：下层依赖上层');
        continue;
      }
      if (layerOf[src] == 'foundation' &&
          (dst == 'rust_hook' || dst == 'mhaptics') &&
          _nativePkgOwners[dst]!.contains(src)) {
        continue;
      }
      if (layerOf[src] == 'feature_base' || layerOf[src] == 'core') {
        final order = layerOf[src] == 'core' ? _coreOrder : _featureBaseOrder;
        final s = order[src], d = order[dst];
        if (s != null && d != null && d < s) continue;
        out.add('$src -> $dst：${layerOf[src]} 层内部次序违规');
      } else {
        out.add('$src -> $dst：同层互引（${layerOf[src]} 层不允许）');
      }
    }
  }
  out.sort();
  return out;
}

const Map<String, Set<String>> _nativePkgOwners = {
  'rust_hook': {
    'fast_core',
    'fast_crypto',
    'fast_image',
    'fast_llama',
    'fast_press',
    'fast_zip',
  },
  'fast_press': {'moodiary_export'},
  'fast_zip': {'moodiary_export', 'moodiary_sync'},
  'fast_llama': {'moodiary_local_ai'},
  'mhaptics': {'mui'},
};

const Set<String> _strictNativePkgOwners = {'mhaptics', 'fast_llama'};

List<String> findNativePkgOwnerViolations({
  required String pkgName,
  required String pubspecContent,
  required Set<String> appPubNames,
}) {
  final main = pubspecContent
      .split(RegExp(r'^dev_dependencies:', multiLine: true))
      .first;
  final out = <String>[];
  for (final entry in _nativePkgOwners.entries) {
    final dep = entry.key;
    if (pkgName == dep) continue;
    if (!RegExp('^\\s{2}$dep:', multiLine: true).hasMatch(main)) continue;
    if (entry.value.contains(pkgName)) continue;
    final allowApps = !_strictNativePkgOwners.contains(dep);
    if (allowApps && appPubNames.contains(pkgName)) continue;
    out.add(
      '$pkgName -> $dep：该包只属于 ${entry.value.join('/')}'
      '${allowApps ? '（与 app 组合根）' : ''}',
    );
  }
  return out;
}

List<String> _checkNativePkgOwners() {
  final out = <String>[];
  final pubspecs = <String>[
    for (final dir in Directory('packages').listSync().whereType<Directory>())
      for (final pkg in dir.listSync().whereType<Directory>())
        '${pkg.path}/pubspec.yaml',
    for (final dir in _appDirs) '$dir/pubspec.yaml',
  ];
  final appNames = _appPubNames.values.toSet();
  for (final path in pubspecs) {
    final f = File(path);
    if (!f.existsSync()) continue;
    final text = f.readAsStringSync();
    final name = RegExp(
      r'^name:\s*(\S+)',
      multiLine: true,
    ).firstMatch(text)?.group(1);
    if (name == null) continue;
    out.addAll(
      findNativePkgOwnerViolations(
        pkgName: name,
        pubspecContent: text,
        appPubNames: appNames,
      ),
    );
  }
  out.sort();
  return out;
}

const List<String> _appDirs = ['mobile', 'desktop'];

final Map<String, String> _appPubNames = {
  for (final dir in _appDirs)
    if (File('$dir/pubspec.yaml').existsSync())
      dir: RegExp(
        r'^name:\s*(\S+)',
        multiLine: true,
      ).firstMatch(File('$dir/pubspec.yaml').readAsStringSync())!.group(1)!,
};

final Map<String, List<File>> _dartFileCache = {};
final Map<String, ({CompilationUnit unit, LineInfo lineInfo})> _astCache = {};

({CompilationUnit unit, LineInfo lineInfo}) _parseDartFile(File file) {
  final path = file.path.replaceAll('\\', '/');
  return _astCache.putIfAbsent(path, () {
    final parsed = parseString(
      content: file.readAsStringSync(),
      throwIfDiagnostics: false,
    );
    return (unit: parsed.unit, lineInfo: parsed.lineInfo);
  });
}

final _workspaceDirs = [
  for (final layer in Directory('packages').listSync().whereType<Directory>())
    for (final pkg in layer.listSync().whereType<Directory>())
      if (File('${pkg.path}/pubspec.yaml').existsSync()) pkg.path,
  ..._appPubNames.keys,
];

final _sectionHeader = RegExp(r'^([a-zA-Z0-9_-]+):');
final _depKey = RegExp(r'^\s{2}([a-z0-9_]+):');

Iterable<({String section, String name})> _pubspecDeps(String text) sync* {
  var section = '';
  for (final line in text.split('\n')) {
    final header = _sectionHeader.firstMatch(line);
    if (header != null) section = header[1]!;
    if (!const {
      'dependencies',
      'dev_dependencies',
      'dependency_overrides',
    }.contains(section)) {
      continue;
    }
    final key = _depKey.firstMatch(line);
    if (key != null) yield (section: section, name: key[1]!);
  }
}

final _manualRoot = RegExp(
  r'\b(ProviderContainer|UncontrolledProviderScope)(?:\s*\(|\s*\.\s*new\b)',
);

List<String> findManualRootContainerInDart(String content, String filePath) {
  final code = content
      .split('\n')
      .map((line) => line.trimLeft().startsWith('//') ? '' : line)
      .join('\n');
  return [
    for (final match in _manualRoot.allMatches(code))
      '$filePath:${'\n'.allMatches(code.substring(0, match.start)).length + 1}: ${match[1]}',
  ];
}

const _mui = 'packages/foundation/mui/';
const _pickerScope = 'mobile/lib/app/picker/picker_scope.dart';
const _pinInput =
    'packages/feature/moodiary_sync/lib/src/presentation/lan/lan_widgets.dart';
const _widgetPrimitives = {
  'EditableText': 'MField',
  'SelectableRegion': 'MSelectionArea',
  'RawDialogRoute': 'MSheet, MAlert or MPopover',
};

Iterable<String> checkUiBoundary(String source, String path) =>
    _checkUiBoundaryUnit(
      parseString(content: source, throwIfDiagnostics: false).unit,
      path,
    );

Iterable<String> _checkUiBoundaryUnit(CompilationUnit unit, String path) sync* {
  for (final directive in unit.directives.whereType<NamespaceDirective>()) {
    for (final literal in [
      directive.uri,
      for (final config in directive.configurations) config.uri,
    ]) {
      final uri = literal.stringValue;
      if (uri == null) continue;
      final target = Uri.parse('/$path')
          .resolve(uri)
          .normalizePath()
          .toString();
      final forbidden = switch (target) {
        final value when value.startsWith('package:m3_color_utilities/') =>
          true,
        'package:flutter/material.dart' ||
        'package:flutter/cupertino.dart' => true,
        final value when value.startsWith('package:material_ui/') => true,
        // wechat_assets_picker reads the SDK's Material strings.
        'package:flutter_localizations/flutter_localizations.dart' =>
          path != _pickerScope &&
              !directive.combinators.whereType<ShowCombinator>().any(
                (show) => show.shownNames.every(
                  (name) => !name.name.contains('Material'),
                ),
              ),
        final value
            when value.startsWith('package:flutter_localizations/') &&
                value.contains('material_localizations') =>
          true,
        // The standalone editor uses Cupertino selection controls.
        final value when value.startsWith('package:cupertino_ui/') =>
          !path.startsWith('packages/foundation/flutter_tiptap/'),
        _ => false,
      };
      if (forbidden)
        yield '$path:${unit.lineInfo.getLocation(literal.offset).lineNumber}: $uri';
    }
  }
  if (path.startsWith(_mui) || !path.contains('/lib/')) return;
  for (final declaration in unit.declarations) {
    for (
      var token = declaration.firstTokenAfterCommentAndMetadata;
      token.offset <= declaration.endToken.offset && !token.isEof;
      token = token.next!
    ) {
      final replacement = _widgetPrimitives[token.lexeme];
      if (replacement == null) continue;
      // The six-cell LAN PIN owns its hidden editor, keyboard and semantics.
      if (path == _pinInput && token.lexeme == 'EditableText') continue;
      yield '$path:${unit.lineInfo.getLocation(token.offset).lineNumber}: ${token.lexeme} → $replacement';
    }
  }
}

Iterable<String> _checkUiBoundaries() sync* {
  for (final dir in ['', for (final pkg in _workspaceDirs) '$pkg/']) {
    for (final tree in ['lib', 'test', 'integration_test', 'tool', 'hook']) {
      for (final file in _dartFiles('$dir$tree')) {
        yield* _checkUiBoundaryUnit(
          _parseDartFile(file).unit,
          file.path.replaceAll('\\', '/'),
        );
      }
    }
  }
}

List<String> _checkNoManualRootContainer() => [
  for (final dir in _workspaceDirs)
    for (final file in _dartFiles('$dir/lib'))
      if (!file.path.endsWith('.g.dart') &&
          !file.path.endsWith('.freezed.dart'))
        ...findManualRootContainerInDart(file.readAsStringSync(), file.path),
];

List<String> findUnusedWorkspaceDeps({
  required String pkgName,
  required String pubspecContent,
  required Set<String> workspacePackages,
  required Set<String> libReferencedPkgs,
  required Set<String> testReferencedPkgs,
  required Set<String> hookReferencedPkgs,
  required Set<String> analysisOptionPkgs,
  Set<String> allowedDevDeps = const {},
}) {
  final production = {
    ...libReferencedPkgs,
    ...hookReferencedPkgs,
    ...analysisOptionPkgs,
  };
  final development = {...production, ...testReferencedPkgs, ...allowedDevDeps};
  return [
    for (final dep in _pubspecDeps(pubspecContent))
      if (workspacePackages.contains(dep.name) &&
          switch (dep.section) {
            'dependencies' => !production.contains(dep.name),
            'dev_dependencies' => !development.contains(dep.name),
            _ => false,
          })
        '$pkgName: unused ${dep.section}: ${dep.name}',
  ];
}

final _dartPackageDirective = RegExp(
  r'''^\s*(?:import|export)\s+['"]package:([a-z0-9_]+)/''',
  multiLine: true,
);
final _analysisIncludeDirective = RegExp(
  r'''^\s*include:\s*['"]?package:([a-z0-9_]+)/''',
  multiLine: true,
);

Set<String> referencedDartPkgsInSource(String content) => {
  for (final match in _dartPackageDirective.allMatches(content)) match[1]!,
};

Set<String> _referencedDartPkgs(Iterable<File> files) => {
  for (final file in files)
    ...referencedDartPkgsInSource(file.readAsStringSync()),
};

Set<String> _referencedAnalysisPkgs(File file) => {
  if (file.existsSync())
    for (final match in _analysisIncludeDirective.allMatches(
      file.readAsStringSync(),
    ))
      match[1]!,
};

List<String> _checkUnusedWorkspaceDeps() {
  final specs = {
    for (final dir in ['.', ..._workspaceDirs])
      dir: File('$dir/pubspec.yaml').readAsStringSync(),
  };
  final namePattern = RegExp(r'^name:\s*(\S+)', multiLine: true);
  final names = {
    for (final dir in _workspaceDirs) namePattern.firstMatch(specs[dir]!)![1]!,
  };
  return [
    for (final entry in specs.entries)
      ...findUnusedWorkspaceDeps(
        pkgName: namePattern.firstMatch(entry.value)![1]!,
        pubspecContent: entry.value,
        workspacePackages: names,
        libReferencedPkgs: _referencedDartPkgs(_dartFiles('${entry.key}/lib')),
        testReferencedPkgs: _referencedDartPkgs([
          ..._dartFiles('${entry.key}/test'),
          if (entry.key == '.') ..._dartFiles('tool'),
        ]),
        hookReferencedPkgs: _referencedDartPkgs(
          _dartFiles('${entry.key}/hook'),
        ),
        analysisOptionPkgs: _referencedAnalysisPkgs(
          File('${entry.key}/analysis_options.yaml'),
        ),
        // Pulls the SQLite hooks and mui test assets into the root's test run.
        allowedDevDeps: entry.key == '.'
            ? const {'moodiary_data', 'mui'}
            : const {},
      ),
  ];
}

List<File> _dartFiles(String root) {
  return _dartFileCache.putIfAbsent(root, () {
    final dir = Directory(root);
    if (!dir.existsSync()) return const [];
    const skip = {'.dart_tool', 'build', 'target', '.git'};
    final out = <File>[];
    void walk(Directory d) {
      for (final entity in d.listSync(followLinks: false)) {
        final name = entity.path.replaceAll('\\', '/').split('/').last;
        if (entity is Directory) {
          if (!skip.contains(name)) walk(entity);
        } else if (entity is File && entity.path.endsWith('.dart')) {
          out.add(entity);
        }
      }
    }

    walk(dir);
    return out;
  });
}

final _glassPluginDirective = RegExp(
  r"""^\s*(import|export)\s+['"]package:(glassmorphism|liquid_glass_widgets)/""",
  multiLine: true,
);

List<String> _checkGlassPluginBoundary() {
  final violations = <String>[];
  for (final root in ['packages', ..._appDirs]) {
    for (final file in _dartFiles(root)) {
      final path = file.path.replaceAll('\\', '/');
      final isMui = path.startsWith('packages/foundation/mui/');
      for (final match in _glassPluginDirective.allMatches(
        file.readAsStringSync(),
      )) {
        if (!isMui || match[1] == 'export') {
          violations.add('$path: ${match[1]} ${match[2]}');
        }
      }
    }
  }
  return violations;
}

const Map<String, Set<String>> _rustFacadeOwners = {
  'http': {'moodiary_http'},
  'sync': {'moodiary_sync'},
  'llm': {'moodiary_assistant'},
  'graph': {'moodiary_diary'},
};

final RegExp _rustFacadeRe = RegExp(
  r"""^\s*(?:import|export)\s+['"]package:fast_core/([a-z_]+)\.dart['"]""",
  multiLine: true,
);

final RegExp _rustDeepRe = RegExp(
  r"""^\s*(?:import|export)\s+['"]package:fast_core/src/""",
  multiLine: true,
);

List<String> _checkRustFacades() {
  final out = <String>[];
  for (final root in [
    for (final dir in _appDirs) ...['$dir/lib', '$dir/test'],
    'packages',
  ]) {
    for (final entity in _dartFiles(root)) {
      final rel = entity.path.replaceAll('\\', '/');
      if (rel.contains('packages/foundation/fast_core/')) continue;
      if (rel.endsWith('.g.dart') || rel.endsWith('.freezed.dart')) continue;

      final String owner;
      final appDir = _appDirs.where((d) => rel.startsWith('$d/')).firstOrNull;
      if (appDir != null) {
        owner = _appPubNames[appDir]!;
      } else {
        final parts = rel.split('/');
        if (parts.length < 3) continue;
        owner = parts[2];
      }

      final content = entity.readAsStringSync();
      if (_rustDeepRe.hasMatch(content)) {
        out.add('$rel：绕过门面深入了 package:fast_core/src/');
      }
      for (final m in _rustFacadeRe.allMatches(content)) {
        final facade = m.group(1)!;
        final owners = _rustFacadeOwners[facade];
        if (owners == null) continue;
        if (owners.contains(owner)) continue;
        out.add(
          '$rel（$owner）-> fast_core/$facade.dart：'
          '该门面只属于 ${owners.join('/')}',
        );
      }
    }
  }
  out.sort();
  return out;
}

const Map<String, String> _themeAllowlist = {
  'packages/feature_base/moodiary_editor/lib/src/editor/style.dart':
      '文档样式由宿主传入 MuiColors 角色与排版参数',
  'packages/foundation/flutter_tiptap/lib/': '独立编辑器包不依赖 mui，样式全部由宿主传入',
  'packages/feature/moodiary_sync/lib/src/presentation/storage/storage_palette.dart':
      '存储分类色板：设计稿固定的分类编码，按主题明暗切换',
  'packages/foundation/mui/lib/src/themes/': 'mui 的主题层就是色板与 token 的定义处',
  'packages/feature_base/moodiary_startup/lib/src/presentation/boot_failure_page.dart':
      '启动失败兜底页：主题系统此刻可能正是坏掉的那一环，刻意零依赖、硬编码配色',
  'mobile/lib/app/build_badge.dart': 'Alpha 环境角标，固定绿色，不随主题变化',
  'packages/foundation/fast_image/lib/src/tile_debug.dart':
      '看图页 tile 调试叠层：颜色是 tile 状态编码，画在照片上，不跟主题',
  'packages/feature_base/moodiary_components/lib/src/common/video/':
      '播放器暗房：控件叠在任意画面上，白色前景是对的',
  'packages/feature_base/moodiary_components/lib/src/common/image_browser.dart':
      '图片浏览暗房，同上',
  'packages/feature_base/moodiary_components/lib/src/mood_palette.dart':
      '心情色板：固定设计色及其对比前景，按主题明暗切换',
  'packages/foundation/mui/lib/src/components/data/category_color.dart':
      '分类哈希色板 + 由它派生前景色的唯一算处',
  'packages/foundation/mui/lib/src/components/controls/swatch_row.dart':
      '通用色板展示默认的分类色',
  'packages/foundation/mui/lib/src/components/data/file_type_icon.dart':
      'Dosis 角标：字号由轮廓几何反算并钉死 noScaling，不走排版档',
};
final List<(RegExp, String)> _themeBans = [
  (
    RegExp(r'(^|[^A-Za-z0-9_.])M?Colors\.(?!transparent\b|readableOn\b)'),
    'Colors.*/MColors.* → context.theme.colors.<角色>',
  ),
  (
    RegExp(r'(^|[^A-Za-z0-9_])Theme\.of\([^)]*\)\.(colorScheme|textTheme)'),
    'Theme.of(...).colorScheme/textTheme → context.theme.colors / context.theme.typography',
  ),
  (
    RegExp(r'(^|[^A-Za-z0-9_])TextStyle\s*\('),
    '裸 TextStyle( → context.theme.typography.<级>.<角色>',
  ),
  (
    RegExp(r'fontWeight\s*:'),
    'fontWeight: → 排版角色的 .emphasized（可变字体下 fontWeight 会被 fontVariations 吃掉）',
  ),
  (
    RegExp(r'(^|[^A-Za-z0-9_])Color\(0x(?!00)'),
    'Color(0x…) → context.theme.colors.<角色>',
  ),
];

List<String> findThemePurityViolations(String rel, String content) {
  final out = <String>[];
  final lines = content.split('\n');
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    if (line.trimLeft().startsWith('//')) continue;
    for (final (re, hint) in _themeBans) {
      if (re.hasMatch(line)) {
        out.add('$rel:${i + 1}: $hint\n      ${line.trim()}');
      }
    }
  }
  return out;
}

List<String> _checkThemePurity() {
  final out = <String>[];
  for (final root in [for (final dir in _appDirs) '$dir/lib', 'packages']) {
    for (final entity in _dartFiles(root)) {
      final rel = entity.path.replaceAll('\\', '/');
      if (!rel.contains('/lib/')) continue;
      if (rel.endsWith('.g.dart') || rel.endsWith('.freezed.dart')) continue;
      if (_themeAllowlist.keys.any(rel.startsWith)) continue;
      out.addAll(findThemePurityViolations(rel, entity.readAsStringSync()));
    }
  }
  out.sort();
  return out;
}

const Set<String> _mobileOnlyPlugins = {
  'photo_manager',
  'wechat_assets_picker',
  'wechat_picker_library',
  'wechat_camera_picker',
  'image_picker',
  'flutter_displaymode',
};

const _desktopOnlyPlugins = {
  'window_manager',
  'nativeapi',
  'video_player_win',
  'just_audio_windows',
};

List<String> findPlatformPluginViolations(String dir, String pubspec) => [
  for (final plugin in {
    if (dir != 'mobile') ..._mobileOnlyPlugins,
    if (dir != 'desktop') ..._desktopOnlyPlugins,
  })
    if (RegExp('^  $plugin:', multiLine: true).hasMatch(pubspec))
      '$dir -> $plugin',
];

List<String> _checkPlatformPlugins() => [
  for (final dir in _workspaceDirs)
    ...findPlatformPluginViolations(
      dir,
      File('$dir/pubspec.yaml').readAsStringSync(),
    ),
]..sort();

const _sharedPages = {'BootFailurePage', 'RouteErrorPage', 'MVideoPlayerPage'};
final _publicClass = RegExp(
  r'^(?:(?:abstract|base|final|interface|sealed) )*class ([A-Z]\w*)',
  multiLine: true,
);
final _platformPrefix = RegExp(r'^(Mobile|Desktop)[A-Z]');

/// Folders name features; the platform is a prefix on the file and its classes.
List<String> findPlatformNamingViolations(String rel, String source) {
  final segments = rel.split('/');
  final file = segments.last;
  final platform = file.startsWith('mobile_')
      ? 'Mobile'
      : file.startsWith('desktop_')
      ? 'Desktop'
      : segments.first == 'mobile'
      ? 'Mobile'
      : segments.first == 'desktop'
      ? 'Desktop'
      : null;
  final code = source
      .split('\n')
      .where((line) => !line.trimLeft().startsWith('//'))
      .join('\n');
  final shared = segments.first == 'packages';
  final other = platform == 'Mobile' ? 'Desktop' : 'Mobile';
  return [
    if (shared)
      for (final folder in {'mobile', 'desktop'})
        if (segments.contains(folder)) '$rel: 按功能分文件夹，不设 $folder/',
    if (shared)
      for (final match in _publicClass.allMatches(code))
        if (_platformPrefix.firstMatch(match[1]!)?[1] case final prefix?
            when prefix != platform)
          '$rel: ${match[1]} 应放在 ${prefix.toLowerCase()}_*.dart'
        else if (match[1]!.endsWith('Page') &&
            !_platformPrefix.hasMatch(match[1]!) &&
            !_sharedPages.contains(match[1]))
          '$rel: ${match[1]} 缺少 Mobile / Desktop 前缀，两端共用的页面加进 _sharedPages',
    if (platform != null)
      for (final name in {
        for (final match in RegExp('\\b$other[A-Z]\\w*').allMatches(code))
          match[0]!,
      })
        '$rel: $platform 代码引用了 $name',
  ];
}

List<String> _checkPlatformNaming() => [
  for (final root in [
    for (final dir in _appDirs) '$dir/lib',
    'packages/core',
    'packages/feature_base',
    'packages/feature',
  ])
    for (final entity in _dartFiles(root))
      if (entity.path.replaceAll('\\', '/') case final rel
          when rel.contains('/lib/') &&
              !rel.endsWith('.g.dart') &&
              !rel.endsWith('.freezed.dart'))
        ...findPlatformNamingViolations(rel, entity.readAsStringSync()),
]..sort();

final RegExp _testingImportRe = RegExp(
  r"""^\s*(?:import|export)\s+['"]package:(?:(?:moodiary|fast)_\w+|mui)/testing\.dart['"]""",
  multiLine: true,
);

List<String> _checkTestingImports() {
  final out = <String>[];
  for (final root in [for (final dir in _appDirs) '$dir/lib', 'packages']) {
    for (final entity in _dartFiles(root)) {
      final rel = entity.path.replaceAll('\\', '/');
      if (!rel.contains('/lib/')) continue;
      if (rel.endsWith('/lib/testing.dart')) continue;
      final content = entity.readAsStringSync();
      const muiLib = 'packages/foundation/mui/lib/';
      if (_testingImportRe.hasMatch(content) ||
          (rel.startsWith(muiLib) &&
              appImportTargets(
                rel.substring(muiLib.length),
                content,
                'mui',
              ).contains('testing.dart'))) {
        out.add(rel);
      }
    }
  }
  return out;
}

List<String> _checkEmptyTestDirs() {
  final out = <String>[];
  final candidates = [
    for (final layerDir in Directory(
      'packages',
    ).listSync().whereType<Directory>())
      ...layerDir.listSync().whereType<Directory>(),
    for (final dir in _appDirs)
      if (Directory(dir).existsSync()) Directory(dir),
  ];
  for (final pkg in candidates) {
    final testDir = Directory('${pkg.path}/test');
    if (!testDir.existsSync()) continue;
    final hasTest = testDir
        .listSync(recursive: true, followLinks: false)
        .any((e) => e is File && e.path.endsWith('_test.dart'));
    if (!hasTest) {
      out.add('${pkg.path.replaceAll('\\', '/')}/test');
    }
  }
  return out;
}

const Map<String, String> _radiusAllowlist = {
  'packages/feature_base/moodiary_startup/lib/src/presentation/boot_failure_page.dart':
      '启动失败兜底页无 MuiTheme，刻意零依赖',
  'packages/feature_base/moodiary_components/lib/src/common/mood_glyph.dart':
      '自定义矢量表情路径圆弧，不属组件圆角',
  'packages/feature/moodiary_export/lib/src/presentation/image/card_style.dart':
      '离屏分享长图固定像素排版规范',
};

double? _numericLiteralValue(Expression expression) {
  if (expression is IntegerLiteral) return expression.value?.toDouble();
  if (expression is DoubleLiteral) return expression.value;
  return null;
}

class _BusinessRadiusVisitor extends RecursiveAstVisitor<void> {
  _BusinessRadiusVisitor(this.rel, this.lineInfo);

  final String rel;
  final LineInfo lineInfo;
  final violations = <String>[];

  void _checkCircular(
    AstNode node,
    String name,
    ArgumentList arguments, {
    String? typeName,
  }) {
    if (name != 'circular') return;
    if (typeName != null &&
        typeName != 'BorderRadius' &&
        typeName != 'Radius' &&
        typeName != 'MuiShape' &&
        typeName != 'MClip') {
      return;
    }
    Expression? radiusExpr;
    if (typeName == 'MClip') {
      for (final arg in arguments.arguments) {
        if (arg is NamedArgument && arg.name.lexeme == 'radius') {
          radiusExpr = arg.argumentExpression;
          break;
        }
      }
    } else if (typeName == 'MuiShape') {
      if (arguments.arguments.isNotEmpty) {
        final first = arguments.arguments.first;
        if (first is Expression) radiusExpr = first;
      }
    } else if (arguments.arguments.length == 1) {
      final arg = arguments.arguments.first;
      final expr = arg is NamedArgument ? arg.argumentExpression : arg;
      if (expr is Expression) radiusExpr = expr;
    }
    if (radiusExpr == null) return;
    final value = _numericLiteralValue(radiusExpr);
    if (value == null || value <= 2) return;
    final line = lineInfo.getLocation(node.offset).lineNumber;
    violations.add(
      '$rel:$line 禁止裸数字圆角 ${node.toSource()} → 使用 theme.containerRadius / MuiRadius.forHeight / MuiRadius.inside / theme.radii.* / StadiumBorder',
    );
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final ctor = node.constructorName;
    final name = ctor.name?.name;
    if (name != null) {
      _checkCircular(
        node,
        name,
        node.argumentList,
        typeName: ctor.type.name.lexeme,
      );
    }
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final target = node.target;
    final typeName = target is SimpleIdentifier ? target.name : null;
    if (typeName == 'BorderRadius' ||
        typeName == 'Radius' ||
        typeName == 'MuiShape' ||
        typeName == 'MClip') {
      _checkCircular(
        node,
        node.methodName.name,
        node.argumentList,
        typeName: typeName,
      );
    }
    super.visitMethodInvocation(node);
  }

  @override
  void visitDotShorthandConstructorInvocation(
    DotShorthandConstructorInvocation node,
  ) {
    _checkCircular(node, node.constructorName.name, node.argumentList);
    super.visitDotShorthandConstructorInvocation(node);
  }

  @override
  void visitDotShorthandInvocation(DotShorthandInvocation node) {
    _checkCircular(node, node.memberName.name, node.argumentList);
    super.visitDotShorthandInvocation(node);
  }
}

List<String> businessRadiusViolations(String rel, String source) {
  final parsed = parseString(content: source, throwIfDiagnostics: false);
  return _businessRadiusViolationsUnit(rel, parsed.unit, parsed.lineInfo);
}

List<String> _businessRadiusViolationsUnit(
  String rel,
  CompilationUnit unit,
  LineInfo lineInfo,
) {
  final visitor = _BusinessRadiusVisitor(rel, lineInfo);
  unit.accept(visitor);
  return visitor.violations;
}

List<String> _checkBusinessRadiusLiterals() {
  final out = <String>[];
  for (final root in [
    for (final dir in _appDirs) '$dir/lib',
    'packages/feature_base',
    'packages/feature',
  ]) {
    for (final entity in _dartFiles(root)) {
      final rel = entity.path.replaceAll('\\', '/');
      if (!rel.contains('/lib/')) continue;
      if (rel.endsWith('.g.dart') || rel.endsWith('.freezed.dart')) continue;
      if (_radiusAllowlist.keys.any(rel.startsWith)) continue;
      final parsed = _parseDartFile(entity);
      out.addAll(
        _businessRadiusViolationsUnit(rel, parsed.unit, parsed.lineInfo),
      );
    }
  }
  out.sort();
  return out;
}

const Set<String> _i18nPluralBranchKeys = {
  'zero',
  'one',
  'two',
  'few',
  'many',
  'other',
};
final RegExp _i18nModifierRe = RegExp(r'^([\w-]+)\((.+)\)$');
final RegExp _i18nLinkedRe = RegExp(
  r'(?<!\\)@:(?:(\.?\w[\w|.]*\w|\.?\w)|\{(\.?\w[\w|.]*\w|\.?\w)\})',
);
final RegExp _i18nYamlFileRe = RegExp(r'^([a-zA-Z0-9]+)_(zh|en)\.i18n\.yaml$');

class _I18nCatalogSpec {
  const _I18nCatalogSpec({
    required this.name,
    required this.yamlDir,
    required this.namespaced,
    required this.rootClassName,
    required this.enumName,
    required this.scanRoots,
    required this.propertyNames,
    this.topLevelIdentifiers = const {},
    this.staticAccessorMethods = const {},
    this.staticAccessorProperties = const {},
    this.excludePathPrefixes = const [],
  });

  final String name;
  final String yamlDir;
  final bool namespaced;
  final String rootClassName;
  final String enumName;
  final List<String> scanRoots;
  final Set<String> propertyNames;
  final Set<String> topLevelIdentifiers;
  final Map<String, Set<String>> staticAccessorMethods;
  final Map<String, Set<String>> staticAccessorProperties;
  final List<String> excludePathPrefixes;
}

const List<_I18nCatalogSpec> _i18nCatalogSpecs = [
  _I18nCatalogSpec(
    name: 'moodiary_i18n',
    yamlDir: 'packages/core/moodiary_i18n/lib/src/i18n',
    namespaced: true,
    rootClassName: 'Translations',
    enumName: 'AppLocale',
    scanRoots: ['packages', 'mobile', 'desktop'],
    excludePathPrefixes: ['packages/foundation/'],
    propertyNames: {'l10n', 'translations'},
    topLevelIdentifiers: {'l10n'},
    staticAccessorMethods: {
      'AppLocaleController': {'translationsOf', 'forLocale'},
    },
    staticAccessorProperties: {
      'AppLocaleController': {'currentTranslations'},
    },
  ),
  _I18nCatalogSpec(
    name: 'mui',
    yamlDir: 'packages/foundation/mui/lib/src/i18n',
    namespaced: false,
    rootClassName: 'MuiLocalizationsData',
    enumName: 'MuiLocale',
    scanRoots: ['packages', 'mobile', 'desktop'],
    propertyNames: {'muiL10n'},
    staticAccessorMethods: {
      'MuiLocalizations': {'of'},
    },
  ),
  _I18nCatalogSpec(
    name: 'desktop',
    yamlDir: 'desktop/lib/app/i18n',
    namespaced: false,
    rootClassName: 'DesktopTranslations',
    enumName: 'DesktopLocale',
    scanRoots: ['desktop'],
    propertyNames: {'desktopL10n'},
    topLevelIdentifiers: {'desktopL10n'},
  ),
  _I18nCatalogSpec(
    name: 'mobile/picker',
    yamlDir: 'mobile/lib/app/picker/i18n',
    namespaced: false,
    rootClassName: 'PickerTranslations',
    enumName: 'PickerLocale',
    scanRoots: ['mobile'],
    propertyNames: {'pickerL10n'},
    topLevelIdentifiers: {'pickerL10n'},
  ),
];

String _capitalize(String s) =>
    s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';

String _stripI18nModifiers(String rawKey) =>
    _i18nModifierRe.firstMatch(rawKey)?.group(1) ?? rawKey;

bool _hasI18nMapModifier(String rawKey) {
  final modStr = _i18nModifierRe.firstMatch(rawKey)?.group(2);
  if (modStr == null) return false;
  return modStr.split(',').any((m) => m.trim() == 'map');
}

class _I18nCatalog {
  _I18nCatalog(this.rootClassName)
    : classNameToPath = {
        rootClassName: '',
        '${rootClassName}Zh': '',
        '${rootClassName}En': '',
      };

  final String rootClassName;
  final Set<String> leafKeys = {};
  final Set<String> objectPaths = {};
  final Map<String, String> classNameToPath;
  final Map<String, Set<String>> links = {};

  static _I18nCatalog loadFromSpec(_I18nCatalogSpec spec) {
    final catalog = _I18nCatalog(spec.rootClassName);
    final dir = Directory(spec.yamlDir);
    if (!dir.existsSync()) return catalog;

    if (spec.namespaced) {
      final files = dir.listSync(recursive: false).whereType<File>().toList()
        ..sort((a, b) => a.path.compareTo(b.path));
      final enFiles = <(String, File)>[];

      for (final file in files) {
        final name = file.path.replaceAll('\\', '/').split('/').last;
        final match = _i18nYamlFileRe.firstMatch(name);
        if (match == null) continue;
        final ns = match.group(1)!;
        final locale = match.group(2)!;
        if (locale == 'zh') {
          final doc = loadYaml(file.readAsStringSync());
          if (doc is YamlMap) {
            catalog.objectPaths.add(ns);
            catalog._registerObjectClassNames(ns);
            catalog._collectStructure(ns, ns, doc);
          }
        } else {
          enFiles.add((ns, file));
        }
      }

      // Collect @: links from both zh (already collected) and en YAML files.
      for (final (ns, file) in enFiles) {
        final doc = loadYaml(file.readAsStringSync());
        if (doc is YamlMap) {
          catalog._collectLinksOnly(ns, ns, doc);
        }
      }
    } else {
      final zhFile = File('${spec.yamlDir}/zh.i18n.yaml');
      if (zhFile.existsSync()) {
        final doc = loadYaml(zhFile.readAsStringSync());
        if (doc is YamlMap) {
          catalog._collectStructure(null, '', doc);
        }
      }
      final enFile = File('${spec.yamlDir}/en.i18n.yaml');
      if (enFile.existsSync()) {
        final doc = loadYaml(enFile.readAsStringSync());
        if (doc is YamlMap) {
          catalog._collectLinksOnly(null, '', doc);
        }
      }
    }
    return catalog;
  }

  void _registerObjectClassNames(String objPath) {
    final dollarPath = objPath.replaceAll('.', r'$');
    final pascalPath = objPath.split('.').map(_capitalize).join();
    for (final suffix in ['zh', 'en']) {
      classNameToPath['$rootClassName\$$dollarPath\$$suffix'] = objPath;
      classNameToPath['_$rootClassName\$$dollarPath\$$suffix'] = objPath;
    }
    for (final suffix in ['Zh', 'En']) {
      classNameToPath['$rootClassName$pascalPath$suffix'] = objPath;
      classNameToPath['_$rootClassName$pascalPath$suffix'] = objPath;
    }
  }

  void _collectStructure(String? ns, String prefix, YamlMap map) {
    for (final entry in map.entries) {
      final rawKey = entry.key.toString();
      final key = _stripI18nModifiers(rawKey);
      final path = prefix.isEmpty ? key : '$prefix.$key';
      final value = entry.value;
      if (value is YamlMap) {
        final isMap = _hasI18nMapModifier(rawKey);
        final isPlural =
            !isMap &&
            value.isNotEmpty &&
            value.keys.every(
              (k) => _i18nPluralBranchKeys.contains(k.toString()),
            );
        if (isPlural || isMap) {
          leafKeys.add(path);
          for (final branch in value.values) {
            if (branch is String) _recordLinks(ns, path, branch);
          }
        } else {
          objectPaths.add(path);
          _registerObjectClassNames(path);
          _collectStructure(ns, path, value);
        }
      } else if (value is YamlList) {
        leafKeys.add(path);
        for (final item in value) {
          if (item is String) _recordLinks(ns, path, item);
        }
      } else if (value is String) {
        leafKeys.add(path);
        _recordLinks(ns, path, value);
      }
    }
  }

  void _collectLinksOnly(String? ns, String prefix, YamlMap map) {
    for (final entry in map.entries) {
      final rawKey = entry.key.toString();
      final key = _stripI18nModifiers(rawKey);
      final path = prefix.isEmpty ? key : '$prefix.$key';
      final value = entry.value;
      if (value is YamlMap) {
        final isMap = _hasI18nMapModifier(rawKey);
        final isPlural =
            !isMap &&
            value.isNotEmpty &&
            value.keys.every(
              (k) => _i18nPluralBranchKeys.contains(k.toString()),
            );
        if (isPlural || isMap) {
          for (final branch in value.values) {
            if (branch is String) _recordLinks(ns, path, branch);
          }
        } else {
          _collectLinksOnly(ns, path, value);
        }
      } else if (value is YamlList) {
        for (final item in value) {
          if (item is String) _recordLinks(ns, path, item);
        }
      } else if (value is String) {
        _recordLinks(ns, path, value);
      }
    }
  }

  void _recordLinks(String? ns, String referrerPath, String text) {
    for (final match in _i18nLinkedRe.allMatches(text)) {
      final rawTarget = (match.group(1) ?? match.group(2))!;
      final String target;
      if (rawTarget.startsWith('.')) {
        final dot = referrerPath.lastIndexOf('.');
        final parent = dot == -1 ? '' : referrerPath.substring(0, dot);
        target = parent.isEmpty ? rawTarget.substring(1) : '$parent$rawTarget';
      } else if (rawTarget.contains('.') || ns == null) {
        target = rawTarget;
      } else {
        target = '$ns.$rawTarget';
      }
      links.putIfAbsent(referrerPath, () => {}).add(target);
    }
  }

  Set<String> expandTransitiveUsage(Set<String> directUsed) {
    final used = <String>{...directUsed};
    final queue = List<String>.from(directUsed);
    while (queue.isNotEmpty) {
      final current = queue.removeLast();
      final targets = links[current];
      if (targets == null) continue;
      for (final target in targets) {
        if (leafKeys.contains(target)) {
          if (used.add(target)) queue.add(target);
        } else if (objectPaths.contains(target)) {
          final prefix = '$target.';
          for (final leaf in leafKeys) {
            if (leaf.startsWith(prefix) && used.add(leaf)) {
              queue.add(leaf);
            }
          }
        }
      }
    }
    return used;
  }
}

class _I18nAstVisitor extends RecursiveAstVisitor<void> {
  _I18nAstVisitor({
    required this.spec,
    required this.catalog,
    required this.usedLeaves,
  });

  final _I18nCatalogSpec spec;
  final _I18nCatalog catalog;
  final Set<String> usedLeaves;

  final List<Map<String, Set<String>?>> _scopes = [];
  final List<Map<String, Set<String>?>> _fnReturnScopes = [];
  final List<Set<String>?> _cascadeTargets = [];
  final Map<AstNode, Set<String>?> _exprCache = {};

  void _pushScope() {
    _scopes.add({});
    _fnReturnScopes.add({});
  }

  void _popScope() {
    _scopes.removeLast();
    _fnReturnScopes.removeLast();
  }

  Set<String>? _lookup(String name) {
    for (var i = _scopes.length - 1; i >= 0; i--) {
      final scope = _scopes[i];
      if (scope.containsKey(name)) return scope[name];
    }
    return null;
  }

  Set<String>? _lookupFnReturn(String name) {
    for (var i = _fnReturnScopes.length - 1; i >= 0; i--) {
      final scope = _fnReturnScopes[i];
      if (scope.containsKey(name)) return scope[name];
    }
    return null;
  }

  void _bind(String name, Set<String>? paths) {
    _scopes.last[name] = paths;
  }

  void _bindFnReturn(String name, Set<String>? paths) {
    _fnReturnScopes.last[name] = paths;
  }

  Set<String>? _typePaths(TypeAnnotation? type) {
    if (type is! NamedType) return null;
    final path = catalog.classNameToPath[type.name.lexeme];
    return path == null ? null : {path};
  }

  Set<String>? _advance(Set<String> bases, String member) {
    final next = <String>{};
    for (final base in bases) {
      final candidate = base.isEmpty ? member : '$base.$member';
      if (catalog.leafKeys.contains(candidate)) {
        usedLeaves.add(candidate);
      } else if (catalog.objectPaths.contains(candidate)) {
        next.add(candidate);
      }
    }
    return next.isEmpty ? null : next;
  }

  Set<String>? _union(Set<String>? a, Set<String>? b) {
    if (a == null || a.isEmpty) return b;
    if (b == null || b.isEmpty) return a;
    return {...a, ...b};
  }

  Set<String>? _resolveExpr(Expression expr) {
    if (_exprCache.containsKey(expr)) return _exprCache[expr];
    final result = _computeExpr(expr);
    _exprCache[expr] = result;
    return result;
  }

  Set<String>? _computeExpr(Expression expr) {
    if (expr is SimpleIdentifier) {
      return _lookup(expr.name);
    }
    if (expr is ParenthesizedExpression) {
      return _resolveExpr(expr.expression);
    }
    if (expr is PostfixExpression && expr.operator.lexeme == '!') {
      return _resolveExpr(expr.operand);
    }
    if (expr is AsExpression) {
      return _typePaths(expr.type) ?? _resolveExpr(expr.expression);
    }
    if (expr is BinaryExpression && expr.operator.lexeme == '??') {
      return _union(
        _resolveExpr(expr.leftOperand),
        _resolveExpr(expr.rightOperand),
      );
    }
    if (expr is ConditionalExpression) {
      return _union(
        _resolveExpr(expr.thenExpression),
        _resolveExpr(expr.elseExpression),
      );
    }
    if (expr is SwitchExpression) {
      Set<String>? acc;
      for (final c in expr.cases) {
        acc = _union(acc, _resolveExpr(c.expression));
      }
      return acc;
    }
    if (expr is CascadeExpression) {
      return _resolveExpr(expr.target);
    }
    if (expr is PrefixedIdentifier) {
      final base = _resolveExpr(expr.prefix);
      if (base != null) {
        return _advance(base, expr.identifier.name);
      }
      final prop = expr.identifier.name;
      if (spec.propertyNames.contains(prop)) {
        return const {''};
      }
      final staticProps = spec.staticAccessorProperties[expr.prefix.name];
      if (staticProps != null && staticProps.contains(prop)) {
        return const {''};
      }
      return null;
    }
    if (expr is PropertyAccess) {
      final target = expr.target;
      final prop = expr.propertyName.name;
      if (target == null) {
        final cascadeBase = _cascadeTargets.isNotEmpty
            ? _cascadeTargets.last
            : null;
        if (cascadeBase != null) {
          return _advance(cascadeBase, prop);
        }
        return null;
      }
      if (target is ThisExpression) {
        return _lookup(prop) ??
            (spec.propertyNames.contains(prop) ? const {''} : null);
      }
      final base = _resolveExpr(target);
      if (base != null) {
        return _advance(base, prop);
      }
      if (spec.propertyNames.contains(prop)) {
        return const {''};
      }
      return null;
    }
    if (expr is MethodInvocation) {
      final target = expr.target;
      final name = expr.methodName.name;
      if (target == null) {
        final cascadeBase = _cascadeTargets.isNotEmpty
            ? _cascadeTargets.last
            : null;
        if (cascadeBase != null) {
          return _advance(cascadeBase, name);
        }
        return _lookupFnReturn(name);
      }
      if (target is ThisExpression) {
        return _lookupFnReturn(name);
      }
      final base = _resolveExpr(target);
      if (base != null) {
        return _advance(base, name);
      }
      if (target is SimpleIdentifier) {
        final staticMethods = spec.staticAccessorMethods[target.name];
        if (staticMethods != null && staticMethods.contains(name)) {
          return const {''};
        }
        if (target.name == 'Localizations' && name == 'of') {
          final typeArgs = expr.typeArguments?.arguments;
          if (typeArgs != null && typeArgs.length == 1) {
            return _typePaths(typeArgs.first);
          }
        }
      }
      if ((name == 'buildSync' || name == 'build') &&
          target is PrefixedIdentifier &&
          target.prefix.name == spec.enumName) {
        return const {''};
      }
      return null;
    }
    return null;
  }

  void _bindFormalParameters(FormalParameterList? params) {
    if (params == null) return;
    for (final param in params.parameters) {
      final name = param.name?.lexeme;
      if (name == null) continue;
      if (param is FieldFormalParameter) {
        if (param.type != null) {
          _bind(
            name,
            param.functionTypedSuffix == null ? _typePaths(param.type) : null,
          );
        }
      } else {
        _bind(
          name,
          param.functionTypedSuffix == null ? _typePaths(param.type) : null,
        );
      }
    }
  }

  void _preScanMembers(NodeList<ClassMember> members) {
    for (final member in members) {
      if (member is FieldDeclaration) {
        final typePaths = _typePaths(member.fields.type);
        for (final v in member.fields.variables) {
          if (typePaths != null) {
            _bind(v.name.lexeme, typePaths);
          } else if (member.fields.type != null) {
            _bind(v.name.lexeme, null);
          }
        }
      } else if (member is MethodDeclaration) {
        final retPaths = _typePaths(member.returnType);
        if (member.isGetter) {
          if (retPaths != null) {
            _bind(member.name.lexeme, retPaths);
          } else if (member.returnType != null) {
            _bind(member.name.lexeme, null);
          }
        } else if (!member.isSetter && retPaths != null) {
          _bindFnReturn(member.name.lexeme, retPaths);
        }
      }
    }
  }

  @override
  void visitCompilationUnit(CompilationUnit node) {
    _pushScope();
    for (final id in spec.topLevelIdentifiers) {
      _bind(id, const {''});
    }
    for (final decl in node.declarations) {
      if (decl is TopLevelVariableDeclaration) {
        final typePaths = _typePaths(decl.variables.type);
        for (final v in decl.variables.variables) {
          if (typePaths != null) {
            _bind(v.name.lexeme, typePaths);
          } else if (decl.variables.type != null) {
            _bind(v.name.lexeme, null);
          }
        }
      } else if (decl is FunctionDeclaration) {
        final retPaths = _typePaths(decl.returnType);
        if (decl.isGetter) {
          if (retPaths != null) {
            _bind(decl.name.lexeme, retPaths);
          } else if (decl.returnType != null) {
            _bind(decl.name.lexeme, null);
          }
        } else if (!decl.isSetter && retPaths != null) {
          _bindFnReturn(decl.name.lexeme, retPaths);
        }
      }
    }
    super.visitCompilationUnit(node);
    _popScope();
  }

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    _pushScope();
    _preScanMembers(node.body.members);
    super.visitClassDeclaration(node);
    _popScope();
  }

  @override
  void visitMixinDeclaration(MixinDeclaration node) {
    _pushScope();
    _preScanMembers(node.body.members);
    super.visitMixinDeclaration(node);
    _popScope();
  }

  @override
  void visitEnumDeclaration(EnumDeclaration node) {
    _pushScope();
    _preScanMembers(node.body.members);
    super.visitEnumDeclaration(node);
    _popScope();
  }

  @override
  void visitExtensionDeclaration(ExtensionDeclaration node) {
    _pushScope();
    _preScanMembers(node.body.members);
    super.visitExtensionDeclaration(node);
    _popScope();
  }

  @override
  void visitExtensionTypeDeclaration(ExtensionTypeDeclaration node) {
    _pushScope();
    _preScanMembers(node.body.members);
    super.visitExtensionTypeDeclaration(node);
    _popScope();
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    _pushScope();
    _bindFormalParameters(node.parameters);
    super.visitMethodDeclaration(node);
    if (node.isGetter && node.returnType == null) {
      final body = node.body;
      if (body is ExpressionFunctionBody) {
        final inferred = _resolveExpr(body.expression);
        if (inferred != null && _scopes.length >= 2) {
          _scopes[_scopes.length - 2][node.name.lexeme] = inferred;
        }
      }
    }
    _popScope();
  }

  @override
  void visitConstructorDeclaration(ConstructorDeclaration node) {
    _pushScope();
    _bindFormalParameters(node.parameters);
    super.visitConstructorDeclaration(node);
    _popScope();
  }

  @override
  void visitFunctionDeclaration(FunctionDeclaration node) {
    final retPaths = _typePaths(node.returnType);
    if (node.isGetter) {
      if (retPaths != null) {
        _bind(node.name.lexeme, retPaths);
      } else if (node.returnType != null) {
        _bind(node.name.lexeme, null);
      }
    } else if (!node.isSetter && retPaths != null) {
      _bindFnReturn(node.name.lexeme, retPaths);
    }
    super.visitFunctionDeclaration(node);
    if (node.isGetter && node.returnType == null) {
      final body = node.functionExpression.body;
      if (body is ExpressionFunctionBody) {
        final inferred = _resolveExpr(body.expression);
        if (inferred != null) {
          _bind(node.name.lexeme, inferred);
        }
      }
    }
  }

  @override
  void visitFunctionExpression(FunctionExpression node) {
    _pushScope();
    _bindFormalParameters(node.parameters);
    super.visitFunctionExpression(node);
    _popScope();
  }

  @override
  void visitBlock(Block node) {
    _pushScope();
    super.visitBlock(node);
    _popScope();
  }

  @override
  void visitForStatement(ForStatement node) {
    _pushScope();
    super.visitForStatement(node);
    _popScope();
  }

  @override
  void visitForElement(ForElement node) {
    _pushScope();
    super.visitForElement(node);
    _popScope();
  }

  @override
  void visitSwitchExpressionCase(SwitchExpressionCase node) {
    _pushScope();
    super.visitSwitchExpressionCase(node);
    _popScope();
  }

  @override
  void visitSwitchPatternCase(SwitchPatternCase node) {
    _pushScope();
    super.visitSwitchPatternCase(node);
    _popScope();
  }

  @override
  void visitCatchClause(CatchClause node) {
    _pushScope();
    if (node.exceptionParameter != null) {
      _bind(node.exceptionParameter!.name.lexeme, null);
    }
    if (node.stackTraceParameter != null) {
      _bind(node.stackTraceParameter!.name.lexeme, null);
    }
    super.visitCatchClause(node);
    _popScope();
  }

  @override
  void visitVariableDeclarationList(VariableDeclarationList node) {
    node.metadata.accept(this);
    node.type?.accept(this);
    final typePaths = _typePaths(node.type);
    for (final v in node.variables) {
      v.metadata.accept(this);
      final init = v.initializer;
      if (init != null) {
        init.accept(this);
      }
      final inferred = typePaths ?? (init != null ? _resolveExpr(init) : null);
      _bind(v.name.lexeme, inferred);
    }
  }

  @override
  void visitDeclaredIdentifier(DeclaredIdentifier node) {
    super.visitDeclaredIdentifier(node);
    _bind(node.name.lexeme, _typePaths(node.type));
  }

  @override
  void visitDeclaredVariablePattern(DeclaredVariablePattern node) {
    super.visitDeclaredVariablePattern(node);
    _bind(node.name.lexeme, _typePaths(node.type));
  }

  @override
  void visitAssignmentExpression(AssignmentExpression node) {
    node.rightHandSide.accept(this);
    node.leftHandSide.accept(this);
    if (node.leftHandSide case final SimpleIdentifier id) {
      final rhsPaths = _resolveExpr(node.rightHandSide);
      if (rhsPaths != null) {
        for (var i = _scopes.length - 1; i >= 0; i--) {
          final scope = _scopes[i];
          if (scope.containsKey(id.name)) {
            scope[id.name] = _union(scope[id.name], rhsPaths);
            break;
          }
        }
      }
    }
  }

  @override
  void visitCascadeExpression(CascadeExpression node) {
    node.target.accept(this);
    final targetPaths = _resolveExpr(node.target);
    _exprCache[node] = targetPaths;
    _cascadeTargets.add(targetPaths);
    node.cascadeSections.accept(this);
    _cascadeTargets.removeLast();
  }

  @override
  void visitPrefixedIdentifier(PrefixedIdentifier node) {
    _resolveExpr(node);
    super.visitPrefixedIdentifier(node);
  }

  @override
  void visitPropertyAccess(PropertyAccess node) {
    _resolveExpr(node);
    super.visitPropertyAccess(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    _resolveExpr(node);
    super.visitMethodInvocation(node);
  }
}

({List<String> catalogErrors, List<String> deadKeys}) _checkI18nGates() {
  final catalogErrors = <String>[];
  final deadKeys = <String>[];

  for (final spec in _i18nCatalogSpecs) {
    final catalog = _I18nCatalog.loadFromSpec(spec);
    if (catalog.leafKeys.isEmpty) {
      catalogErrors.add('${spec.yamlDir}: 找不到任何翻译键定义');
      continue;
    }

    final directUsed = <String>{};
    for (final root in spec.scanRoots) {
      for (final file in _dartFiles(root)) {
        final rel = file.path.replaceAll('\\', '/');
        if (!rel.contains('/lib/')) continue;
        if (rel.endsWith('.g.dart') || rel.endsWith('.freezed.dart')) continue;
        if (spec.excludePathPrefixes.any(rel.startsWith)) continue;

        final parsed = _parseDartFile(file);
        final visitor = _I18nAstVisitor(
          spec: spec,
          catalog: catalog,
          usedLeaves: directUsed,
        );
        parsed.unit.accept(visitor);
      }
    }

    final used = catalog.expandTransitiveUsage(directUsed);
    final dead = catalog.leafKeys.difference(used).toList()..sort();
    for (final key in dead) {
      deadKeys.add('[${spec.name}] $key');
    }
  }

  return (catalogErrors: catalogErrors, deadKeys: deadKeys);
}

void main(List<String> args) {
  final update = args.contains('--update-baseline');
  final guardViolations = [
    ..._checkNoManualRootContainer(),
    ..._checkUiBoundaries(),
    ..._checkUnusedWorkspaceDeps(),
  ]..sort();
  if (guardViolations.isNotEmpty) {
    stderr.writeln(guardViolations.join('\n'));
    exit(1);
  }
  final themePurity = _checkThemePurity();
  if (themePurity.isEmpty) {
    stdout.writeln('✅ 业务代码的颜色与排版都来自主题。');
  } else {
    stderr.writeln('❌ 色板外的颜色/排版 ${themePurity.length} 处：');
    for (final v in themePurity) {
      stderr.writeln('  ✗ $v');
    }
    stderr.writeln('  → 见 _themeBans；确属固定设计稿的整文件例外加进 _themeAllowlist 并写明理由。');
    exit(1);
  }

  final radiusViolations = _checkBusinessRadiusLiterals();
  if (radiusViolations.isEmpty) {
    stdout.writeln('✅ 业务代码的圆角都来自主题 token（无裸数字圆角）。');
  } else {
    stderr.writeln('❌ 业务代码出现裸数字圆角 ${radiusViolations.length} 处：');
    for (final v in radiusViolations) {
      stderr.writeln('  ✗ $v');
    }
    stderr.writeln(
      '  → 见 _checkBusinessRadiusLiterals；确属离屏/矢量几何的整文件例外加进 _radiusAllowlist 并写明理由。',
    );
    exit(1);
  }

  final glassViolations = _checkGlassPluginBoundary();
  if (glassViolations.isNotEmpty) {
    stderr.writeln('❌ 玻璃插件只能由 mui 导入，不能直接导出：');
    for (final violation in glassViolations) {
      stderr.writeln('  ✗ $violation');
    }
    exit(1);
  }
  stdout.writeln('✅ 玻璃插件只通过 mui 的 MGlass 组件使用。');

  final testingImports = _checkTestingImports();
  if (testingImports.isEmpty) {
    stdout.writeln('✅ 生产代码没有 import 任何 lib/testing.dart 替身。');
  } else {
    stderr.writeln('❌ 生产代码 import 测试替身 ${testingImports.length} 处：');
    for (final v in testingImports) {
      stderr.writeln('  ✗ $v');
    }
    stderr.writeln('  → testing.dart 只许出现在 test/ 下。');
    exit(1);
  }

  final emptyTestDirs = _checkEmptyTestDirs();
  if (emptyTestDirs.isEmpty) {
    stdout.writeln('✅ 没有空的 test/ 目录（melos 扫描不会被截断）。');
  } else {
    stderr.writeln('❌ 空 test/ 目录 ${emptyTestDirs.length} 处（会截断 melos 扫描）：');
    for (final v in emptyTestDirs) {
      stderr.writeln('  ✗ $v');
    }
    exit(1);
  }

  final plugins = _checkPlatformPlugins();
  if (plugins.isEmpty) {
    stdout.writeln('✅ 平台专属插件只在对应的 app 中使用。');
  } else {
    stderr.writeln('❌ 平台专属插件依赖违规 ${plugins.length} 处：');
    for (final v in plugins) {
      stderr.writeln('  ✗ $v');
    }
    exit(1);
  }

  final naming = _checkPlatformNaming();
  if (naming.isEmpty) {
    stdout.writeln('✅ 平台专属界面的目录与命名检查通过。');
  } else {
    stderr.writeln('❌ 平台专属界面的目录或命名违规 ${naming.length} 处：');
    for (final v in naming) {
      stderr.writeln('  ✗ $v');
    }
    exit(1);
  }

  final pkgViolations = _checkPackageLayers();
  if (pkgViolations.isEmpty) {
    stdout.writeln('✅ 包级依赖方向检查通过。');
  } else {
    stderr.writeln('❌ 包级依赖方向违规 ${pkgViolations.length} 条：');
    for (final v in pkgViolations) {
      stderr.writeln('  ✗ $v');
    }
    if (!update) exit(1);
  }

  final facadeViolations = _checkRustFacades();
  if (facadeViolations.isEmpty) {
    stdout.writeln('✅ fast_core 门面归属检查通过。');
  } else {
    stderr.writeln('❌ fast_core 门面归属违规 ${facadeViolations.length} 条：');
    for (final v in facadeViolations) {
      stderr.writeln('  ✗ $v');
    }
    stderr.writeln('  → 见 _rustFacadeOwners。');
    exit(1);
  }

  final nativeViolations = _checkNativePkgOwners();
  if (nativeViolations.isEmpty) {
    stdout.writeln('✅ 原生库包归属检查通过。');
  } else {
    stderr.writeln('❌ 原生库包归属违规 ${nativeViolations.length} 条：');
    for (final v in nativeViolations) {
      stderr.writeln('  ✗ $v');
    }
    stderr.writeln('  → 见 _nativePkgOwners。');
    exit(1);
  }

  final i18nGates = _checkI18nGates();
  var i18nFailed = false;
  if (i18nGates.catalogErrors.isNotEmpty) {
    i18nFailed = true;
    stderr.writeln('❌ i18n 词库缺失或无效 ${i18nGates.catalogErrors.length} 处：');
    for (final v in i18nGates.catalogErrors) {
      stderr.writeln('  ✗ $v');
    }
  }
  if (i18nGates.deadKeys.isEmpty && i18nGates.catalogErrors.isEmpty) {
    stdout.writeln('✅ 4 套 i18n 词库均无死键（AST 词法作用域检查通过）。');
  } else if (i18nGates.deadKeys.isNotEmpty) {
    i18nFailed = true;
    stderr.writeln('❌ 发现未在生产代码使用的 i18n 死键 ${i18nGates.deadKeys.length} 个：');
    for (final k in i18nGates.deadKeys) {
      stderr.writeln('  ✗ $k');
    }
  }
  if (i18nFailed) exit(1);

  final appLibDirs = [
    for (final dir in _appDirs)
      if (Directory('$dir/lib').existsSync()) Directory('$dir/lib'),
  ];
  if (appLibDirs.isEmpty) {
    stderr.writeln('找不到任何 app 的 lib/ 目录（${_appDirs.join('/')}），请在仓库根目录运行。');
    exit(2);
  }
  final seen = <String>{};
  final violations = <Violation>[];
  var fileCount = 0;

  for (final libDir in appLibDirs) {
    final pubName = _appPubNames[libDir.parent.path]!;
    for (final entity in libDir.listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      fileCount++;
      final rel = entity.path
          .replaceAll('\\', '/')
          .replaceFirst('${libDir.path.replaceAll('\\', '/')}/', '');
      if (classifyAppFile(rel).layer < 0) {
        stderr.writeln('Unclassified app file: $rel');
        exit(1);
      }
      final content = entity.readAsStringSync();
      for (final target in appImportTargets(rel, content, pubName)) {
        for (final v in checkAppImport(rel, target)) {
          if (seen.add(v.key)) violations.add(v);
        }
      }
    }
  }

  final baseline = _readBaseline();

  if (update) {
    final sorted = violations.map((v) => v.key).toList()..sort();
    File(_baselinePath).writeAsStringSync(
      '# 分层依赖检查 baseline（存量违规，逐步清零；只许变短不许变长）。\n'
      '# 由 `dart run tool/check_layers.dart --update-baseline` 生成。\n'
      '# 格式：<相对 lib/ 的源文件> -> <目标模块>\n\n'
      '${sorted.join('\n')}\n',
    );
    stdout.writeln('已写入 ${sorted.length} 条 baseline -> $_baselinePath');
    return;
  }

  final fresh = violations.where((v) => !baseline.contains(v.key)).toList();
  final stale = baseline
      .where((b) => !violations.any((v) => v.key == b))
      .toList();

  stdout.writeln(
    '扫描 $fileCount 个文件；违规 ${violations.length} 条'
    '（baseline 放行 ${violations.length - fresh.length}，新增 ${fresh.length}）。',
  );

  if (stale.isNotEmpty) {
    stdout.writeln('\n⚠️  baseline 中已修复（可删除）的陈旧条目 ${stale.length} 条：');
    for (final s in stale..sort()) {
      stdout.writeln('  - $s');
    }
    stdout.writeln('  → 跑 `dart tool/check_layers.dart --update-baseline` 收紧。');
  }

  if (fresh.isEmpty) {
    stdout.writeln('\n✅ 没有新增的分层违规。');
    return;
  }

  stderr.writeln('\n❌ 发现 ${fresh.length} 条新增分层违规（上层才能依赖下层，同层不互引）：');
  for (final v in fresh..sort((a, b) => a.key.compareTo(b.key))) {
    stderr.writeln('  ✗ ${v.key}');
  }
  stderr.writeln(
    '\n如确属合理的临时例外，运行 `dart tool/check_layers.dart --update-baseline` 加入 baseline；'
    '否则请把依赖方向改为「上层依赖下层」。',
  );
  exit(1);
}

Set<String> _readBaseline() {
  final f = File(_baselinePath);
  if (!f.existsSync()) return {};
  return f
      .readAsLinesSync()
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty && !l.startsWith('#'))
      .toSet();
}
