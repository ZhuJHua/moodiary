import 'dart:async';

import 'package:flutter/foundation.dart' show setEquals;
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'diary_list_operations.dart';
import 'home_reading_state.dart';

part 'home_diary_controller.freezed.dart';
part 'home_diary_controller.g.dart';

@freezed
abstract class HomeDiaryListState with _$HomeDiaryListState {
  const factory HomeDiaryListState({
    required List<DiarySummary> items,
    required DiarySort sort,
    required bool hasMoreBefore,
    required bool hasMoreAfter,
    @Default(false) bool isLoadingBefore,
    @Default(false) bool isLoadingAfter,
    Object? loadBeforeError,
    Object? loadAfterError,
    required int windowVersion,
  }) = _HomeDiaryListState;
}

@riverpod
class HomeDiaryController extends _$HomeDiaryController {
  static const _pageSize = 30;
  late DiaryRepository _repository;
  late DiarySort _sort;
  Set<String> _membership = {};
  int _windowVersion = 0;
  int _requestVersion = 0;
  int _eventVersion = 0;

  @override
  Future<HomeDiaryListState> build({
    String? categoryId,
    bool uncategorized = false,
    String? tagName,
  }) async {
    final operationRef = ref;
    _repository = ref.watch(diaryRepositoryProvider);
    _sort = DiarySort.getType(
      ref.watch(kvValueProvider(MoodiaryKVs.homeSortMode)),
    );
    _membership = {};
    final diaries = _repository.diaryEvents.listen(_onDiaryEvent);
    ref.onDispose(diaries.cancel);

    Future<Set<String>> Function()? readMembership;
    Stream<Object>? catalogEvents;
    if (uncategorized) {
      final categories = ref.watch(categoryRepositoryProvider);
      readMembership = () async => {
        for (final item in await categories.getAllCategories()) item.id,
      };
      catalogEvents = categories.categoryEvents;
    } else if (tagName != null) {
      final tags = ref.watch(tagRepositoryProvider);
      readMembership = () async => {
        for (final tag in await tags.getAllTags())
          if (tag.name == tagName) tag.id,
      };
      catalogEvents = tags.tagEvents;
    }

    if (readMembership != null && catalogEvents != null) {
      var pending = false;
      var running = false;
      var ready = false;
      Future<void> checkCatalog() async {
        if (!ready || running) {
          pending = true;
          return;
        }
        running = true;
        try {
          do {
            pending = false;
            final next = await readMembership!();
            if (!operationRef.mounted) return;
            if (!setEquals(next, _membership)) {
              operationRef.invalidateSelf();
              return;
            }
          } while (pending && operationRef.mounted);
        } finally {
          running = false;
        }
      }

      final sub = catalogEvents.listen((_) => unawaited(checkCatalog()));
      ref.onDispose(sub.cancel);
      _membership = await readMembership();
      if (!operationRef.mounted) return _emptyState();
      ready = true;
      if (pending) unawaited(checkCatalog());
    }

    while (operationRef.mounted) {
      final eventVersion = _eventVersion;
      final items = await _queryTopPage();
      if (!operationRef.mounted) break;
      if (eventVersion != _eventVersion) continue;
      return HomeDiaryListState(
        items: items,
        sort: _sort,
        hasMoreBefore: false,
        hasMoreAfter: items.length >= _pageSize,
        windowVersion: ++_windowVersion,
      );
    }
    return _emptyState();
  }

  HomeDiaryListState _emptyState() => HomeDiaryListState(
    items: const [],
    sort: _sort,
    hasMoreBefore: false,
    hasMoreAfter: false,
    windowVersion: _windowVersion,
  );

  Future<List<DiarySummary>> _queryTopPage() =>
      _repository.getDiarySummariesByCategory(
        categoryId: categoryId,
        uncategorized: uncategorized,
        tagName: tagName,
        sort: _sort,
        limit: _pageSize,
        offset: 0,
      );

  Future<String?> jumpToAnchor(HomeReadingAnchor anchor) async {
    final operationRef = ref;
    final request = ++_requestVersion;
    if (state.isLoading) {
      try {
        await future;
      } catch (_) {
        if (!operationRef.mounted || request != _requestVersion) return null;
      }
    }
    if (!operationRef.mounted ||
        request != _requestVersion ||
        anchor.sort != _sort) {
      return null;
    }
    try {
      while (operationRef.mounted && request == _requestVersion) {
        final eventVersion = _eventVersion;
        final window = await _repository.getDiarySummaryWindowAround(
          diaryId: anchor.diaryId,
          fallbackStamp: dbToTime(anchor.stampMicros),
          categoryId: categoryId,
          uncategorized: uncategorized,
          tagName: tagName,
          sort: _sort,
        );
        if (!operationRef.mounted || request != _requestVersion) return null;
        if (eventVersion != _eventVersion) continue;
        if (window.resolvedAnchorId case final id?
            when window.items.isNotEmpty) {
          state = .data(
            HomeDiaryListState(
              items: window.items,
              sort: _sort,
              hasMoreBefore: window.hasMoreBefore,
              hasMoreAfter: window.hasMoreAfter,
              windowVersion: ++_windowVersion,
            ),
          );
          return id;
        }
        state = .data(
          HomeDiaryListState(
            items: const [],
            sort: _sort,
            hasMoreBefore: false,
            hasMoreAfter: false,
            windowVersion: ++_windowVersion,
          ),
        );
        return null;
      }
    } catch (error, stack) {
      if (!operationRef.mounted || request != _requestVersion) return null;
      logger.e(
        'Home diary window read failed',
        error: error,
        stackTrace: stack,
      );
    }
    return null;
  }

