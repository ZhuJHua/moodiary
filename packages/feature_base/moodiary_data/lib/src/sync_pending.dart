import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'sync_pending.freezed.dart';
part 'sync_pending.g.dart';

@freezed
abstract class SyncPendingState with _$SyncPendingState {
  const factory SyncPendingState({
    @Default(<String>{}) Set<String> newDiaryIds,
    @Default(<String>{}) Set<String> updateDiaryIds,
    @Default(<String>{}) Set<String> newCategoryIds,
    @Default(<String>{}) Set<String> updateCategoryIds,
  }) = _SyncPendingState;

  const SyncPendingState._();

  static const SyncPendingState empty = SyncPendingState();

  bool get isEmpty =>
      newDiaryIds.isEmpty &&
      updateDiaryIds.isEmpty &&
      newCategoryIds.isEmpty &&
      updateCategoryIds.isEmpty;
}

@Riverpod(keepAlive: true, name: 'syncPendingStateProvider')
class SyncPendingTracker extends _$SyncPendingTracker {
  @override
  SyncPendingState build() => SyncPendingState.empty;

  void begin({
    required Set<String> newDiaryIds,
    required Set<String> updateDiaryIds,
    required Set<String> newCategoryIds,
    required Set<String> updateCategoryIds,
  }) {
    state = SyncPendingState(
      newDiaryIds: newDiaryIds,
      updateDiaryIds: updateDiaryIds,
      newCategoryIds: newCategoryIds,
      updateCategoryIds: updateCategoryIds,
    );
  }

  void completeDiary(String id) {
    final v = state;
    if (!v.newDiaryIds.contains(id) && !v.updateDiaryIds.contains(id)) {
      return;
    }
    state = v.copyWith(
      newDiaryIds: {...v.newDiaryIds}..remove(id),
      updateDiaryIds: {...v.updateDiaryIds}..remove(id),
    );
  }

  void completeCategory(String id) {
    final v = state;
    if (!v.newCategoryIds.contains(id) && !v.updateCategoryIds.contains(id)) {
      return;
    }
    state = v.copyWith(
      newCategoryIds: {...v.newCategoryIds}..remove(id),
      updateCategoryIds: {...v.updateCategoryIds}..remove(id),
    );
  }

  void clear() {
    if (state.isEmpty) return;
    state = .empty;
  }
}

@Riverpod(keepAlive: true, name: 'syncDirtyDiaryIdsProvider')
class SyncDirtyTracker extends _$SyncDirtyTracker {
  @override
  Set<String> build() => const {};

  Set<String> consume() {
    final dirty = state;
    clear();
    return dirty;
  }

  void clear() {
    if (state.isNotEmpty) state = const {};
  }

  void markDirty(String id) {
    if (id.isEmpty || state.contains(id)) return;
    state = Set.unmodifiable({...state, id});
  }

  void clearDirty(String id) {
    if (!state.contains(id)) return;
    state = Set.unmodifiable({...state}..remove(id));
  }
}
