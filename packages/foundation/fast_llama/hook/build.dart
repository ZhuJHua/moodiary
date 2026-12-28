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
      // Keep llama.cpp's nested vk-shaderc and vulkan-shaders-gen paths under Windows MAX_PATH (260).
      'CARGO_TARGET_DIR': _cargoTargetDir(input.packageRoot),
    };
  },
);

String _cargoTargetDir(Uri packageRoot) {
  final workspace = packageRoot
      .resolve('../../../.dart_tool/fast_llama')
      .toFilePath();
  final temp =
      '${Directory.systemTemp.path.replaceFirst(RegExp(r'[/\\]+$'), '')}\\fl';
  return workspace.length <= temp.length ? workspace : temp;
}

/// Found through PATH when hooks_runner strips VULKAN_SDK.
String _vulkanSdk() {
  bool isSdkRoot(String root) =>
      File('$root\\Include\\vulkan\\vulkan.hpp').existsSync() &&
      File('$root\\Lib\\vulkan-1.lib').existsSync();

  final envRoot = Platform.environment['VULKAN_SDK'];
  if (envRoot != null && envRoot.isNotEmpty && isSdkRoot(envRoot)) {
    return envRoot;
  }
  for (final raw in (Platform.environment['PATH'] ?? '').split(';')) {
    final entry = raw.replaceFirst(RegExp(r'[/\\]+$'), '');
    if (entry.isEmpty) continue;
    final root = Directory(entry).parent.path;
    if (isSdkRoot(root)) return root;
  }
  throw StateError('Install the Vulkan SDK and add its Bin directory to PATH.');
}
