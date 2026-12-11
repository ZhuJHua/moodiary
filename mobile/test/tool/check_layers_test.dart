import 'package:flutter_test/flutter_test.dart';

import '../../../tool/check_layers.dart' as layers;

void main() {
  test('mui height baseline counts literal arguments including duplicates', () {
    final keys = layers.muiHeightLiteralKeys('sample.dart', '''
void build() {
  SizedBox(height: 12);
  const SizedBox(key: ValueKey('gap'), height: 8);
  SizedBox(height: 12, child: a);
  const SizedBox(height:\n12, child: b);
  SizedBox(width: 24, height: 24);
  widgets.BoxConstraints.tightFor(height: 48);
  Container(height: (-2.5));
  Container(height: size);
  Container(height: 2 * size);
  BoxConstraints(minHeight: 5);
  Container(height: rail ? 36 : null);
  Container(height: rail ? size : null);
  print('height: 10'); // SizedBox(height: 8)
}
''');
    expect(keys, [
      'sample.dart: SizedBox(height: 12) #1',
      'sample.dart: SizedBox(height: 12) #2',
      'sample.dart: SizedBox(height: 24) #1',
      'sample.dart: BoxConstraints.tightFor(height: 48) #1',
      'sample.dart: Container(height: (-2.5)) #1',
      'sample.dart: Container(height: rail ? 36 : null) #1',
    ]);
  });

  test('mui height baseline ignores line heights and data dimensions', () {
    final keys = layers.muiHeightLiteralKeys('sample.dart', '''
void build() {
  const TextStyle(height: 1.2);
  VideoPortSnapshot(height: 0);
}
''');
    expect(keys, isEmpty);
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

  test(
    'UI boundaries inspect imports, exports and conditional alternatives',
    () {
      const path = 'mobile/integration_test/sample.dart';
      const source = """
// import 'package:flutter/material.dart';
export 'package:flutter/widgets.dart' if (dart.library.io) 'package:flutter/cupertino.dart';
import 'package:material_ui/src/theme.dart' as m;
export 'package:cupertino_ui/cupertino_ui.dart';
""";
      expect(layers.checkUiBoundary(source, path), [
        '$path:2: package:flutter/cupertino.dart',
        '$path:3: package:material_ui/src/theme.dart',
        '$path:4: package:cupertino_ui/cupertino_ui.dart',
      ]);
    },
  );

  test(
    'mui and the picker have no Material access, the editor has Cupertino',
    () {
      for (final path in [
        'packages/foundation/mui/lib/src/themes/theme.dart',
        'packages/foundation/mui/test/a.dart',
        'mobile/lib/app/picker/picker_scope.dart',
      ]) {
        for (final uri in [
          'package:flutter/material.dart',
          'package:material_ui/material_ui.dart',
          'package:cupertino_ui/cupertino_ui.dart',
        ]) {
          expect(layers.checkUiBoundary("import '$uri';", path), isNotEmpty);
        }
      }
      expect(
        layers.checkUiBoundary(
          "import 'package:cupertino_ui/cupertino_ui.dart';",
          'packages/foundation/flutter_tiptap/test/a.dart',
        ),
        isEmpty,
      );
    },
  );

  test('SDK localization imports may expose widgets and Cupertino strings', () {
    const uri = 'package:flutter_localizations/flutter_localizations.dart';
    const path = 'mobile/tool/example.dart';
    for (final directive in [
      "import '$uri';",
      "export '$uri' show GlobalMaterialLocalizations;",
    ]) {
      expect(layers.checkUiBoundary(directive, path), isNotEmpty);
    }
    expect(
      layers.checkUiBoundary(
        "import '$uri' show GlobalWidgetsLocalizations, GlobalCupertinoLocalizations;",
        path,
      ),
      isEmpty,
    );
    expect(
      layers.checkUiBoundary(
        "import '$uri';",
        'mobile/lib/app/picker/picker_scope.dart',
      ),
      isEmpty,
    );
  });

  test('business widgets use mui text, selection and dialog primitives', () {
    const source =
        'void build() { EditableText(); SelectableRegion(); RawDialogRoute(); }';
    expect(layers.checkUiBoundary(source, 'mobile/lib/app.dart'), hasLength(3));
    expect(
      layers.checkUiBoundary(source, 'packages/foundation/mui/lib/src/a.dart'),
      isEmpty,
    );
    expect(
      layers.checkUiBoundary(source, 'mobile/test/app_test.dart'),
      isEmpty,
    );
    expect(
      layers.checkUiBoundary(
        'final type = EditableText;',
        'packages/feature/moodiary_sync/lib/src/presentation/widget/lan_widgets.dart',
      ),
      isEmpty,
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
