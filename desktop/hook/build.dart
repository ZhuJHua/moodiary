import 'package:code_assets/code_assets.dart';
import 'package:license_hook/license_hook.dart';

void main(List<String> args) => buildLicenseManifest(
  args,
  // Every architecture of a universal build overwrites the same manifest.
  rustDirs: (input) =>
      input.config.buildCodeAssets && input.config.code.targetOS == OS.macOS
      ? const ['packages/foundation/fast_llama/rust']
      : const [],
  packages: const ['sqlite3_vec'],
);
