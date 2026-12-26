import 'dart:convert';
import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:hooks/hooks.dart';
import 'package:license_hook/license_hook.dart';

bool _isAppleSilicon(List<String> args) {
  String? configPath;
  for (var i = 0; i < args.length; i++) {
    final arg = args[i];
    if (arg.startsWith('--config=')) {
      configPath = arg.substring('--config='.length);
      break;
    }
    if (arg == '--config' && i + 1 < args.length) {
      configPath = args[i + 1];
      break;
    }
  }
  if (configPath == null) return false;
  final json =
      jsonDecode(File(configPath).readAsStringSync()) as Map<String, Object?>;
  final input = BuildInput(json);
  if (!input.config.buildCodeAssets) return false;
  final code = input.config.code;
  return code.targetOS == OS.macOS &&
      code.targetArchitecture == Architecture.arm64;
}

void main(List<String> args) => buildLicenseManifest(
  args,
  rustDirs: _isAppleSilicon(args)
      ? const ['packages/foundation/fast_llama/rust']
      : const [],
  packages: const ['sqlite3_vec'],
);
