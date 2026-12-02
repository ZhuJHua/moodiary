import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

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
    ['app', 'di', 'bootstrap.dart' || 'bootstrap.g.dart'] => 'app/di/bootstrap',
    ['app', 'di', 'app_startup.dart' || 'app_startup.g.dart'] =>
      'app/di/app_startup',
    ['app', final directory, _, ...] when directory != 'di' => 'app/$directory',
    _ => rel,
  };
  final layer = switch (module) {
    'app/locale.dart' ||
    'app/build_badge.dart' ||
    'app/licenses.dart' ||
    'app/di/bootstrap' => 0,
    'app/media' || 'app/picker' || 'app/boot_failure_page.dart' => 1,
    'app/home' || 'app/me' || 'app/settings' || 'app/di/overrides.dart' => 2,
    'app/shell' => 3,
    'app/router' => 4,
    'app/di/app_startup' || 'app/lifecycle' => 5,
    'main.dart' => 6,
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
  'moodiary_semantic': 2,
  'moodiary_tools': 3,
  'moodiary_editor': 3,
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
  'moodiary_ml': 3,
};

final RegExp _pkgDepRe = RegExp(
  r'^\s{2}((?:moodiary|fast)_[a-z0-9_]+|mui|flutter_tiptap|rust_hook):',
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
          dst == 'rust_hook' &&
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
    'fast_press',
    'fast_tokenizer',
    'fast_zip',
  },
  'fast_press': {'moodiary_export'},
  'fast_zip': {'moodiary_export', 'moodiary_sync'},
};

