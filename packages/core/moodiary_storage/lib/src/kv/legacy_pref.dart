import 'package:flutter/foundation.dart' show internal;
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

final class LegacyPrefsKVSource implements IKVSource {
  static const _accentKeys = ['themeAccentMode', 'themeAccentColor'];

  static Set<String> get _legacyKeys => {
    ...SecretKVMigration.movedKeys,
    ..._accentKeys,
    'lock',
    'webDavOption',
    'tencentId',
    'tencentKey',
    'startTime',
  };

  static Set<String> get _allKeys => {
    ...MoodiaryKVs.values.map((e) => e.name),
    ..._legacyKeys,
  };

  late final SharedPreferencesWithCache _prefs;

  Future<void> init() async {
    _prefs = await SharedPreferencesWithCache.create(
      cacheOptions: SharedPreferencesWithCacheOptions(allowList: _allKeys),
    );
  }

  @override
  T? get<T extends Object>(String key) => switch (T) {
    const (int) => _prefs.getInt(key) as T?,
    const (bool) => _prefs.getBool(key) as T?,
    const (double) => _prefs.getDouble(key) as T?,
    const (String) => _prefs.getString(key) as T?,
    const (List<String>) => _prefs.getStringList(key) as T?,
    _ => throw ArgumentError('Unsupported type: $T'),
  };

  // Keep the original integer keys available for the startup version migrator.
  @internal
  static void copyLegacyAccent(IKVSource source, IKVStorage target) {
    for (final key in _accentKeys) {
      try {
        final value = source.get<int>(key);
        if (value != null) target.set(key, value);
      } catch (e, s) {
        logger.e('KV 迁移：跳过 $key', error: e, stackTrace: s);
      }
    }
  }

  static Future<void> clearStore() =>
      SharedPreferencesAsync().clear(allowList: _allKeys);
}
