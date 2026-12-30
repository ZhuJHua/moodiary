import 'package:flutter_test/flutter_test.dart';

import '../../../tool/check_layers.dart' as layers;

void main() {
  test('desktop window code and plugins stay in their layer', () {
    const window = 'app/window/desktop_window.dart';
    expect(layers.checkAppImport('app/di/app_startup.dart', window), isEmpty);
    expect(layers.checkAppImport(window, 'app/router/router.dart'), isNotEmpty);
    const plugins =
        'dependencies:\n  video_player: any\n  window_manager: any\n';
    expect(layers.findPlatformPluginViolations('desktop', plugins), isEmpty);
    for (final dir in ['mobile', 'packages/feature/example']) {
      expect(layers.findPlatformPluginViolations(dir, plugins), hasLength(1));
    }
    expect(
      layers.findPlatformPluginViolations('desktop', '  image_picker: any'),
      isNotEmpty,
    );
  });

  test('platform screens are named by prefix and grouped by feature', () {
    const root = 'packages/feature/example/lib/src/presentation';
    List<String> check(String path, String source) =>
        layers.findPlatformNamingViolations(path, source);

    expect(
      check('$root/tag/desktop_tag_page.dart', 'class DesktopTagPage {}'),
      isEmpty,
    );
    expect(check('$root/tag/tag_row.dart', 'class TagRow {}'), isEmpty);
    expect(check('$root/tag/tag_page.dart', 'class TagPage {}'), hasLength(1));
    expect(
      check('$root/tag/tag_row.dart', 'class DesktopTagRow {}'),
      hasLength(1),
    );
    expect(
      check('$root/desktop/tag_row.dart', 'class TagRow {}'),
      hasLength(1),
    );
    expect(
      check('$root/tag/desktop_tag_page.dart', 'final page = MobileTagPage();'),
      hasLength(1),
    );
    expect(
      check('desktop/lib/app/router/router.dart', 'const MobileTagPage();'),
      hasLength(1),
    );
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
        'mobile/lib/app/picker/mobile_file_picker.dart',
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
        'mobile/lib/app/picker/mobile_file_picker.dart',
      ),
      isNotEmpty,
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
        'packages/feature/moodiary_sync/lib/src/presentation/lan/lan_widgets.dart',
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

  test('mobile overrides can bind startup and its generated provider', () {
    for (final suffix in ['.dart', '.g.dart']) {
      final target = 'app/di/app_startup$suffix';
      expect(layers.classifyAppFile(target), (
        layer: 5,
        module: 'app/di/app_startup',
      ));
      expect(layers.checkAppImport('app/di/overrides.dart', target), isEmpty);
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
                "export 'package:moodiary_mobile/app/build_badge.dart';\n",
            'moodiary_mobile',
          )
          .toList();
      expect(targets, [
        'app/settings/setting_routes.dart',
        'app/build_badge.dart',
      ]);
      expect(
        layers
            .checkAppImport('app/home/diary_home_page.dart', targets.first)
            .single
            .key,
        'app/home/diary_home_page.dart -> app/settings',
      );
    },
  );

  test('business radius guard flags numeric literals > 2', () {
    final violations = layers.businessRadiusViolations('sample.dart', '''
void build(dynamic theme) {
  BorderRadius.circular(12);
  const BorderRadius.all(Radius.circular(16));
  BoxDecoration(borderRadius: .circular(8));
  BoxDecoration(borderRadius: .circular(999));
  MuiShape.circular(12);
  MClip.circular(radius: 14, child: child);
  // Allowed micro-radii and semantic tokens:
  BorderRadius.circular(0);
  BoxDecoration(borderRadius: .circular(2));
  BorderRadius.all(const Radius.circular(1.5));
  BorderRadius.circular(theme.containerRadius(.group));
  BorderRadius.circular(MuiRadius.forHeight(40));
  MuiShape.circular(theme.radii.sm);
  MClip.circular(radius: theme.containerRadius(.group), child: child);
}
''');
    expect(violations, hasLength(6));
    expect(violations[0], contains('sample.dart:2'));
    expect(violations[1], contains('sample.dart:3'));
    expect(violations[2], contains('sample.dart:4'));
    expect(violations[3], contains('sample.dart:5'));
    expect(violations[4], contains('sample.dart:6'));
    expect(violations[5], contains('sample.dart:7'));
  });

  test(
    'mhaptics and fast_llama have strict ownership while fast_zip allows apps',
    () {
      const pubspecWithMhaptics =
          'name: moodiary_mobile\ndependencies:\n  mhaptics: any\n';
      const pubspecWithFastZip =
          'name: moodiary_mobile\ndependencies:\n  fast_zip: any\n';
      const muiPubspec = 'name: mui\ndependencies:\n  mhaptics: any\n';
      expect(
        layers.findNativePkgOwnerViolations(
          pkgName: 'moodiary_desktop',
          pubspecContent:
              'name: moodiary_desktop\ndependencies:\n  fast_llama: any\n',
          appPubNames: {'moodiary_desktop'},
        ),
        hasLength(1),
      );
      expect(
        layers.findNativePkgOwnerViolations(
          pkgName: 'moodiary_mobile',
          pubspecContent: pubspecWithMhaptics,
          appPubNames: {'moodiary_mobile'},
        ),
        ['moodiary_mobile -> mhaptics：该包只属于 mui'],
      );
      expect(
        layers.findNativePkgOwnerViolations(
          pkgName: 'mui',
          pubspecContent: muiPubspec,
          appPubNames: {'moodiary_mobile'},
        ),
        isEmpty,
      );
      expect(
        layers.findNativePkgOwnerViolations(
          pkgName: 'moodiary_mobile',
          pubspecContent: pubspecWithFastZip,
          appPubNames: {'moodiary_mobile'},
        ),
        isEmpty,
      );
    },
  );

  test(
    'theme purity bans MColors literals except transparent and readableOn',
    () {
      final violations = layers.findThemePurityViolations('sample.dart', '''
final a = MColors.white;
final b = MColors.black;
final c = Colors.red;
final ok1 = MColors.transparent;
final ok2 = Colors.transparent;
final ok3 = MColors.readableOn(bg);
final badPrefix = MColors.transparentBlack;
''');
      expect(violations, hasLength(4));
      expect(violations[0], contains('sample.dart:1'));
      expect(violations[1], contains('sample.dart:2'));
      expect(violations[2], contains('sample.dart:3'));
      expect(violations[3], contains('sample.dart:7'));
    },
  );
}
