import 'dart:async';

import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_diary/moodiary_diary.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_sync/moodiary_sync.dart';
import 'package:mui/mui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'home_catalog_reconciler.g.dart';

@Riverpod(keepAlive: true)
class HomeCatalogReconciler extends _$HomeCatalogReconciler {
  bool Function()? _canToast;
  bool _pending = false;

  @override
  void build() {
    final filter = ref.watch(homeDiaryFilterProvider);
    ref.listen(kvValueProvider(MoodiaryKVs.homeSortMode), (_, sort) {
      ref
          .read(homeReadingStateControllerProvider.notifier)
          .onSortChanged(DiarySort.getType(sort));
    });
    ref.listen(syncOperationBusyProvider, (previous, busy) {
      if (previous == true && !busy) {
        final activeFilter = ref.read(homeDiaryFilterProvider);
        if (activeFilter.tagName != null) {
          ref.invalidate(tagsByIdProvider);
        } else if (activeFilter.categoryId != null) {
          ref.invalidate(categoryControllerProvider);
        }
      }
      _schedule();
    });
    if (filter.categoryId != null) {
      ref.listen(orderedCategoriesProvider, (_, _) => _schedule());
      ref.read(orderedCategoriesProvider);
    } else if (filter.tagName != null) {
      ref.listen(tagsByIdProvider, (_, _) => _schedule());
      ref.read(tagsByIdProvider);
    }
    _schedule();
  }

  void attachToastGate(bool Function() canToast) {
    _canToast = canToast;
    _schedule();
  }

  void detachToastGate(bool Function() canToast) {
    if (identical(_canToast, canToast)) _canToast = null;
  }

  void _schedule() {
    if (_pending) return;
    _pending = true;
    final operationRef = ref;
    scheduleMicrotask(() {
      _pending = false;
      if (!operationRef.mounted) return;
      _reconcile();
    });
  }

  void _reconcile() {
    final reading = ref.read(homeReadingStateControllerProvider);
    final controller = ref.read(homeReadingStateControllerProvider.notifier);
    controller.onSortChanged(
      DiarySort.getType(ref.read(kvValueProvider(MoodiaryKVs.homeSortMode))),
    );
    final allowReset = !ref.read(syncOperationBusyProvider);
    final HomeFilterReconciliation result;
    if (reading.filter.categoryId != null) {
      final data = ref.read(orderedCategoriesProvider);
      if (data is! AsyncData<List<Category>> ||
          data.isLoading ||
          data.hasError) {
        return;
      }
      result = controller.reconcileCategoryFilter(
        liveCategories: data.value,
        allowDestructiveReset: allowReset,
      );
    } else if (reading.filter.tagName != null) {
      final data = ref.read(tagsByIdProvider);
      if (data is! AsyncData<Map<String, Tag>> ||
          data.isLoading ||
          data.hasError) {
        return;
      }
      result = controller.reconcileTagFilter(
        byId: data.value,
        allowDestructiveReset: allowReset,
      );
    } else {
      return;
    }
    if (result.change == .deletedReset &&
        reading.filterValidated &&
        (_canToast?.call() ?? false)) {
      toast.info(
        message: reading.filter.tagName == null
            ? l10n.app.categoryDeletedReset
            : l10n.app.tagFilterReset,
      );
    }
  }
}
