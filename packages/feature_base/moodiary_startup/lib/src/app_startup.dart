import 'package:fast_image/fast_image.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_migration/moodiary_migration.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_theme/moodiary_theme.dart';
import 'package:path/path.dart' as path;
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'bootstrap.dart';
import 'locale.dart';
import 'startup_contribution.dart';

Future<void> runAppStartup(Ref ref) async {
  try {
    final contributions = ref.read(startupContributionsProvider);
    for (final contribution in contributions) {
      contribution.onBoot?.call(ref);
    }

    // Phase 1: pure native/platform initializers (zero business state).
    await Future.wait<void>([
      MGlassApp.initialize(),
      FastImageRuntime.init(),
      bootstrapPlatform(ref),
    ]);

    // Phase 2: local storage and basic prefs — strictly before DB open.
    final secureKv = await FlutterSecureStorageKVStorage.create();
    SecureKVStore.install(secureKv);
    final kv = await MmkvKVStorage.create(
      rootDir: path.join(PlatformService.get().applicationSupportPath, 'mmkv'),
      secureKv: secureKv,
    );
    KVStore.install(kv);
    if (!MmkvKVStorage.legacyMigrationPending) {
      VersionMigrator.migrateThemeAccent(kv);
    }
    await AppLockPin.load();
    await _initLocaleSafely();

    // Phase 3: database and storage hooks, legacy gate, theme, app and data.
    await Future.wait<void>([
      ref.read(moodiaryDatabaseAsyncProvider.future),
      _runStorageReadyHooks(ref, contributions),
    ]);
    final coordinator = ref.read(startupMigrationCoordinatorProvider);
    if (await coordinator.probeLegacy() == LegacyDatabaseState.abandoning) {
      try {
        await coordinator.abandonLegacy(
          diaries: ref.read(diaryRepositoryProvider),
          fonts: ref.read(fontRepositoryProvider),
        );
      } catch (error, stack) {
        logger.e(
          'legacy quarantine interrupted',
          error: error,
          stackTrace: stack,
        );
      }
    }
    await _initTheme(ref);
    for (final contribution in contributions) {
      contribution.onAppReady?.call(ref);
    }
    if (ref.read(migrationGateProvider).canStartData) {
      await coordinator.startData(() => resumeDataStartup(ref));
    }
  } catch (error, stack) {
    logger.f('bootstrap failed', error: error, stackTrace: stack);
    rethrow;
  }
}

Future<void> _runStorageReadyHooks(
  Ref ref,
  List<StartupContribution> contributions,
) async {
  for (final contribution in contributions) {
    if (contribution.onStorageReady case final start?) await start(ref);
  }
}

Future<void> _initLocaleSafely() async {
  try {
    await setupPluralResolvers();
    await applyStoredLanguage();
  } catch (error, stack) {
    logger.e(
      'locale init failed, staying on base',
      error: error,
      stackTrace: stack,
    );
  }
}

Future<void> _initTheme(Ref ref) async {
  final settings = ref.read(appSettingsControllerProvider.notifier);
  final mode = themeModeFromIndex(MoodiaryKVs.themeMode.get());
  final builder = ref.read(themeBuilderProvider);
  try {
    final font = await ref.read(fontRepositoryProvider).getActiveFont();
    settings.initFromBuilt(
      await builder.buildTheme(customFont: font?.themeDescriptor),
      themeMode: mode,
    );
  } catch (error, stack) {
    logger.e(
      'theme init failed, using default',
      error: error,
      stackTrace: stack,
    );
    try {
      settings.initFromBuilt(await builder.buildTheme(), themeMode: mode);
    } catch (error, stack) {
      logger.e('default theme build failed', error: error, stackTrace: stack);
    }
  }
}
