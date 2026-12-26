import 'dart:ffi' show Abi;
import 'dart:ui' show PlatformDispatcher;

import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'chat.dart';

part 'local_models.g.dart';

enum ModelRole {
  retrieval('Qwen3 Embedding + Reranker'),
  chat4('Qwen3.5 4B Q4', 16),
  chat9('Qwen3.5 9B Q4', 16),
  chat9q6('Qwen3.5 9B Q6', 24),
  chat27('Qwen3.8 27B Q4', 36),
  chat35q4('Qwen4 35B-A3B Q4', 48),
  chat35('Qwen4 35B-A3B Q5', 48),
  chat35q6('Qwen4 35B-A3B Q6', 64);

  const ModelRole(this.model, [this.minimumGB = 0]);
  final String model;
  final int minimumGB;
  bool get chat => minimumGB > 0;
  static const retrievalContextTokens = 4096;
  static final chats = values
      .where((role) => role.chat)
      .toList(growable: false);

  int contextTokens(int? bytes) {
    if (!chat) return retrievalContextTokens;
    final gb = (bytes ?? 0) >> 30;
    final (g128, g64, g32) = switch (this) {
      chat4 => (36, 24, 16),
      chat9 => (36, 24, 999),
      chat9q6 => (48, 32, 24),
      chat27 => (64, 48, 36),
      chat35q4 || chat35 => (64, 48, 999),
      chat35q6 => (64, 999, 999),
      retrieval => (999, 999, 999),
    };
    if (gb >= g128) return 131072;
    if (gb >= g64) return 65536;
    if (gb >= g32) return 32768;
    return localContextTokens;
  }

  static ModelRole recommendedFor(int? bytes) =>
      available(bytes).lastOrNull ?? chat9;

  static List<ModelRole> available(int? bytes) {
    if (bytes == null) return const [];
    return [
      for (final role in chats)
        if (bytes >= role.minimumGB << 30) role,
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

@Riverpod(keepAlive: true)
Future<int?> physicalMemory(Ref ref) async {
  try {
    final info = await AppInfo.getInfo();
    if (info is MacOsDeviceInfo) return info.memorySize;
  } catch (e, s) {
    logger.e('Cannot determine physical memory', error: e, stackTrace: s);
  }
  return null;
}

/// `fast_llama` is built for arm64 only.
@Riverpod(keepAlive: true)
bool localModelsSupported(Ref ref) =>
    Abi.current() == Abi.macosArm64 &&
    ModelRole.available(ref.watch(physicalMemoryProvider).value).isNotEmpty;
