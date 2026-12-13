import 'dart:convert';

import 'package:flutter_riverpod/misc.dart' show ProviderException;
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'diary_filter.dart';

part 'home_reading_state.freezed.dart';
part 'home_reading_state.g.dart';

@freezed
abstract class HomeReadingAnchor with _$HomeReadingAnchor {
  const factory HomeReadingAnchor({
    required DiarySort sort,
    required int viewMode,
    required String diaryId,
    required int stampMicros,
    required double leadingOffset,
  }) = _HomeReadingAnchor;

  const HomeReadingAnchor._();

  Map<String, Object> _toJson() => {
    'sort': sort.name,
    'viewMode': viewMode,
    'diaryId': diaryId,
    'stampMicros': stampMicros,
    'leadingOffset': leadingOffset,
  };

  static HomeReadingAnchor _decode(Object? value) {
    if (value
        case {
          'sort': final String sort,
          'viewMode': final int mode,
          'diaryId': final String id,
          'stampMicros': final int micros,
          'leadingOffset': final num offset,
        }
        when id.trim().isNotEmpty &&
            offset.isFinite &&
            ViewModeType.values.any((view) => view.number == mode) &&
            micros >= -8640000000000000000 &&
            micros <= 8640000000000000000) {
      final order = DiarySort.values
          .where((value) => value.name == sort)
          .firstOrNull;
      if (order != null) {
        return HomeReadingAnchor(
          sort: order,
          viewMode: mode,
          diaryId: id,
          stampMicros: micros,
          leadingOffset: offset.toDouble(),
        );
      }
    }
    throw const FormatException('Invalid Home reading anchor');
  }
}

@Freezed(copyWith: false)
abstract class PersistedHomeReadingState with _$PersistedHomeReadingState {
  const factory PersistedHomeReadingState._raw({
    @Default(DiaryFilter.all()) DiaryFilter filter,
    @Default(<String>[]) List<String> tagIds,
    HomeReadingAnchor? anchor,
  }) = _PersistedHomeReadingState;

  factory PersistedHomeReadingState({
    DiaryFilter filter = const DiaryFilter.all(),
    Iterable<String> tagIds = const [],
    HomeReadingAnchor? anchor,
  }) => PersistedHomeReadingState._raw(
    filter: filter,
    tagIds: filter.tagName == null
        ? const []
        : (tagIds.toSet().toList()..sort()),
    anchor: anchor,
  );

  const PersistedHomeReadingState._();

  static const int version = 1;

  PersistedHomeReadingState withAnchor(HomeReadingAnchor? anchor) =>
      PersistedHomeReadingState._raw(
        filter: filter,
        tagIds: tagIds,
        anchor: anchor,
      );

  String encode() => jsonEncode({
    'version': version,
    'filter': switch (filter) {
      DiaryFilter(:final categoryId?) => {'type': 'category', 'id': categoryId},
      DiaryFilter(:final tagName?) => {'type': 'tag', 'name': tagName},
      _ => {'type': filter.uncategorized ? 'uncategorized' : 'all'},
    },
    'tagIds': tagIds,
    'anchor': anchor?._toJson(),
  });

  static PersistedHomeReadingState decode(String? raw) {
    if (raw == null || raw.isEmpty) return PersistedHomeReadingState();
    try {
      if (jsonDecode(raw)
          case {
            'version': final int version,
            'filter': final value,
            'tagIds': final List ids,
            'anchor': final anchor,
          }
          when version == 1) {
        final filter = switch (value) {
          {'type': 'all'} => const DiaryFilter.all(),
          {'type': 'uncategorized'} => const DiaryFilter.uncategorized(),
          {'type': 'category', 'id': String id} when id.trim().isNotEmpty =>
            DiaryFilter.category(id),
          {'type': 'tag', 'name': String name} when name.trim().isNotEmpty =>
            DiaryFilter.tag(name),
          _ => throw const FormatException('Invalid Home diary filter'),
        };
        if (ids.every((id) => id is String && id.trim().isNotEmpty) &&
            (filter.tagName != null || ids.isEmpty)) {
          return PersistedHomeReadingState(
            filter: filter,
            tagIds: ids.cast<String>(),
            anchor: anchor == null ? null : HomeReadingAnchor._decode(anchor),
          );
        }
      }
    } on FormatException {
      return PersistedHomeReadingState();
    }
    return PersistedHomeReadingState();
  }
}

@freezed
abstract class HomeReadingState with _$HomeReadingState {
  const factory HomeReadingState({
    required PersistedHomeReadingState persisted,
    required bool filterValidated,
    HomeReadingAnchor? pendingResumeAnchor,
  }) = _HomeReadingState;

  const HomeReadingState._();

  DiaryFilter get filter => persisted.filter;
  List<String> get tagIds => persisted.tagIds;
  HomeReadingAnchor? get anchor => persisted.anchor;
}