  Future<bool> returnToTop() async {
    final operationRef = ref;
    final request = ++_requestVersion;
    if (state.isLoading) {
      try {
        await future;
      } catch (_) {
        if (!operationRef.mounted || request != _requestVersion) return false;
      }
    }
    if (!operationRef.mounted || request != _requestVersion) return false;
    try {
      while (operationRef.mounted && request == _requestVersion) {
        final eventVersion = _eventVersion;
        final items = await _queryTopPage();
        if (!operationRef.mounted || request != _requestVersion) return false;
        if (eventVersion != _eventVersion) continue;
        state = .data(
          HomeDiaryListState(
            items: items,
            sort: _sort,
            hasMoreBefore: false,
            hasMoreAfter: items.length >= _pageSize,
            windowVersion: ++_windowVersion,
          ),
        );
        return true;
      }
    } catch (error, stack) {
      if (!operationRef.mounted || request != _requestVersion) return false;
      logger.e('Home diary top read failed', error: error, stackTrace: stack);
    }
    return false;
  }

  void cancelPendingJump() => _requestVersion++;

  bool _belongs(Diary diary) =>
      diary.show &&
      (tagName != null
          ? diary.tagIds.any(_membership.contains)
          : uncategorized
          ? !_membership.contains(diary.categoryId)
          : categoryId == null || diary.categoryId == categoryId);

  void _onDiaryEvent(DiaryEvent event) {
    _eventVersion++;
    final page = state.value;
    if (page == null || state.isLoading) return;
    final currentItems = page.items;
    final items = applyListEvent(
      currentItems,
      event,
      belongs: _belongs,
      idOf: (diary) => diary.id,
      project: diarySummaryFromDiary,
      compare: diarySummarySortComparator(page.sort),
      mayHaveBefore: page.hasMoreBefore,
      mayHaveMore: page.hasMoreAfter,
    );
    if (!identical(items, currentItems)) {
      state = .data(page.copyWith(items: items));
      if (items.isEmpty && (page.hasMoreBefore || page.hasMoreAfter)) {
        unawaited(returnToTop());
      }
    }
  }

  Future<bool> loadEarlier() => _extend(before: true);
  Future<bool> loadMore() => _extend(before: false);

  Future<bool> _extend({required bool before}) async {
    final operationRef = ref;
    final initial = state.value;
    if (initial == null ||
        state.isLoading ||
        initial.items.isEmpty ||
        (before
            ? !initial.hasMoreBefore || initial.isLoadingBefore
            : !initial.hasMoreAfter || initial.isLoadingAfter)) {
      return false;
    }
    final boundary = before ? initial.items.first : initial.items.last;
    final eventVersion = _eventVersion;
    state = .data(
      before
          ? initial.copyWith(isLoadingBefore: true, loadBeforeError: null)
          : initial.copyWith(isLoadingAfter: true, loadAfterError: null),
    );
    try {
      final batch = before
          ? await _repository.getDiarySummariesBefore(
              boundary: boundary,
              categoryId: categoryId,
              uncategorized: uncategorized,
              tagName: tagName,
              sort: initial.sort,
            )
          : await _repository.getDiarySummariesAfter(
              boundary: boundary,
              categoryId: categoryId,
              uncategorized: uncategorized,
              tagName: tagName,
              sort: initial.sort,
            );
      if (!operationRef.mounted) return false;
      final latest = state.value;
      if (latest == null || latest.windowVersion != initial.windowVersion) {
        return false;
      }
      final currentBoundary = before
          ? latest.items.firstOrNull
          : latest.items.lastOrNull;
      if (eventVersion != _eventVersion || currentBoundary?.id != boundary.id) {
        state = .data(
          before
              ? latest.copyWith(isLoadingBefore: false)
              : latest.copyWith(isLoadingAfter: false),
        );
        return false;
      }
      final existing = {for (final item in latest.items) item.id};
      final fresh = [
        for (final item in batch.items)
          if (existing.add(item.id)) item,
      ];
      state = .data(
        before
            ? latest.copyWith(
                items: [...fresh, ...latest.items],
                hasMoreBefore: batch.hasMore,
                isLoadingBefore: false,
              )
            : latest.copyWith(
                items: [...latest.items, ...fresh],
                hasMoreAfter: batch.hasMore,
                isLoadingAfter: false,
              ),
      );
      return before ? fresh.isNotEmpty : batch.hasMore;
    } catch (error, stack) {
      if (!operationRef.mounted) return false;
      logger.e('Home diary pagination failed', error: error, stackTrace: stack);
      final latest = state.value;
      if (latest == null || latest.windowVersion != initial.windowVersion) {
        return false;
      }
      state = .data(
        before
            ? latest.copyWith(isLoadingBefore: false, loadBeforeError: error)
            : latest.copyWith(isLoadingAfter: false, loadAfterError: error),
      );
      return false;
    }
  }

  Future<int> softDeleteByIds(Set<String> ids) =>
      softDeleteDiariesByIds(_repository, ids);
}
