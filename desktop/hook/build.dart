import 'package:license_hook/license_hook.dart';

void main(List<String> args) => buildLicenseManifest(
  args,
  rustDirs: ['packages/foundation/fast_llama/rust'],
  packages: ['sqlite3_vec'],
);
