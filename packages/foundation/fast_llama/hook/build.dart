import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:rust_hook/rust_hook.dart';

void main(List<String> args) => buildRustCrate(
  args,
  targets: {(OS.macOS, Architecture.arm64), (OS.windows, Architecture.x64)},
  extraEnv: (input) {
    if (input.config.code.targetOS != OS.windows) return const {};
    return {
      'GGML_AVX2': 'ON',
      'VULKAN_SDK': _vulkanSdk(),
      // The Vulkan build nests 222 characters deep, and MSVC stops at MAX_PATH (260).
      'CARGO_TARGET_DIR': '${Platform.environment['USERPROFILE']}\\.fl',
    };
  },
);

/// Found through PATH, since hooks_runner does not pass VULKAN_SDK on.
String _vulkanSdk() {
  for (final bin in (Platform.environment['PATH'] ?? '').split(';')) {
    if (bin.isEmpty) continue;
    final root = Directory(bin).parent.path;
    if (File('$root\\Include\\vulkan\\vulkan.hpp').existsSync() &&
        File('$root\\Lib\\vulkan-1.lib').existsSync()) {
      return root;
    }
  }
  throw StateError('Install the Vulkan SDK and add its Bin directory to PATH.');
}
