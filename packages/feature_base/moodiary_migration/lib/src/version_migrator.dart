import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:mui/mui.dart' show MuiAccent;
import 'package:pub_semver/pub_semver.dart';

class VersionMigrator {
  static Future<void> run({
    required MoodiaryDatabase database,
    IKVStorage? storage,
  }) async {
    if (MmkvKVStorage.legacyMigrationPending) return;
    final packageInfo = await AppInfo.getPackageInfo();
    await apply(
      database: database,
      storage: storage,
      currentVersion: '${packageInfo.version}+${packageInfo.buildNumber}',
    );
  }

  @visibleForTesting
  static Future<void> apply({
    required String currentVersion,
    MoodiaryDatabase? database,
    IKVStorage? storage,
  }) async {
    final kv = storage ?? KVStore.instance;
    migrateThemeAccent(kv);
    final appVersion = kv.get<String>(MoodiaryKVs.appVersion.name);
    if (appVersion != null) {
      await merge(lastAppVersion: appVersion, database: database, storage: kv);
    }
    if (appVersion == null) {
      kv.set(MoodiaryKVs.searchIndexBackfilled.name, true);
      kv.set(MoodiaryKVs.contentSchemaV2.name, true);
    }
    if (kDebugMode || appVersion == null || appVersion != currentVersion) {
      kv.set(MoodiaryKVs.appVersion.name, currentVersion);
    }
  }

  static void migrateThemeAccent(IKVStorage storage) {
    const modeKey = 'themeAccentMode';
    const colorKey = 'themeAccentColor';
    final mode = storage.get<int>(modeKey);
    final color = storage.get<int>(colorKey);
    if (mode == null && color == null) return;

    // A previous run may have persisted the preset before removing both keys.
    final presetKey = MoodiaryKVs.themeAccent.name;
    if (storage.get<String>(presetKey) == null) {
      // Custom mode used this seed by default when no color was stored.
      final accent = mode == 2
          ? _nearestAccent(color ?? 0xFF2E59A7)
          : MuiAccent.gray;
      storage.set(presetKey, accent.name);
      if (storage.get<String>(presetKey) != accent.name) return;
    }
    storage.remove(modeKey);
    storage.remove(colorKey);
  }

  @visibleForTesting
  static bool versionBelow(String lastAppVersion, String gate) {
    final parsed = Version.parse(lastAppVersion);
    final normalized = Version(parsed.major, parsed.minor, parsed.patch);
    return normalized < Version.parse(gate);
  }

  static Future<void> merge({
    required String lastAppVersion,
    MoodiaryDatabase? database,
    IKVStorage? storage,
  }) async {
    late final kv = storage ?? KVStore.instance;
    bool below(String version) => versionBelow(lastAppVersion, version);

    if (below('2.6.3')) {
      await MediaManager.regenerateMissingThumbnails();
    }

    if (below('2.7.3')) {
      kv.set(MoodiaryKVs.customFont.name, '');
    }

    if (below('2.8.0')) {
      kv.set(MoodiaryKVs.autoSync.name, false);
    }

    if (below('2.8.2') &&
        (kv.get<String>(MoodiaryKVs.assistantReasoningEffort.name) ??
                MoodiaryKVs.assistantReasoningEffort.defaultValue) ==
            '') {
      kv.set(MoodiaryKVs.assistantReasoningEffort.name, 'none');
    }

    if (below('2.9.1')) {
      await _purgeModel(kv, 'qwen3-0.6b-int8', keys: const ['moodLlmModelId']);
    }

    if (below('2.11.0')) {
      await _purgeModel(
        kv,
        'qwen3-embedding-0.6b-int8',
        keys: const [
          'embeddingModelId',
          'embeddingDim',
          'embeddingIndexStale',
          'modelDownloadEndpoint',
        ],
      );
      if (kv.get<String>(MoodiaryKVs.embeddingIndexIdentity.name) == null) {
        await database?.clearEmbeddingIndex();
      }
    }
  }
}

Future<void> _purgeModel(
  IKVStorage storage,
  String stem, {
  required List<String> keys,
}) async {
  for (final name in ['$stem.onnx', '$stem.tokenizer.json']) {
    for (final file in [name, '$name.part']) {
      try {
        await AppFiles.deleteFile(AppFiles.getRealPath('model', file));
      } catch (e, s) {
        logger.e('purge model failed: $file', error: e, stackTrace: s);
      }
    }
  }
  try {
    keys.forEach(storage.remove);
  } catch (e, s) {
    logger.e('remove model keys failed', error: e, stackTrace: s);
  }
}

MuiAccent _nearestAccent(int argb) {
  final target = _okLab(argb);
  var nearest = MuiAccent.gray;
  var bestDistance = double.infinity;
  for (final accent in MuiAccent.values) {
    final candidate = _okLab(accent.swatch.toARGB32());
    final dl = target.l - candidate.l;
    final da = target.a - candidate.a;
    final db = target.b - candidate.b;
    final distance = dl * dl + da * da + db * db;
    if (distance < bestDistance) {
      bestDistance = distance;
      nearest = accent;
    }
  }
  return nearest;
}

({double l, double a, double b}) _okLab(int argb) {
  double linear(int shift) {
    final channel = ((argb >> shift) & 0xff) / 255;
    return channel <= .04045
        ? channel / 12.92
        : math.pow((channel + .055) / 1.055, 2.4).toDouble();
  }

  final r = linear(16), g = linear(8), b = linear(0);
  double cubeRoot(double value) => math.pow(value, 1 / 3).toDouble();
  final x = cubeRoot(.4122214708 * r + .5363325363 * g + .0514459929 * b);
  final y = cubeRoot(.2119034982 * r + .6806995451 * g + .1073969566 * b);
  final z = cubeRoot(.0883024619 * r + .2817188376 * g + .6299787005 * b);
  return (
    l: .2104542553 * x + .793617785 * y - .0040720468 * z,
    a: 1.9779984951 * x - 2.428592205 * y + .4505937099 * z,
    b: .0259040371 * x + .7827717662 * y - .808675766 * z,
  );
}
