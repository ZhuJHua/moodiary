import 'dart:convert';
import 'dart:io';

import 'package:hooks/hooks.dart';

const _rustDirs = [
  'packages/foundation/fast_image/rust',
  'packages/foundation/fast_press/rust',
  'packages/foundation/fast_crypto/rust',
  'packages/foundation/fast_zip/rust',
  'packages/foundation/fast_core/rust',
];

const _externalLicensePackages = ['sqlite3_simple', 'flutter_tiptap', 'mui'];
const _outPath = 'assets/licenses/third_party.json';

typedef _Entry = ({List<String> packages, String text});

/// [rustDirs] and [packages] are what this app ships beyond the shared ones.
Future<void> buildLicenseManifest(
  List<String> args, {
  List<String> rustDirs = const [],
  List<String> Function(BuildInput input)? rustDirsFor,
  List<String> packages = const [],
}) => build(args, (input, output) async {
  // Flutter tests and native desktop builds share the host target.
  if (input.userDefines['licenses'] == false) return;
  final repoRoot = input.packageRoot.resolve('../');
  final crates = [
    for (final dir in [..._rustDirs, ...rustDirs, ...?rustDirsFor?.call(input)])
      repoRoot.resolve('$dir/'),
  ];
  final externalManifests = _externalLicenseManifests(repoRoot, [
    ..._externalLicensePackages,
    ...packages,
  ]);
  final lockFile = File.fromUri(
    input.packageRoot.resolve('.dart_tool/licenses_build.lock'),
  )..createSync(recursive: true);
  final lock = await lockFile.open(mode: FileMode.write);
  await lock.lock(FileLock.blockingExclusive);
  try {
    await _generate(
      input.packageName,
      crates,
      externalManifests,
      File.fromUri(input.packageRoot.resolve(_outPath)),
    );
  } finally {
    await lock.unlock();
    await lock.close();
  }
  output.dependencies.addAll([
    for (final dir in crates) ...[
      dir.resolve('Cargo.lock'),
      dir.resolve('about.toml'),
    ],
    ...externalManifests,
  ]);
});

List<Uri> _externalLicenseManifests(Uri repoRoot, List<String> names) {
  final config = File.fromUri(
    repoRoot.resolve('.dart_tool/package_config.json'),
  );
  if (!config.existsSync()) {
    throw StateError(
      '${config.path} is missing; run `fvm dart run melos bs` first.',
    );
  }
  final packages =
      (jsonDecode(config.readAsStringSync())
              as Map<String, dynamic>)['packages']
          as List;
  final roots = {
    for (final p in packages.cast<Map<String, dynamic>>())
      p['name'] as String: p['rootUri'] as String,
  };
  return [
    for (final name in names)
      switch (roots[name]) {
        final root? =>
          config.parent.uri.resolve('$root/').resolve('third_party.json'),
        null => throw StateError(
          '$name is not in the package config; the license manifest cannot '
          'cover its third-party sources.',
        ),
      },
  ];
}

List<_Entry> _externalEntries(File manifest) {
  if (!manifest.existsSync()) {
    throw StateError(
      '${manifest.path} is missing; the license manifest cannot cover it.',
    );
  }
  return [
    for (final e in jsonDecode(manifest.readAsStringSync()) as List)
      (
        packages: [
          for (final p in (e as Map<String, dynamic>)['packages'] as List)
            p as String,
        ],
        text: e['text'] as String,
      ),
  ];
}

Future<void> _generate(
  String packageName,
  List<Uri> rustDirs,
  List<Uri> externalManifests,
  File out,
) async {
  final texts = <String, Set<String>>{};
  for (final e in [
    for (final dir in rustDirs) ...await _rust(dir, packageName),
    for (final uri in externalManifests) ..._externalEntries(File.fromUri(uri)),
  ]) {
    texts.putIfAbsent(e.text, () => <String>{}).addAll(e.packages);
  }

  final entries =
      texts.entries.map((e) {
        final packages = e.value.toList()..sort();
        return {'packages': packages, 'text': e.key};
      }).toList()..sort((a, b) {
        final l = (a['packages']! as List).first as String;
        final r = (b['packages']! as List).first as String;
        return l.toLowerCase().compareTo(r.toLowerCase());
      });

  await out.parent.create(recursive: true);
  await out.writeAsString(
    '${const JsonEncoder.withIndent('  ').convert(entries)}\n',
  );
}

Future<List<_Entry>> _rust(Uri rustDir, String packageName) async {
  final setup =
      'Install cargo-about with '
      '`cargo install cargo-about --version 0.9.2 --locked --features cli`. '
      'For app-local tests only, set '
      '`hooks.user_defines.$packageName.licenses: false` in the workspace root pubspec.yaml.';
  final tempDir = await Directory.systemTemp.createTemp('cargo_about_');
  final String jsonOutput;
  try {
    final outFile = File.fromUri(tempDir.uri.resolve('about.json'));
    final ProcessResult proc;
    try {
      proc = await Process.run('cargo', [
        'about',
        'generate',
        '--format',
        'json',
        '-o',
        outFile.path,
      ], workingDirectory: rustDir.toFilePath());
    } on ProcessException {
      throw StateError('cargo not found on PATH. Install rustup. $setup');
    }
    if (proc.exitCode != 0) {
      stderr.write(proc.stderr);
      throw StateError(
        '`cargo about generate` failed in ${rustDir.toFilePath()}. $setup',
      );
    }
    jsonOutput = await outFile.readAsString();
  } finally {
    await tempDir.delete(recursive: true);
  }

  final licenses =
      (jsonDecode(jsonOutput) as Map<String, dynamic>)['licenses'] as List;
  return [
    for (final l in licenses.cast<Map<String, dynamic>>())
      (
        packages: [
          for (final u in l['used_by'] as List)
            _label(
              (u as Map<String, dynamic>)['crate'] as Map<String, dynamic>,
              'Rust',
            ),
        ],
        text: (l['text'] as String).trim(),
      ),
  ];
}

String _label(Map<String, dynamic> pkg, String origin) =>
    '${pkg['name']} ${pkg['version']} ($origin)';
