import 'dart:ffi' show Abi;
import 'dart:math' show min;
import 'dart:ui' show PlatformDispatcher;

import 'package:fast_llama/fast_llama.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'chat.dart';

part 'local_models.g.dart';

/// When `unified` is true, `vramBytes` is the GPU budget inside `ramBytes`,
/// not a separate memory pool.
typedef LocalHardware = ({int ramBytes, int vramBytes, bool unified});

// Absorbs BIOS/driver memory reservations (up to 960 MiB) while keeping every
// (N - 1) GiB strictly below N GB.
bool _meetsGB(int bytes, int gb) =>
    gb <= 0 || bytes >= (gb << 30) - (min(gb * 48, 960) << 20);

enum ModelRole {
  retrieval('Qwen3 Embedding + Reranker'),
  chat4('Qwen3.5 4B Q4', minimumGB: 16, minVramGB: 6, minRamGB: 16),
  chat9('Qwen3.5 9B Q4', minimumGB: 16, minVramGB: 8, minRamGB: 16),
  chat9q6('Qwen3.5 9B Q6', minimumGB: 24, minVramGB: 12, minRamGB: 16),
  chat27('Qwen3.8 27B Q4', minimumGB: 36, minVramGB: 24, minRamGB: 16),
  chat35q4(
    'Qwen4 35B-A3B Q4',
    minimumGB: 48,
    minVramGB: 12,
    minRamGB: 32,
    minTotalGB: 48,
  ),
  chat35(
    'Qwen4 35B-A3B Q5',
    minimumGB: 48,
    minVramGB: 16,
    minRamGB: 32,
    minTotalGB: 56,
  ),
  chat35q6(
    'Qwen4 35B-A3B Q6',
    minimumGB: 64,
    minVramGB: 16,
    minRamGB: 48,
    minTotalGB: 72,
  );

  const ModelRole(
    this.model, {
    this.minimumGB = 0,
    this.minVramGB = 0,
    this.minRamGB = 0,
    this.minTotalGB = 0,
  });
  final String model;
  final int minimumGB;
  final int minVramGB;
  final int minRamGB;
  final int minTotalGB;

  bool get chat => minimumGB > 0;
  static const retrievalContextTokens = 4096;
  static final chats = values
      .where((role) => role.chat)
      .toList(growable: false);

  bool supports(LocalHardware hardware) {
    if (!chat) return true;
    if (!_meetsGB(hardware.vramBytes, minVramGB)) return false;
    if (hardware.unified) return _meetsGB(hardware.ramBytes, minimumGB);
    return _meetsGB(hardware.ramBytes, minRamGB) &&
        _meetsGB(hardware.vramBytes + hardware.ramBytes, minTotalGB);
  }

  static int _contextFor(int bytes, (int?, int?, int?) tiers) {
    final (g128, g64, g32) = tiers;
    if (g128 != null && _meetsGB(bytes, g128)) return 131072;
    if (g64 != null && _meetsGB(bytes, g64)) return 65536;
    if (g32 != null && _meetsGB(bytes, g32)) return 32768;
    return localContextTokens;
  }

  int _unifiedContextTokens(int ramBytes) =>
      _contextFor(ramBytes, switch (this) {
        chat4 => (36, 24, 16),
        chat9 => (36, 24, null),
        chat9q6 => (48, 32, 24),
        chat27 => (64, 48, 36),
        chat35q4 || chat35 => (64, 48, null),
        chat35q6 => (64, null, null),
        retrieval => (null, null, null),
      });

  int _discreteContextTokens(int vramBytes, int totalBytes) =>
      _contextFor(minTotalGB > 0 ? totalBytes : vramBytes, switch (this) {
        chat4 => (12, 8, 6),
        chat9 => (16, 12, null),
        chat9q6 => (16, null, 12),
        chat27 => (32, null, 24),
        chat35q4 || chat35 => (64, 48, null),
        chat35q6 => (72, null, null),
        retrieval => (null, null, null),
      });

  int contextTokens(LocalHardware? hardware) {
    if (!chat) return retrievalContextTokens;
    if (hardware == null) return localContextTokens;
    if (hardware.unified) {
      final unifiedTokens = _unifiedContextTokens(hardware.ramBytes);
      // On Windows iGPU (UMA), WDDM can cap the Vulkan heap below total RAM.
      if (minTotalGB == 0 && hardware.vramBytes < hardware.ramBytes) {
        return min(
          unifiedTokens,
          _discreteContextTokens(hardware.vramBytes, hardware.ramBytes),
        );
      }
      return unifiedTokens;
    }
    return _discreteContextTokens(
      hardware.vramBytes,
      hardware.vramBytes + hardware.ramBytes,
    );
  }

  static ModelRole recommendedFor(LocalHardware? hardware) =>
      available(hardware).lastOrNull ?? chat9;

  static List<ModelRole> available(LocalHardware? hardware) {
    if (hardware == null) return const [];
    return [
      for (final role in chats)
        if (role.supports(hardware)) role,
    ];
  }

  static ModelRole? forModel(String id) =>
      chats.where((r) => r.model == id).firstOrNull;
}

enum ModelSource {
  huggingFace('Hugging Face'),
  modelScope('ModelScope');

  const ModelSource(this.label);
  final String label;

  static ModelSource of(String? name, {String? languageCode}) {
    if (name == null || name.isEmpty) {
      final code =
          languageCode ?? PlatformDispatcher.instance.locale.languageCode;
      return code == 'zh' ? modelScope : huggingFace;
    }
    return values.asNameMap()[name] ?? huggingFace;
  }
}

enum ModelPhase {
  absent,
  waiting,
  downloading,
  paused,
  verifying,
  installed,
  deleting,
  networkError,
  diskFull,
  damaged,
  fileError;

  bool get busy => this == waiting || this == downloading || this == verifying;
  bool get failed =>
      this == networkError ||
      this == diskFull ||
      this == damaged ||
      this == fileError;
}

typedef ModelStatus = ({
  ModelPhase phase,
  int received,
  int speed,
  int missing,
});

String modelSize(int bytes) => bytes >= 1000000000
    ? '${(bytes / 1e9).toStringAsFixed(1)} GB'
    : '${(bytes / 1048576).ceil()} MB';

// fast_llama builds for macOS arm64 (Metal) and Windows x64 (Vulkan).
@Riverpod(keepAlive: true)
Future<LocalHardware?> localHardware(Ref ref) async {
  try {
    switch (Abi.current()) {
      case Abi.macosArm64:
        final info = await AppInfo.getInfo();
        if (info is MacOsDeviceInfo && info.memorySize > 0) {
          return (
            ramBytes: info.memorySize,
            vramBytes: info.memorySize,
            unified: true,
          );
        }
      case Abi.windowsX64:
        await FastLlama.ensureInitialized();
        final info = await probeHardware();
        if (info != null) {
          return (
            ramBytes: info.ramBytes.toInt(),
            vramBytes: info.vramBytes.toInt(),
            unified: info.unified,
          );
        }
      default:
        break;
    }
  } catch (e, s) {
    logger.e('Cannot determine local AI hardware', error: e, stackTrace: s);
  }
  return null;
}

@Riverpod(keepAlive: true)
bool localModelsSupported(Ref ref) =>
    ModelRole.available(ref.watch(localHardwareProvider).value).isNotEmpty;
