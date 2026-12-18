import 'dart:convert';
import 'dart:io';

final bool _hasFvm = () {
  try {
    return Process.runSync('fvm', ['--version']).exitCode == 0;
  } catch (_) {
    return false;
  }
}();

Future<int> _exec(
  String cmd,
  List<String> args, {
  String? cwd,
  String? echo,
}) async {
  stdout.writeln(
    '\$ ${echo ?? [cmd, ...args].join(' ')}'
    '${cwd != null ? '  (cwd: $cwd)' : ''}',
  );
  final proc = await Process.start(
    cmd,
    args,
    workingDirectory: cwd,
    mode: .inheritStdio,
    runInShell: Platform.isWindows,
  );
  return proc.exitCode;
}

Future<void> _run(
  String cmd,
  List<String> args, {
  String? cwd,
  String? echo,
}) async {
  final code = await _exec(cmd, args, cwd: cwd, echo: echo);
  if (code != 0) exit(code);
}

Future<void> _flutter(List<String> args, {required String? cwd}) => _hasFvm
    ? _run('fvm', ['flutter', ...args], cwd: cwd)
    : _run('flutter', args, cwd: cwd);

Future<void> _dart(List<String> args, {String? echo}) => _hasFvm
    ? _run('fvm', ['dart', ...args], echo: echo)
    : _run('dart', args, echo: echo);

/// Files git doesn't ignore: `dart format <dir>` would also walk
/// `mobile/build/`.
Future<void> _checkFormat(List<String>? dirs) async {
  final files = (await _captureNul('git', [
    'ls-files',
    '--cached',
    '--others',
    '--exclude-standard',
    '-z',
    '--',
    if (dirs == null) '*.dart' else ...[for (final dir in dirs) '$dir/*.dart'],
  ])).toSet().where((f) => File(f).existsSync()).toList();
  var failed = false;
  for (final batch in _commandLineBatches(files)) {
    final args = ['format', '--output=none', '--set-exit-if-changed', ...batch];
    final echo = 'dart format --set-exit-if-changed（${batch.length} 个文件）';
    final code = _hasFvm
        ? await _exec('fvm', ['dart', ...args], echo: echo)
        : await _exec('dart', args, echo: echo);
    failed |= code != 0;
  }
  if (failed) exit(1);
}

/// cmd.exe (`runInShell` on Windows) caps a command line at 8191 characters.
Iterable<List<String>> _commandLineBatches(List<String> args) sync* {
  if (!Platform.isWindows) {
    if (args.isNotEmpty) yield args;
    return;
  }
  const budget = 6000;
  var batch = <String>[];
  var length = 0;
  for (final arg in args) {
    if (batch.isNotEmpty && length + arg.length + 3 > budget) {
      yield batch;
      batch = [];
      length = 0;
    }
    batch.add(arg);
    length += arg.length + 3;
  }
  if (batch.isNotEmpty) yield batch;
}

Future<List<String>> _capture(String cmd, List<String> args) async {
  final r = await Process.run(cmd, args, runInShell: Platform.isWindows);
  if (r.exitCode != 0) {
    stderr.write(r.stderr);
    exit(r.exitCode);
  }
  return const LineSplitter().convert(r.stdout as String);
}

Future<List<String>> _captureNul(String cmd, List<String> args) async {
  final r = await Process.run(cmd, args, runInShell: Platform.isWindows);
  if (r.exitCode != 0) {
    stderr.write(r.stderr);
    exit(r.exitCode);
  }
  return (r.stdout as String).split('\x00').where((f) => f.isNotEmpty).toList();
}

Future<String> _branchBase() async {
  final r = await Process.run('git', ['merge-base', 'origin/develop', 'HEAD']);
  if (r.exitCode != 0) return 'HEAD';
  return (r.stdout as String).trim();
}

Future<Map<String, String>> _packageDirs() async {
  final root = Directory.current.path;
  final packages = (jsonDecode(
    (await _capture('melos', ['list', '--json'])).join(),
  ) as List).cast<Map<String, dynamic>>();
  return {
    for (final p in packages)
      p['name'] as String: (p['location'] as String).substring(root.length + 1),
  };
}

bool _triggersFullTest(String path) =>
    path == 'pubspec.yaml' ||
    path == 'pubspec.lock' ||
    path == '.fvmrc' ||
    path == '.github/workflows/quality.yml' ||
    path.startsWith('third_party/') ||
    path.startsWith('tool/') ||
    path.startsWith('i18n/');

