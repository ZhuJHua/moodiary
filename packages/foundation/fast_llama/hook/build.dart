import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:rust_hook/rust_hook.dart';

void main(List<String> args) => buildRustCrate(
  args,
  targets: {(OS.macOS, Architecture.arm64), (OS.windows, Architecture.x64)},
  extraEnv: (input) {
    if (input.config.code.targetOS != OS.windows) return const {};
    final vulkanSdk = _resolveWindowsVulkanSdk();
    final epBase = input.packageRoot
        .resolve('rust/cmake/ep_base.cmake')
        .toFilePath();
    return {
      'GGML_AVX2': 'ON',
      'CMAKE_PROJECT_INCLUDE': epBase,
      'VULKAN_SDK': ?vulkanSdk,
    };
  },
);

String? _resolveWindowsVulkanSdk() {
  final env = Platform.environment;
  bool isSdkDir(String dir) =>
      File('$dir\\Lib\\vulkan-1.lib').existsSync() &&
      File('$dir\\Bin\\glslc.exe').existsSync();

  final fromEnv = env['VULKAN_SDK'];
  if (fromEnv != null && fromEnv.isNotEmpty && isSdkDir(fromEnv)) {
    return fromEnv;
  }

  // hooks_runner strips VULKAN_SDK but preserves PATH; derive the SDK root from
  // whichever PATH entry points to <VULKAN_SDK>\Bin.
  for (final raw in (env['PATH'] ?? '').split(';')) {
    final entry = raw.trim().replaceAll('"', '');
    if (entry.isEmpty || !File('$entry\\glslc.exe').existsSync()) continue;
    final root = Directory(entry).parent.path;
    if (isSdkDir(root)) return root;
  }

  final userProfile = env['USERPROFILE'];
  if (userProfile != null && userProfile.isNotEmpty) {
    final scoop = '$userProfile\\scoop\\apps\\vulkan\\current';
    if (isSdkDir(scoop)) return scoop;
  }

  final lunargRoot = Directory('${env['SYSTEMDRIVE'] ?? 'C:'}\\VulkanSDK');
  if (lunargRoot.existsSync()) {
    final versions =
        lunargRoot
            .listSync()
            .whereType<Directory>()
            .map((d) => d.path)
            .where(isSdkDir)
            .toList()
          ..sort();
    if (versions.isNotEmpty) return versions.last;
  }

  return null;
}
