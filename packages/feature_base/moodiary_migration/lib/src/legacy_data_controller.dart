import 'dart:async';
import 'dart:io';

import 'package:moodiary_data/moodiary_data.dart';
import 'package:mui/mui.dart';

import 'legacy_data_exporter.dart';
import 'legacy_database_guard.dart';
import 'startup_migration_coordinator.dart';

enum LegacyPhase {
  landing,
  exporting,
  generated,
  saved,
  exportFailed,
  probeFailed,
}

class LegacyDataController extends ChangeNotifier {
  LegacyDataController({
    required this.exporter,
    required this.coordinator,
    required this.openDatabase,
    required this.diaries,
    required this.fonts,
  });
  final LegacyDataExporter Function() exporter;
  final StartupMigrationCoordinator coordinator;
  final Future<void> Function() openDatabase;
  final DiaryRepository Function() diaries;
  final FontRepository Function() fonts;
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _update(VoidCallback update) {
    if (_disposed) return;
    update();
    notifyListeners();
  }

  LegacyPhase phase = .landing;
  LegacyExportSummary? summary;
  String? archive;
  int archiveBytes = 0;
  int completed = 0;
  int total = 0;
  bool busy = false;
  bool cancelRequested = false;
  bool shared = false;
  Object? error;

  void start() {
    if (LegacyDatabaseGuard.state == LegacyDatabaseState.pending) {
      unawaited(_inspect());
    } else {
      phase = .probeFailed;
    }
  }

  Future<void> _inspect() async {
    _update(() => busy = true);
    try {
      final summary = await exporter().inspect();
      _update(() {
        this.summary = summary;
        phase = .landing;
      });
    } catch (error) {
      _update(() {
        this.error = error;
        phase = .exportFailed;
      });
    } finally {
      _update(() => busy = false);
    }
  }

  Future<void> _abandonLegacy() async {
    await openDatabase();
    if (_disposed) return;
    await coordinator.abandonLegacy(diaries: diaries(), fonts: fonts());
  }

  Future<void> retryGuard(Future<void> Function() resumeStartup) async {
    if (busy) return;
    _update(() => busy = true);
    try {
      await coordinator.probeLegacy();
      if (_disposed) return;
      if (LegacyDatabaseGuard.state == LegacyDatabaseState.abandoning) {
        await _abandonLegacy();
      }
      if (_disposed) return;
      switch (LegacyDatabaseGuard.state) {
        case LegacyDatabaseState.none:
          await resumeStartup();
        case LegacyDatabaseState.pending:
          await _inspect();
        case LegacyDatabaseState.probeFailed || LegacyDatabaseState.abandoning:
          _update(() => phase = .probeFailed);
      }
    } catch (_) {
      _update(() => phase = .probeFailed);
    } finally {
      _update(() => busy = false);
    }
  }

  Future<void> export() async {
    if (busy) return;
    _update(() {
      phase = .exporting;
      busy = true;
      cancelRequested = false;
      completed = 0;
      total = (summary?.mediaCount ?? 0) + 1;
    });
    try {
      final archive = await exporter().export(
        onProgress: (completed, total) {
          _update(() {
            this.completed = completed;
            this.total = total;
          });
        },
        isCancelled: () => _disposed || cancelRequested,
      );
      final size = await File(archive).length();
      _update(() {
        this.archive = archive;
        archiveBytes = size;
        shared = false;
        phase = .generated;
      });
    } on LegacyExportCancelled {
      _update(() => phase = .landing);
    } catch (error) {
      _update(() {
        this.error = error;
        phase = .exportFailed;
      });
    } finally {
      _update(() => busy = false);
    }
  }

  void cancel() => _update(() => cancelRequested = true);

  void markSaved() => _update(() => phase = .saved);

  Future<void> deliver(Future<bool> Function(String) save) async {
    if (busy) return;
    _update(() => busy = true);
    try {
      if (await save(archive!)) _update(() => shared = true);
    } finally {
      _update(() => busy = false);
    }
  }

  Future<void> abandon(
    Future<bool> Function() confirm,
    Future<void> Function() resumeStartup,
  ) async {
    if (busy) return;
    _update(() => busy = true);
    try {
      if (!await confirm() || _disposed) return;
      await _abandonLegacy();
      if (_disposed) return;
      if (LegacyDatabaseGuard.state == LegacyDatabaseState.none) {
        await resumeStartup();
      } else {
        _update(() => phase = .probeFailed);
      }
    } catch (_) {
      _update(() => phase = .probeFailed);
    } finally {
      _update(() => busy = false);
    }
  }
}