List<String> _checkNativePkgOwners() {
  final out = <String>[];
  final pubspecs = <String>[
    for (final dir in Directory('packages').listSync().whereType<Directory>())
      for (final pkg in dir.listSync().whereType<Directory>())
        '${pkg.path}/pubspec.yaml',
    for (final dir in _appDirs) '$dir/pubspec.yaml',
  ];
  for (final path in pubspecs) {
    final f = File(path);
    if (!f.existsSync()) continue;
    final text = f.readAsStringSync();
    final name = RegExp(
      r'^name:\s*(\S+)',
      multiLine: true,
    ).firstMatch(text)?.group(1);
    if (name == null) continue;
    final main = text
        .split(RegExp(r'^dev_dependencies:', multiLine: true))
        .first;
    for (final entry in _nativePkgOwners.entries) {
      final dep = entry.key;
      if (name == dep) continue;
      if (!RegExp('^\\s{2}$dep:', multiLine: true).hasMatch(main)) continue;
      if (entry.value.contains(name)) continue;
      if (_appPubNames.values.contains(name)) continue;
      out.add('$name -> $dep：该包只属于 ${entry.value.join('/')}（与 app 组合根）');
    }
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

const Map<String, String> _materialLeafReplacements = {
  'Card': 'MSurface',
  'Material': 'MSurface',
  'CircularProgressIndicator': 'MSpinner',
  'LinearProgressIndicator': 'MProgressBar',
  'Divider': 'MDivider',
  'VerticalDivider': 'MDivider.vertical',
  'Badge': 'MBadge',
  'FloatingActionButton': 'MFab',
  'Switch': 'MSwitch',
  'SwitchListTile': 'MListTile.switchTile',
};

/// Transparent drag proxies: a bare Material only hosts the dragged row.
const Map<String, String> _materialHostAllowlist = {
  'packages/feature/moodiary_assistant/lib/src/presentation/assistant_provider_list_page.dart':
      '排序拖拽代理的透明墨水宿主',
  'packages/feature/moodiary_diary/lib/src/presentation/category/category_manager_page.dart':
      '排序拖拽代理的透明墨水宿主',
  'packages/feature/moodiary_diary/lib/src/presentation/place/place_manager_page.dart':
      '排序拖拽代理的透明墨水宿主',
};

class _MaterialLeafVisitor extends RecursiveAstVisitor<void> {
  _MaterialLeafVisitor(this.unit, this.filePath, this.allowMaterialHost);

  final CompilationUnit unit;
  final String filePath;
  final bool allowMaterialHost;
  final violations = <String>[];

  void _check(
    String name,
    int offset,
    ArgumentList arguments, {
    required bool unnamed,
  }) {
    final replacement = _materialLeafReplacements[name];
    if (replacement == null) return;
    if (allowMaterialHost &&
        name == 'Material' &&
        unnamed &&
        arguments.arguments.whereType<NamedArgument>().any(
          (argument) =>
              argument.name.lexeme == 'type' &&
              argument.argumentExpression.toSource() ==
                  'MaterialType.transparency',
        )) {
      return;
    }
    final line = unit.lineInfo.getLocation(offset).lineNumber;
    violations.add('$filePath:$line: $name → $replacement');
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final constructor = node.constructorName;
    final type = constructor.type;
    final prefix = type.importPrefix?.name;
    final named =
        prefix != null && _materialLeafReplacements.containsKey(prefix.lexeme);
    final name = named ? prefix : type.name;
    _check(
      name.lexeme,
      name.offset,
      node.argumentList,
      unnamed: !named && constructor.name == null,
    );
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final target = node.target;
    final receiver = switch (target) {
      SimpleIdentifier() => target,
      PrefixedIdentifier() => target.identifier,
      _ => null,
    };
    final named =
        receiver != null &&
        _materialLeafReplacements.containsKey(receiver.name);
    final name = named ? receiver : node.methodName;
    if (!named ||
        const {
          'filled',
          'outlined',
          'extended',
          'small',
          'large',
          'adaptive',
          'count',
          'new',
        }.contains(node.methodName.name)) {
      _check(name.name, name.offset, node.argumentList, unnamed: !named);
    }
    super.visitMethodInvocation(node);
  }
}

List<String> findMaterialLeafWidgetsInDart(
  String content,
  String filePath, {
  bool allowMaterialHost = false,
}) {
  final unit = parseString(content: content, throwIfDiagnostics: false).unit;
  final visitor = _MaterialLeafVisitor(unit, filePath, allowMaterialHost);
  unit.accept(visitor);
  return visitor.violations;
}

List<String> _checkMaterialLeafWidgets() => [
  for (final dir in _workspaceDirs)
    if (!dir.endsWith('/mui'))
      for (final file in _dartFiles('$dir/lib'))
        if (!file.path.endsWith('.g.dart') &&
            !file.path.endsWith('.freezed.dart'))
          ...findMaterialLeafWidgetsInDart(
            file.readAsStringSync(),
            file.path.replaceAll('\\', '/'),
            allowMaterialHost: _materialHostAllowlist.containsKey(
              file.path.replaceAll('\\', '/'),
            ),
          ),
];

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
        // Pull SQLite extension hooks and mui/material_ui test assets/shaders
        // into the root's single-process Flutter tests.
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

const Map<String, String> _legacyMaterialAllowlist = {
  'mobile/lib/app/picker/picker_theme.dart':
      'wechat_assets_picker 的 pickerTheme 只吃 legacy ThemeData',
};

final RegExp _legacyMaterialRe = RegExp(
  r"""^\s*(?:import|export)\s+['"]package:flutter/material\.dart['"]""",
  multiLine: true,
);

List<String> _checkLegacyMaterial() {
  final out = <String>[];
  for (final root in [for (final dir in _appDirs) '$dir/lib', 'packages']) {
    for (final entity in _dartFiles(root)) {
      final rel = entity.path.replaceAll('\\', '/');
      if (!rel.contains('/lib/')) continue;
      if (rel.endsWith('.g.dart') || rel.endsWith('.freezed.dart')) continue;
      if (_legacyMaterialAllowlist.containsKey(rel)) continue;
      if (_legacyMaterialRe.hasMatch(entity.readAsStringSync())) {
        out.add('$rel -> package:flutter/material.dart');
      }
    }
  }
  out.sort();
  return out;
}

const Map<String, String> _themeAllowlist = {
  'packages/feature_base/moodiary_editor/lib/src/editor/style.dart':
      '文档样式由宿主传入 ColorScheme 角色与排版参数',
  'packages/foundation/flutter_tiptap/lib/': '独立编辑器包不依赖 mui，样式全部由宿主传入',
  'mobile/lib/app/settings/storage/storage_palette.dart':
      '存储分类色板：设计稿固定的分类编码，按主题明暗切换',
  'packages/foundation/mui/lib/src/themes/': 'mui 的主题层就是色板与 token 的定义处',
  'mobile/lib/app/boot_failure_page.dart':
      '启动失败兜底页：主题系统此刻可能正是坏掉的那一环，刻意零依赖、硬编码配色',
  'mobile/lib/app/build_badge.dart': 'Alpha 环境角标，固定绿色，不随主题变化',
  'packages/foundation/fast_image/lib/src/tile_debug.dart':
      '看图页 tile 调试叠层：颜色是 tile 状态编码，画在照片上，不跟主题',
  'packages/foundation/mui/lib/src/components/common/env_badge.dart':
      '开发环境角标，固定红',
  'packages/foundation/mui/lib/src/components/common/video/':
      '播放器暗房：控件叠在任意画面上，白色前景是对的',
  'packages/feature_base/moodiary_components/lib/src/common/video/':
      '播放器暗房，同上（页面本体够不着 mui）',
  'packages/feature_base/moodiary_components/lib/src/common/image_browser.dart':
      '图片浏览暗房，同上',
  'packages/feature_base/moodiary_components/lib/src/mood_palette.dart':
      '心情色板：固定设计色及其对比前景，按主题明暗切换',
  'packages/foundation/mui/lib/src/components/common/category_color.dart':
      '分类哈希色板 + 由它派生前景色的唯一算处',
  'packages/foundation/mui/lib/src/components/common/color_picker.dart':
      '取色器本体展示的就是任意颜色',
  'packages/foundation/mui/lib/src/components/common/file_type_icon.dart':
      'Dosis 角标：字号由轮廓几何反算并钉死 noScaling，不走排版档',
  'packages/foundation/mui/lib/src/components/basic/expand_tap_area.dart':
      'debugPaint 的辅助色',
  'mobile/lib/app/settings/presentation/widget/accent_sheet.dart':
      '配色档预览：白→黑的色块本身就是要展示的内容',
};
final List<(RegExp, String)> _themeBans = [
  (
    RegExp(r'(^|[^A-Za-z0-9_.])Colors\.(?!transparent)'),
    'Colors.* → context.theme.colors.<角色>',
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
    'fontWeight: → 排版角色的 .medium/.semiBold/.bold（可变字体下 fontWeight 会被 fontVariations 吃掉）',
  ),
  (
    RegExp(r'(^|[^A-Za-z0-9_])Color\(0x(?!00)'),
    'Color(0x…) → context.theme.colors.<角色>',
  ),
];

List<String> _checkThemePurity() {
  final out = <String>[];
  for (final root in [for (final dir in _appDirs) '$dir/lib', 'packages']) {
    for (final entity in _dartFiles(root)) {
      final rel = entity.path.replaceAll('\\', '/');
      if (!rel.contains('/lib/')) continue;
      if (rel.endsWith('.g.dart') || rel.endsWith('.freezed.dart')) continue;
      if (_themeAllowlist.keys.any(rel.startsWith)) continue;
      final lines = entity.readAsStringSync().split('\n');
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];
        if (line.trimLeft().startsWith('//')) continue;
        for (final (re, hint) in _themeBans) {
          if (re.hasMatch(line))
            out.add('$rel:${i + 1}: $hint\n      ${line.trim()}');
        }
      }
    }
  }
  out.sort();
  return out;
}

