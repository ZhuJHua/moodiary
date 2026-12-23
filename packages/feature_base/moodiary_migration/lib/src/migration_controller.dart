import 'dart:async';
import 'dart:io';

import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_logging/moodiary_logging.dart' show logger;
import 'package:mui/mui.dart';

import 'editor_migration_service.dart';
import 'migration_stage.dart';
import 'startup_migration_coordinator.dart';

class MigrationController extends ChangeNotifier {
  MigrationController(
    this._coordinator, {
    required this.readDiaries,
    required this.readCategories,
  });
  final StartupMigrationCoordinator _coordinator;
  final DiaryRepository Function() readDiaries;
  final CategoryRepository Function() readCategories;
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  MigrationPhase phase = .landing;

  late final List<MigrationStage> stages = [
    if (EditorMigrationService.hasLegacyDiaries) .editor,
    if (EditorMigrationService.requiresContentUpgrade) .content,
  ];

  MigrationStage? activeStage;
  final Set<MigrationStage> completed = {};
  MigrationStage? failedStage;
  int done = 0;
  int total = 0;

  int editorFailed = 0;
  String? logPath;

  int summaryDiaries = 0;
  int summaryCategories = 0;

  late bool legacyGate = !_coordinator.canStartData;

  Future<bool> resumeStartup(Future<void> Function() resume) async {
    await _coordinator.startData(resume);
    if (_disposed) return false;
    if (_coordinator.canEnterHome) return true;
    legacyGate = false;
    notifyListeners();
    return false;
  }

  void _onProgress(int done, int total) {
    if (_disposed) return;

    this.done = done;
    this.total = total;
    notifyListeners();
  }

  void _enter(MigrationStage stage, {int total = 0}) {
    if (_disposed) return;

    activeStage = stage;
    done = 0;
    this.total = total;
    notifyListeners();
  }

  void _complete(MigrationStage stage) {
    if (_disposed) return;

    completed.add(stage);
    activeStage = null;
    done = 0;
    total = 0;
    notifyListeners();
  }

  Future<bool> run() async {
    if (_disposed || phase == .running) return false;

    phase = .running;
    activeStage = null;
    completed.clear();
    failedStage = null;
    done = 0;
    total = 0;
    editorFailed = 0;
    logPath = null;
    notifyListeners();
    try {
      final repository = readDiaries();
      final pending = await EditorMigrationService.pendingDiaries(
        repository: repository,
      );
      if (_disposed) return false;
      if (pending.isNotEmpty) _enter(.editor, total: pending.length);
      final report = await EditorMigrationService.migrateAll(
        pending,
        repository: repository,
        onProgress: _onProgress,
      );
      if (_disposed) return false;
      if (report.failed > 0) {
        final logPath = await _writeFailureLog(
          stage: MigrationStage.editor.name,
          failures: report.failures,
        );
        if (_disposed) return false;

        phase = .failed;
        failedStage = .editor;
        editorFailed = report.failed;
        this.logPath = logPath;
        notifyListeners();
        return false;
      }
      _complete(.editor);

      if (EditorMigrationService.requiresContentUpgrade) {
        _enter(.content);
        await EditorMigrationService.upgradeContent(
          repository: repository,
          onProgress: _onProgress,
        );
      }
      _complete(.content);
    } catch (e, s) {
      final redacted = EditorMigrationService.redactDbError(e);
      logger.e('forced migration failed', error: redacted, stackTrace: s);
      final failed = activeStage ?? MigrationStage.editor;
      String? logPath;
      try {
        logPath = await _writeFailureLog(
          stage: failed.name,
          error: redacted,
          stackTrace: s,
        );
      } catch (e, s) {
        logger.e('write migration failure log failed', error: e, stackTrace: s);
      }
      if (_disposed) return false;

      phase = .failed;
      failedStage = failed;
      this.logPath = logPath;
      notifyListeners();
      return false;
    }
    if (_disposed) return false;
    final contentOnly = !stages.contains(MigrationStage.editor);
    _coordinator.completeEditorMigration();
    var diaries = 0;
    var categories = 0;
    try {
      final categoriesRepository = readCategories();
      diaries = await readDiaries().countAllDiaries();
      categories = (await categoriesRepository.getAllCategories()).length;
    } catch (e, s) {
      logger.e('load migration summary failed', error: e, stackTrace: s);
    }
    if (_disposed) return false;

    phase = .done;

    summaryDiaries = diaries;
    summaryCategories = categories;
    notifyListeners();
    return contentOnly && _coordinator.canEnterHome;
  }

  Future<String> _writeFailureLog({
    required String stage,
    String? error,
    StackTrace? stackTrace,
    List<MigrationFailure> failures = const [],
  }) async {
    final buffer = StringBuffer()
      ..writeln('Moodiary migration failure log')
      ..writeln('time: ${DateTime.now().toIso8601String()}')
      ..writeln('stage: $stage');
    if (error != null) {
      buffer
        ..writeln('error: $error')
        ..writeln(stackTrace ?? '');
    }
    for (final f in failures) {
      buffer
        ..writeln('--- diary ${f.diaryId}')
        ..writeln(f.error)
        ..writeln(f.stackTrace);
    }
    final path = AppFiles.getCachePath('migration_failure.log');
    await File(path).writeAsString(buffer.toString());
    return path;
  }
}