enum HomeFilterChange { unchanged, renamed, deletedReset }

typedef HomeFilterReconciliation = ({HomeFilterChange change, String? newName});

String? _resolveTagName(
  String name,
  List<String> savedIds,
  Map<String, Tag> byId,
) {
  if (byId.values.any((tag) => !tag.deleted && tag.name == name)) return name;
  for (final id in savedIds) {
    if (byId[id] case Tag(deleted: false, :final name)) return name;
  }
  return null;
}

@Riverpod(keepAlive: true)
class HomeReadingStateController extends _$HomeReadingStateController {
  IKVStorage? _storage;
  static const _unchanged = (change: HomeFilterChange.unchanged, newName: null);

  @override
  HomeReadingState build() {
    try {
      _storage = ref.watch(kvStorageProvider);
    } on ProviderException catch (error) {
      if (KVStore.isInstalled ||
          error.exception is! StateError ||
          (error.exception as StateError).message !=
              'KVStore is not installed') {
        rethrow;
      }
      _storage = null;
    }
    final saved = PersistedHomeReadingState.decode(
      _storage?.get<String>(MoodiaryKVs.homeReadingState.name),
    );
    return HomeReadingState(
      persisted: saved,
      filterValidated: saved.filter.isAll || saved.filter.uncategorized,
      pendingResumeAnchor: saved.anchor,
    );
  }

  void _save(
    PersistedHomeReadingState saved, {
    required bool validated,
    HomeReadingAnchor? pending,
  }) {
    _storage?.set(MoodiaryKVs.homeReadingState.name, saved.encode());
    state = HomeReadingState(
      persisted: saved,
      filterValidated: validated,
      pendingResumeAnchor: pending,
    );
  }

  void selectFilter(DiaryFilter filter, {Iterable<String> tagIds = const []}) {
    if (filter == state.filter) return;
    _save(
      PersistedHomeReadingState(filter: filter, tagIds: tagIds),
      validated: true,
    );
  }

  void _validate() {
    if (!state.filterValidated) {
      state = state.copyWith(filterValidated: true);
    }
  }

  HomeFilterReconciliation _missing(bool allowDestructiveReset) {
    if (!allowDestructiveReset) return _unchanged;
    selectFilter(const .all());
    return (change: HomeFilterChange.deletedReset, newName: null);
  }

  HomeFilterReconciliation reconcileCategoryFilter({
    required List<Category> liveCategories,
    required bool allowDestructiveReset,
  }) {
    final id = state.filter.categoryId;
    if (id == null) return _unchanged;
    if (!liveCategories.any(
      (category) => !category.deleted && category.id == id,
    )) {
      return _missing(allowDestructiveReset);
    }
    _validate();
    return _unchanged;
  }

  HomeFilterReconciliation reconcileTagFilter({
    required Map<String, Tag> byId,
    required bool allowDestructiveReset,
  }) {
    final current = state.filter.tagName;
    if (current == null) return _unchanged;
    if (!allowDestructiveReset) return _unchanged;
    final name = _resolveTagName(current, state.tagIds, byId);
    if (name == null) return _missing(allowDestructiveReset);
    return _followTag(name, [
      for (final tag in byId.values)
        if (!tag.deleted && tag.name == name) tag.id,
    ]);
  }

  HomeFilterReconciliation _followTag(String name, Iterable<String> ids) {
    final renamed = state.filter.tagName != name;
    final saved = PersistedHomeReadingState(
      filter: DiaryFilter.tag(name),
      tagIds: ids,
      anchor: state.anchor,
    );
    if (saved != state.persisted) {
      _save(saved, validated: true, pending: state.pendingResumeAnchor);
    } else {
      _validate();
    }
    return renamed
        ? (change: HomeFilterChange.renamed, newName: name)
        : _unchanged;
  }

  void onLocalTagRenamed({
    required String oldName,
    required String newName,
    required Iterable<String> liveTagIdsForNewName,
  }) {
    if (state.filter.tagName == oldName) {
      _followTag(newName, liveTagIdsForNewName);
    }
  }

  void onSortChanged(DiarySort newSort) {
    if (state.anchor case final anchor? when anchor.sort != newSort) {
      clearReadingAnchor();
    }
  }

  void recordReadingAnchor(HomeReadingAnchor anchor) => _setAnchor(anchor);

  void _setAnchor(HomeReadingAnchor? anchor) => _save(
    state.persisted.withAnchor(anchor),
    validated: state.filterValidated,
  );

  void clearReadingAnchor() {
    if (state.anchor != null) _setAnchor(null);
  }

  void dismissResumePrompt() => clearReadingAnchor();

  HomeReadingAnchor? consumeResumePrompt() {
    final anchor = state.pendingResumeAnchor;
    if (anchor != null) {
      state = state.copyWith(pendingResumeAnchor: null);
    }
    return anchor;
  }
}