const String _themeDataBridge =
    'packages/foundation/mui/lib/src/themes/build.dart';
final RegExp _themeDataRe = RegExp(r'(^|[^A-Za-z0-9_])ThemeData\s*\(');

List<String> _checkThemeDataConstruction() {
  final out = <String>[];
  for (final root in [for (final dir in _appDirs) '$dir/lib', 'packages']) {
    for (final entity in _dartFiles(root)) {
      final rel = entity.path.replaceAll('\\', '/');
      if (!rel.contains('/lib/') || rel == _themeDataBridge) continue;
      final content = entity.readAsStringSync();
      for (final line in content.split('\n')) {
        if (_themeDataRe.hasMatch(line) && !line.contains('ThemeData(),')) {
          out.add('$rel: ${line.trim()}');
        }
      }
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
  'video_player',
  'flutter_displaymode',
};

const Map<String, String> _mobileOnlyPluginAllowlist = {};

List<String> _checkMobileOnlyPlugins() {
  final out = <String>[];
  for (final layer in ['foundation', 'core', 'feature_base']) {
    final layerDir = Directory('packages/$layer');
    if (!layerDir.existsSync()) continue;
    for (final pkg in layerDir.listSync().whereType<Directory>()) {
      final rel = pkg.path.replaceAll('\\', '/');
      final pubspec = File('${pkg.path}/pubspec.yaml');
      if (!pubspec.existsSync()) continue;
      final text = pubspec
          .readAsStringSync()
          .split(RegExp(r'^dev_dependencies:', multiLine: true))
          .first;
      for (final plugin in _mobileOnlyPlugins) {
        if (!RegExp(
          '^  $plugin:\\s*(\$|\\S)',
          multiLine: true,
        ).hasMatch(text)) {
          continue;
        }
        final key = '$rel -> $plugin';
        if (_mobileOnlyPluginAllowlist.containsKey(key)) continue;
        out.add(key);
      }
    }
  }
  return out;
}

final RegExp _testingImportRe = RegExp(
  r"""^\s*import\s+['"]package:(?:moodiary|fast)_\w+/testing\.dart['"]""",
  multiLine: true,
);

List<String> _checkTestingImports() {
  final out = <String>[];
  for (final root in [for (final dir in _appDirs) '$dir/lib', 'packages']) {
    for (final entity in _dartFiles(root)) {
      final rel = entity.path.replaceAll('\\', '/');
      if (!rel.contains('/lib/')) continue;
      if (rel.endsWith('/lib/testing.dart')) continue;
      if (_testingImportRe.hasMatch(entity.readAsStringSync())) {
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

// A numeric literal as the whole value, negated, or as either branch of a
// conditional (`rail ? 36 : null`) counts as a hardcoded height.
bool _hasNumericLiteral(Expression expression) {
  var e = expression.unParenthesized;
  if (e is PrefixExpression && e.operator.lexeme == '-') {
    e = e.operand.unParenthesized;
  }
  if (e is IntegerLiteral || e is DoubleLiteral) return true;
  if (e is ConditionalExpression) {
    return _hasNumericLiteral(e.thenExpression) ||
        _hasNumericLiteral(e.elseExpression);
  }
  return false;
}

class _HeightLiteralVisitor extends RecursiveAstVisitor<void> {
  final counts = <String, int>{};

  @override
  void visitNamedArgument(NamedArgument node) {
    if (node.name.lexeme == 'height' &&
        _hasNumericLiteral(node.argumentExpression)) {
      final caller = node.parent!.beginToken.previous!.lexeme;
      final key = '$caller(height: ${node.argumentExpression.toSource()})';
      counts.update(key, (count) => count + 1, ifAbsent: () => 1);
    }
    super.visitNamedArgument(node);
  }
}

List<String> muiHeightLiteralKeys(String path, String source) {
  final visitor = _HeightLiteralVisitor();
  parseString(content: source, throwIfDiagnostics: false).unit.accept(visitor);
  return [
    for (final entry in visitor.counts.entries)
      for (var occurrence = 1; occurrence <= entry.value; occurrence++)
        '$path: ${entry.key} #$occurrence',
  ];
}

List<String> _checkMuiHeights(bool update) {
  final components = Directory('packages/foundation/mui/lib/src/components');
  final keys = [
    for (final file in components.listSync(recursive: true).whereType<File>())
      if (file.path.endsWith('.dart'))
        ...muiHeightLiteralKeys(
          file.uri.toString().substring(components.uri.toString().length),
          file.readAsStringSync(),
        ),
  ]..sort();
  final baseline = File('tool/mui_height_baseline.txt');
  if (update) {
    baseline.writeAsStringSync(keys.map((key) => '$key\n').join());
    return [];
  }
  final allowed = baseline.readAsLinesSync().toSet();
  return [
    for (final key in keys)
      if (!allowed.contains(key)) 'Use a density, token or named height: $key',
    for (final key in allowed.difference(keys.toSet()))
      'Remove stale mui height baseline entry: $key',
  ];
}

void main(List<String> args) {
  final update = args.contains('--update-baseline');
  final guardViolations = [
    ..._checkMuiHeights(update),
    ..._checkNoManualRootContainer(),
    ..._checkMaterialLeafWidgets(),
    ..._checkUnusedWorkspaceDeps(),
  ]..sort();
  if (guardViolations.isNotEmpty) {
    stderr.writeln(guardViolations.join('\n'));
    exit(1);
  }
  final themeViolations = _checkThemeDataConstruction();
  if (themeViolations.isEmpty) {
    stdout.writeln('✅ ThemeData 只在 mui 的 buildMuiTheme 里构造。');
  } else {
    stderr.writeln('❌ 桥之外出现了 ${themeViolations.length} 处 ThemeData 构造：');
    for (final v in themeViolations) {
      stderr.writeln('  ✗ $v');
    }
    stderr.writeln('  → ThemeData 只能由 mui 的 buildMuiTheme() 构造。');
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

  final muiViolations = _checkLegacyMaterial();
  if (muiViolations.isEmpty) {
    stdout.writeln(
      '✅ material 只经 mui 出（legacy import 仅名单内 ${_legacyMaterialAllowlist.length} 处）。',
    );
  } else {
    stderr.writeln('❌ 名单外的 legacy material import ${muiViolations.length} 处：');
    for (final v in muiViolations) {
      stderr.writeln('  ✗ $v');
    }
    stderr.writeln(
      '  → 业务代码请 import package:mui/mui.dart；确需 legacy 的加进 _legacyMaterialAllowlist 并写明理由。',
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

  final mobileOnly = _checkMobileOnlyPlugins();
  if (mobileOnly.isEmpty) {
    stdout.writeln('✅ 共享层（foundation/core/feature_base）无移动端专属插件。');
  } else {
    stderr.writeln('❌ 共享层出现移动端专属插件 ${mobileOnly.length} 处：');
    for (final v in mobileOnly) {
      stderr.writeln('  ✗ $v');
    }
    stderr.writeln(
      '  → 抽端口把实现挪进 app 组合根（IFilePicker 的做法），'
      '或确属移动专属实现包时加进 _mobileOnlyPluginAllowlist 并写明理由。',
    );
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
