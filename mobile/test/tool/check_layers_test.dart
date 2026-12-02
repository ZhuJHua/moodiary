import 'package:flutter_test/flutter_test.dart';

import '../../../tool/check_layers.dart' as layers;

void main() {
  test('mui height baseline counts literal arguments including duplicates', () {
    final keys = layers.muiHeightLiteralKeys('sample.dart', '''
void build() {
  SizedBox(height: 12);
  SizedBox(height:\n12);
  Box(height: (-2.5));
  Box(height: size);
  Box(height: 2 * size);
  Box(minHeight: 5);
  Box(height: rail ? 36 : null);
  Box(height: rail ? size : null);
  print('height: 10'); // SizedBox(height: 8)
}
''');
    expect(keys, [
      'sample.dart: SizedBox(height: 12) #1',
      'sample.dart: SizedBox(height: 12) #2',
      'sample.dart: Box(height: (-2.5)) #1',
      'sample.dart: Box(height: rail ? 36 : null) #1',
    ]);
  });

  test('manual containers are production violations, not comment matches', () {
    final violations = layers.findManualRootContainerInDart(
      '  // ProviderContainer(\n/// UncontrolledProviderScope(\n'
          'ProviderContainer.test();\nMyProviderContainer();\n'
          'final root = ProviderContainer ();\nreturn UncontrolledProviderScope\n(\n'
          'final tearOff = ProviderContainer.new;\n'
          'final scopeTearOff = UncontrolledProviderScope.new;\n',
      'source',
    );
    expect(violations, [
      'source:5: ProviderContainer',
      'source:6: UncontrolledProviderScope',
      'source:8: ProviderContainer',
      'source:9: UncontrolledProviderScope',
    ]);
  });

  test('material leaf widgets are flagged outside mui, not their M twins', () {
    const source =
        'void build() { // Card(\n'
        'MSurface(child: Card(child: x));\n'
        'Card.filled();\n'
        'MDivider();\nconst Divider(height: 1);\n'
        'Badge.count(count: 2);\nMBadge();\n'
        'FloatingActionButton.extended();\n'
        'switch (x) {}\nSwitch(value: v);\n'
        'Material(type: MaterialType.transparency);\n'
        'const Card /* wrapped */\n.outlined();\n'
        'Badge. /* wrapped */\ncount(count: 2);\n'
        'print("Card.filled()"); /* Material(\nchild: Divider()) */\nMaterial.of(context);\n}';
    expect(layers.findMaterialLeafWidgetsInDart(source, 'f'), [
      'f:2: Card → MSurface',
      'f:3: Card → MSurface',
      'f:5: Divider → MDivider',
      'f:6: Badge → MBadge',
      'f:8: FloatingActionButton → MFab',
      'f:10: Switch → MSwitch',
      'f:11: Material → MSurface',
      'f:12: Card → MSurface',
      'f:14: Badge → MBadge',
    ]);
    expect(
      layers.findMaterialLeafWidgetsInDart(
        'void build() {\nMaterial(type: MaterialType.transparency);\n'
            'const Material(type: MaterialType.canvas);\n}',
        'f',
        allowMaterialHost: true,
      ),
      ['f:3: Material → MSurface'],
    );
  });

  test('commented package URIs do not count as Dart dependency usage', () {
    expect(
      layers.referencedDartPkgsInSource(
        "// import 'package:commented_only/a.dart';\n"
        "/// See package:doc_only/b.dart\n"
        "import 'package:real_import/c.dart';\n"
        "export 'package:real_export/d.dart';\n",
      ),
      {'real_import', 'real_export'},
    );
  });

  test('production and development have different dependency consumers', () {
    const names = {
      'lib_pkg',
      'test_pkg',
      'hook_pkg',
      'lint_pkg',
      'moodiary_data',
      'unused_pkg',
    };
    final spec = [
      for (final section in [
        'dependencies',
        'dev_dependencies',
        'dependency_overrides',
      ]) ...[
        '$section:',
        for (final name in {...names, 'external'}) '  $name: any',
      ],
    ].join('\n');
    expect(
      layers.findUnusedWorkspaceDeps(
        pkgName: 'root',
        pubspecContent: spec,
        workspacePackages: names,
        libReferencedPkgs: {'lib_pkg'},
        testReferencedPkgs: {'test_pkg'},
        hookReferencedPkgs: {'hook_pkg'},
        analysisOptionPkgs: {'lint_pkg'},
        allowedDevDeps: {'moodiary_data'},
      ),
      [
        'root: unused dependencies: test_pkg',
        'root: unused dependencies: moodiary_data',
        'root: unused dependencies: unused_pkg',
        'root: unused dev_dependencies: unused_pkg',
      ],
    );
  });

  test('generated DI parts belong to their owning app module', () {
    for (final (name, layer) in [('bootstrap', 0), ('app_startup', 5)]) {
      for (final suffix in ['.dart', '.g.dart']) {
        expect(layers.classifyAppFile('app/di/$name$suffix'), (
          layer: layer,
          module: 'app/di/$name',
        ));
      }
    }
  });

  test('app imports may go down or stay within their module', () {
    for (final (source, target, module) in [
      ('app/home/a.dart', 'app/settings/b.dart', 'app/settings'),
      ('app/router/router.dart', 'main.dart', 'main.dart'),
      ('app/media/a.dart', 'app/home/b.dart', 'app/home'),
    ]) {
      expect(
        layers.checkAppImport(source, target).single.key,
        '$source -> $module',
      );
    }
    expect(
      layers.checkAppImport('app/home/a.dart', 'app/media/b.dart'),
      isEmpty,
    );
    expect(
      layers.checkAppImport('app/settings/a.dart', 'app/settings/sub/b.dart'),
      isEmpty,
    );
  });

  test(
    'app import scanner resolves relative imports as well as package URIs',
    () {
      final targets = layers
          .appImportTargets(
            'app/home/diary_home_page.dart',
            "import 'dart:async';\n"
                "import 'package:mui/mui.dart';\n"
                "import '../settings/setting_routes.dart';\n"
                "export 'package:moodiary_mobile/app/locale.dart';\n",
            'moodiary_mobile',
          )
          .toList();
      expect(targets, ['app/settings/setting_routes.dart', 'app/locale.dart']);
      expect(
        layers
            .checkAppImport('app/home/diary_home_page.dart', targets.first)
            .single
            .key,
        'app/home/diary_home_page.dart -> app/settings',
      );
    },
  );
}
