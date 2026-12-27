import 'package:license_hook/license_hook.dart';

void main(List<String> args) => buildLicenseManifest(
  args,
  rustDirs: const ['packages/foundation/fast_llama/rust'],
  packages: const ['sqlite3_vec'],
);
