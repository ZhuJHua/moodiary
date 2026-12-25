import 'dart:ffi' show Abi;
import 'dart:io';

import 'package:freezed_annotation/freezed_annotation.dart' hide checked;
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_migration/moodiary_migration.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../data/sync_data_providers.dart';

part 'storage_controller.freezed.dart';
part 'storage_controller.g.dart';

@Riverpod(keepAlive: true)
Future<bool> storageLocalModelsSupported(Ref ref) async {
  if (Abi.current() != Abi.macosArm64) return false;
  try {
    final info = await AppInfo.getInfo();
    return info is MacOsDeviceInfo && info.memorySize >= 16 << 30;
  } catch (_) {
    return false;
  }
}

@riverpod
Stream<StorageReport> storageReport(Ref ref) async* {
  final used = await ref
      .watch(diaryRepositoryProvider)
      .collectReferencedMedia();
  if (!ref.mounted) return;
  yield* StorageScanner().scan(
    StorageScanInput(
      referencedMedia: used,
      heldMedia: MediaHolds.snapshot(),
      includeLegacyBackups: LegacyBackups().dbEngineMigrated,
    ),
  );
}

@freezed
abstract class StorageDisplay with _$StorageDisplay {
  const StorageDisplay._();

  const factory StorageDisplay({
    /// The latest finished report, or the partial one during the first scan.
    StorageReport? report,
    @Default(true) bool scanning,
    Object? error,
  }) = _StorageDisplay;

  bool get canClean => !scanning && error == null;
}

/// Rescans keep the last finished report on screen until the new scan completes.
@riverpod
class StorageDisplayController extends _$StorageDisplayController {
  @override
  StorageDisplay build() {
    final live = ref.watch(storageReportProvider);
    final shown = stateOrNull?.report;
    if (live.hasError) {
      return StorageDisplay(report: shown, scanning: false, error: live.error);
    }
    final fresh = live.isLoading ? null : live.value;
    if (fresh != null && fresh.complete) {
      return StorageDisplay(report: fresh, scanning: false);
    }
    return StorageDisplay(
      report: shown?.complete == true ? shown : fresh,
      scanning: true,
    );
  }

  void dropCleaned(Set<StorageCleanupKind> kinds) {
    final report = state.report;
    if (report == null || kinds.isEmpty) return;
    state = state.copyWith(report: report.without(kinds));
  }
}

enum ReclaimSafety { safe, careful }

class Reclaimable {
  final StorageCleanupKind kind;
  final AsyncValue<int> status;
  final bool busy;
  final bool enabled;
  final StorageCandidates? candidates;

  const Reclaimable({
    required this.kind,
    required this.status,
    this.busy = false,
    this.enabled = true,
    this.candidates,
  });

  ReclaimSafety get safety => switch (kind) {
    .unusedMedia || .legacyBackup => .careful,
    _ => .safe,
  };
  Map<MediaType, int> get counts => candidates?.counts ?? const {};
  int get bytes => status.value ?? 0;
  bool get available =>
      enabled && !status.isLoading && !status.hasError && !busy && bytes > 0;
  int bytesIn(Iterable<StorageArea> areas) =>
      candidates?.areaBytes.entries
          .where((e) => areas.contains(e.key))
          .fold<int>(0, (sum, e) => sum + e.value) ??
      0;
}

List<Reclaimable> storageReclaimables(
  StorageReport? report, {
  required bool syncBusy,
  bool canClean = true,
}) => [
  if (report != null)
    for (final kind in StorageCleanupKind.values)
      if (report.finished(kind) && (report.candidates[kind]?.bytes ?? 0) > 0)
        Reclaimable(
          kind: kind,
          status: AsyncData(report.candidates[kind]!.bytes),
          candidates: report.candidates[kind],
          busy: (kind == .cache || kind == .unusedMedia) && syncBusy,
          enabled: canClean,
        ),
];

@freezed
abstract class StorageSelectionState with _$StorageSelectionState {
  const StorageSelectionState._();

  const factory StorageSelectionState({
    @Default({StorageCleanupKind.cache}) Set<StorageCleanupKind> checked,
    @Default(false) bool cleaning,
  }) = _StorageSelectionState;

  List<Reclaimable> selected(List<Reclaimable> items) =>
      items.where((i) => i.available && checked.contains(i.kind)).toList();
}

@riverpod
class StorageSelection extends _$StorageSelection {
  @override
  StorageSelectionState build() => const StorageSelectionState();

  void toggle(StorageCleanupKind kind) {
    if (state.cleaning) return;
    final checked = {...state.checked};
    if (!checked.add(kind)) checked.remove(kind);
    state = state.copyWith(checked: checked);
  }

  Future<int> clean(List<Reclaimable> confirmed) async {
    if (state.cleaning ||
        !ref.read(storageDisplayControllerProvider).canClean) {
      return 0;
    }
    final guard = ref.read(syncOperationGuardProvider);
    final selected = List<Reclaimable>.unmodifiable(confirmed);
    // Immutable candidate lists are captured before any await or refresh.
    state = state.copyWith(cleaning: true);
    var freed = 0;
    final cleaned = <StorageCleanupKind>{};
    try {
      for (final item in selected) {
        bool allowed() =>
            ref.mounted &&
            ref.read(storageDisplayControllerProvider).canClean &&
            item.available &&
            item.candidates != null;
        if (!allowed()) continue;
        Future<int> delete() async {
          // Revalidate after waiting for an export/import/sync to release the lock.
          if (!allowed()) return 0;
          cleaned.add(item.kind);
          return switch (item.kind) {
            .cache => await AppFiles.clearCache(
              filePaths: item.candidates!.files.map((f) => f.path).toSet(),
            ),
            .unusedMedia => await _deleteUnusedMedia(
              ref.read(diaryRepositoryProvider),
              item.candidates!.files,
            ),
            .legacyBackup => await LegacyBackups().delete(
              filePaths: item.candidates!.files.map((f) => f.path).toSet(),
            ),
          };
        }

        if (item.kind == .cache || item.kind == .unusedMedia) {
          freed += await guard.tryRun(() => runMediaExclusive(delete)) ?? 0;
        } else {
          freed += await delete();
        }
      }
      return freed;
    } finally {
      if (ref.mounted) {
        state = state.copyWith(cleaning: false);
        ref
            .read(storageDisplayControllerProvider.notifier)
            .dropCleaned(cleaned);
        ref.invalidate(storageReportProvider);
      }
    }
  }
}

Future<int> _deleteUnusedMedia(
  DiaryRepository repository,
  List<StorageCandidate> files,
) async {
  // Sync or an editor may have started using a file since the displayed scan.
  final fresh = StorageScanInput(
    referencedMedia: await repository.collectReferencedMedia(),
  );
  var freed = 0;
  for (final file in files) {
    try {
      final target = File(file.path);
      final stat = await target.stat();
      if (stat.type != FileSystemEntityType.file) continue;
      // Check ownership and delete in one main-isolate turn, so no media hold
      // can claim the file in between.
      if (fresh.references(file) ||
          MediaHolds.contains(
            file.area.mediaType!,
            target.uri.pathSegments.last,
          )) {
        continue;
      }
      target.deleteSync();
      freed += stat.size;
    } on PathNotFoundException {
      // Another cleaner already removed it.
    }
  }
  return freed;
}
