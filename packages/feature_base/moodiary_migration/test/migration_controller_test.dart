import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_migration/moodiary_migration.dart';
import 'package:moodiary_migration/src/legacy_data_controller.dart';
import 'package:moodiary_migration/src/migration_controller.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';

class _Diaries extends Fake implements DiaryRepository {
  int attempts = 0;

  @override
  Future<List<Diary>> getLegacyFormatDiaries() async {
    if (++attempts == 1) {
      throw StateError('read failed, parameters: personal text');
    }
    return [];
  }

  @override
  Future<int> countAllDiaries() async => 7;
}

class _Categories extends Fake implements CategoryRepository {
  @override
  Future<List<Category>> getAllCategories() async => [
    Category.create(categoryName: 'Work'),
  ];
}

class _PausedExport extends Fake implements LegacyDataExporter {
  final resume = Completer<void>();

  @override
  Future<String> export({
    required void Function(int, int) onProgress,
    required bool Function() isCancelled,
  }) async {
    onProgress(1, 3);
    await resume.future;
    if (isCancelled()) throw const LegacyExportCancelled();
    throw StateError('cancellation was ignored');
  }
}

void main() {
  test('cancelling legacy export returns to the landing page without publishing an archive', () async {
    final exporter = _PausedExport();
    final controller = LegacyDataController(
      exporter: () => exporter,
      coordinator: StartupMigrationCoordinator(),
      openDatabase: () => fail('unexpected database access'),
      diaries: _Diaries.new,
      fonts: () => fail('unexpected font access'),
    );
    addTearDown(controller.dispose);
    final operation = controller.export();
    expect(controller.phase, LegacyPhase.exporting);
    expect((controller.completed, controller.total), (1, 3));
    controller.cancel();
    exporter.resume.complete();
    await operation;
    expect(controller.busy, isFalse);
    expect(controller.phase, LegacyPhase.landing);
    expect(controller.archive, isNull);
    expect(controller.error, isNull);
  });

  test('migration logs a redacted failure, keeps home gated and clears failure on retry', () async {
    final root = Directory.systemTemp.createTempSync('retry-migration-');
    addTearDown(() => root.deleteSync(recursive: true));
    PlatformService.get().applicationCachePath = root.path;
    addTearDown(PlatformService.resetForTesting);
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
    MoodiaryKVs.dbEngineMigrated.set(true);
    await LegacyDatabaseGuard.probe();
    final coordinator = StartupMigrationCoordinator();
    addTearDown(coordinator.completeEditorMigration);
    EditorMigrationService.requiresMigration = true;
    EditorMigrationService.hasLegacyDiaries = true;
    final diaries = _Diaries();
    final controller = MigrationController(
      coordinator,
      readDiaries: () => diaries,
      readCategories: _Categories.new,
    );
    addTearDown(controller.dispose);
    expect(await controller.resumeStartup(() async {}), isFalse);
    expect(await controller.run(), isFalse);
    expect(controller.phase, MigrationPhase.failed);
    expect(controller.failedStage, MigrationStage.editor);
    expect(coordinator.canEnterHome, isFalse);
    final log = await File(controller.logPath!).readAsString();
    expect(log, contains('read failed'));
    expect(log, isNot(contains('personal text')));
    final retry = controller.run();
    expect(controller.logPath, isNull);
    expect(controller.failedStage, isNull);
    expect(await controller.run(), isFalse);
    expect(await retry, isFalse);
    expect(controller.phase, MigrationPhase.done);
    expect(controller.summaryDiaries, 7);
    expect(controller.summaryCategories, 1);
    expect(coordinator.canEnterHome, isTrue);
    expect(diaries.attempts, 2);
  });
}