Future<List<String>?> _affectedPackages(
  String ref,
  Map<String, String> dirs,
) async {
  // A range ignores the working tree, e.g. CI's edits to pubspec.yaml.
  final isRange = ref.contains('..');
  final changed = {
    ...await _captureNul('git', [
      'diff',
      '--name-only',
      '--no-renames',
      '-z',
      ref,
    ]),
    if (!isRange)
      ...await _captureNul('git', [
        'ls-files',
        '--others',
        '--exclude-standard',
        '-z',
      ]),
  }.toList();
  final fullTriggers = changed.where(_triggersFullTest).toList()..sort();
  if (fullTriggers.isNotEmpty) {
    stdout.writeln('公共配置或工具文件有改动（${fullTriggers.join(', ')}），检查全仓。');
    return null;
  }

  final graph =
      (jsonDecode((await _capture('melos', ['list', '--graph'])).join())
              as Map<String, dynamic>)
          .map((k, v) => MapEntry(k, (v as List).cast<String>()));

  final direct = <String>{};
  for (final f in changed) {
    for (final e in dirs.entries) {
      // Covered by cargo; Dart tests never load the native library.
      if (f.startsWith('${e.value}/rust/')) continue;
      if (f.startsWith('${e.value}/')) direct.add(e.key);
    }
  }

  final affected = {...direct};
  var grew = true;
  while (grew) {
    grew = false;
    for (final e in graph.entries) {
      if (!affected.contains(e.key) && e.value.any(affected.contains)) {
        affected.add(e.key);
        grew = true;
      }
    }
  }
  final result = affected.toList()..sort();
  stdout.writeln(
    '改动的包：${direct.isEmpty ? '无' : (direct.toList()..sort()).join(', ')}\n'
    '受影响的包（含依赖方）：${result.isEmpty ? '无' : result.join(', ')}',
  );
  return result;
}

/// `packages` is null for the whole repo, otherwise the packages changed
/// since `--diff=<ref>` (default: merge-base with origin/develop) plus their
/// dependents.
Future<
  ({
    Map<String, String> dirs,
    List<String>? packages,
    String? ref,
    List<String> rest,
  })
>
_scope(List<String> args, {required bool wholeRepoByDefault}) async {
  var all = false;
  String? diff;
  final rest = <String>[];
  for (final a in args) {
    if (a == '--all') {
      all = true;
    } else if (a.startsWith('--diff=')) {
      diff = a.substring('--diff='.length);
    } else {
      rest.add(a);
    }
  }
  final dirs = await _packageDirs();
  if (all || (diff == null && wholeRepoByDefault)) {
    return (dirs: dirs, packages: null, ref: null, rest: rest);
  }
  final ref = diff ?? await _branchBase();
  final packages = await _affectedPackages(ref, dirs);
  return (dirs: dirs, packages: packages, ref: ref, rest: rest);
}

const _frbPkgDirs = [
  'packages/foundation/fast_crypto',
  'packages/foundation/fast_image',
  'packages/foundation/fast_press',
  'packages/foundation/fast_tokenizer',
  'packages/foundation/fast_zip',
  'packages/foundation/fast_core',
];

const _frbAnchorDir = 'packages/foundation/fast_image';

Future<void> _assertCodegenVersion() async {
  final pinned =
      RegExp(
            r'^\s*flutter_rust_bridge:\s*(\S+)(?:\s+#.*)?\s*$',
            multiLine: true,
          )
          .firstMatch(File('$_frbAnchorDir/pubspec.yaml').readAsStringSync())
          ?.group(1);
  if (pinned == null) {
    stderr.writeln(
      '✗ 读不到 $_frbAnchorDir/pubspec.yaml 里的 flutter_rust_bridge 版本',
    );
    exit(1);
  }
  final ProcessResult r;
  try {
    r = await Process.run('flutter_rust_bridge_codegen', [
      '--version',
    ], runInShell: Platform.isWindows);
  } catch (_) {
    stderr.writeln(
      '✗ 找不到 flutter_rust_bridge_codegen。安装与 pubspec 一致的版本：\n'
      '    cargo install flutter_rust_bridge_codegen --version $pinned --locked',
    );
    exit(1);
  }
  final actual = RegExp(r'(\d+\.\S+)')
      .firstMatch('${r.stdout}'.trim())
      ?.group(1);
  if (actual != pinned) {
    stderr.writeln(
      '✗ codegen 版本不一致：CLI = ${actual ?? '未知'}，pubspec 钉的是 $pinned。\n'
      '  直接生成会把仓库里的钉版本改写成 CLI 的版本。请先对齐：\n'
      '    cargo install flutter_rust_bridge_codegen --version $pinned --locked',
    );
    exit(1);
  }
}

Future<void> _genRust() async {
  await _assertCodegenVersion();
  for (final dir in _frbPkgDirs) {
    await _run('flutter_rust_bridge_codegen', ['generate'], cwd: dir);
    await _run('cargo', ['fmt', '--all'], cwd: '$dir/rust');
    await _run('fvm', ['dart', 'analyze', '$dir/lib/src/rust']);
  }
}

Future<void> _checkLayers() => _dart(['tool/check_layers.dart']);

const _slangPkgDirs = [
  'packages/core/moodiary_i18n',
  'packages/foundation/mui',
];

const _pigeonPkgDirs = [
  'desktop',
  'packages/core/moodiary_native',
  'packages/foundation/mhaptics',
];

Future<void> _pigeon() async {
  for (final dir in _pigeonPkgDirs) {
    final inputs =
        Directory('$dir/pigeons').listSync().whereType<File>().toList()
          ..sort((a, b) => a.path.compareTo(b.path));
    for (final input in inputs) {
      await _run('fvm', [
        'dart',
        'run',
        'pigeon',
        '--input',
        'pigeons/${input.uri.pathSegments.last}',
      ], cwd: dir);
    }
    await _run('fvm', ['dart', 'format', '$dir/lib']);
  }
}

Future<void> _i18n() async {
  for (final dir in _slangPkgDirs) {
    await _run('fvm', ['dart', 'run', 'slang'], cwd: dir);
  }
}

final Map<String, Future<void> Function(List<String> rest)> _tasks = {
  'run': (rest) async {
    await _flutter(['run', ...rest], cwd: 'mobile');
  },
  'build-apk': (rest) async {
    final hasFlavor = rest.any(
      (arg) => arg == '--flavor' || arg.startsWith('--flavor='),
    );
    await _flutter([
      'build',
      'apk',
      if (!hasFlavor) ...['--flavor', 'production'],
      ...rest,
    ], cwd: 'mobile');
  },
  'build-ios': (rest) async {
    await _flutter(['build', 'ios', ...rest], cwd: 'mobile');
  },
  'run-desktop': (rest) => _flutter([
    'run',
    if (!rest.any(
      (arg) =>
          arg == '-d' || arg.startsWith('--device-id') || arg.startsWith('-d='),
    )) ...[
      '-d',
      Platform.operatingSystem,
    ],
    ...rest,
  ], cwd: 'desktop'),
  'build-macos': (rest) =>
      _flutter(['build', 'macos', ...rest], cwd: 'desktop'),
  'build-windows': (rest) =>
      _flutter(['build', 'windows', ...rest], cwd: 'desktop'),
  'analyze': (rest) async {
    await _dart(['tool/check_generated.dart']);
    await _checkLayers();
    final scope = await _scope(rest, wholeRepoByDefault: true);
    final packages = scope.packages;
    if (packages != null && packages.isEmpty) {
      stdout.writeln('相对 ${scope.ref} 没有受影响的包，跳过格式检查和 flutter analyze。');
      return;
    }
    final dirs = packages == null
        ? null
        : [for (final name in packages) scope.dirs[name]!];
    await _checkFormat(dirs);
    await _flutter(['analyze', ...?dirs, ...scope.rest], cwd: null);
  },
  'check-layers': (_) => _checkLayers(),
  'deps': (rest) => _run('fvm', ['dart', 'tool/dep_graph.dart', ...rest]),
  'test': (rest) async {
    final scope = await _scope(rest, wholeRepoByDefault: false);
    final packages = scope.packages;
    if (packages != null && packages.isEmpty) {
      stdout.writeln('相对 ${scope.ref} 没有受影响的包，跳过测试。');
      return;
    }
    final dirs = scope.dirs;
    final testDirs = [
      for (final name in (packages ?? dirs.keys.toList())..sort())
        if (Directory('${dirs[name]}/test').existsSync()) '${dirs[name]}/test',
    ];
    if (testDirs.isEmpty) {
      stdout.writeln('受影响的包里没有测试，跳过。');
      return;
    }
    await _flutter(['test', ...testDirs, ...scope.rest], cwd: null);
  },
  'test-mobile': (rest) => _flutter(['test', ...rest], cwd: 'mobile'),
  'test-desktop': (rest) => _flutter(['test', ...rest], cwd: 'desktop'),
  'build-runner': (_) async {
    await _run('melos', [
      'exec',
      '--depends-on=build_runner',
      '-c',
      '1',
      '--',
      'fvm',
      'dart',
      'run',
      'build_runner',
      'build',
    ]);
    await _run('fvm', ['dart', 'format', '.']);
  },
  'gen-rust': (_) => _genRust(),
  'i18n': (_) => _i18n(),
  'pigeon': (_) => _pigeon(),
  'migrations': (_) => _run('fvm', [
    'dart',
    'run',
    'drift_dev',
    'make-migrations',
  ], cwd: 'packages/feature_base/moodiary_data'),
  'gen': (_) async {
    await _genRust();
    await _i18n();
    await _pigeon();
  },
  'clean': (_) async {
    for (final path in ['.dart_tool/hooks_runner']) {
      final dir = Directory(path);
      if (dir.existsSync()) {
        dir.deleteSync(recursive: true);
        stdout.writeln('已删除 $path/');
      } else {
        stdout.writeln('$path/ 不存在，跳过。');
      }
    }
  },
};

Future<void> main(List<String> argv) async {
  final cmd = argv.isEmpty ? null : argv.first;
  final task = cmd == null ? null : _tasks[cmd];
  if (task == null) {
    final out = cmd == null ? stdout : stderr;
    if (cmd != null) out.writeln('未知命令：$cmd\n');
    out.writeln('可用命令：');
    for (final k in _tasks.keys) {
      out.writeln('  $k');
    }
    out.writeln('\n用法：dart tool/task.dart <command> [-- extra flutter args]');
    exit(cmd == null ? 0 : 2);
  }
  final rest = argv.skip(1).where((a) => a != '--').toList();
  await task(rest);
}
