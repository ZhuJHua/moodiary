import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_diary/moodiary_diary.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_sync/moodiary_sync.dart';
import 'package:moodiary_utils/moodiary_utils.dart';
import 'package:mui/mui.dart';

import 'home_catalog_reconciler.dart';

class DiaryHomePage extends ConsumerStatefulWidget {
  final VoidCallback? onOpenDrawer;
  final bool Function()? isActiveTab;
  final ValueListenable<int>? returnToTopSignal;

  const DiaryHomePage({
    super.key,
    this.onOpenDrawer,
    this.isActiveTab,
    this.returnToTopSignal,
  });

  @override
  ConsumerState<DiaryHomePage> createState() => _DiaryHomePageState();
}

class _DiaryHomePageState extends ConsumerState<DiaryHomePage> {
  final _view = HomeDiaryViewController();
  HomeCatalogReconciler? _reconciler;
  ProviderSubscription<void>? _reconcilerSub;

  bool _canShowCatalogToast() =>
      mounted &&
      (widget.isActiveTab?.call() ?? true) &&
      (ModalRoute.of(context)?.isCurrent ?? false);

  @override
  void initState() {
    super.initState();
    widget.returnToTopSignal?.addListener(_returnToTop);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_reconcilerSub == null) {
      final container = ProviderScope.containerOf(context, listen: false);
      _reconcilerSub = container.listen(
        homeCatalogReconcilerProvider,
        (_, _) {},
      );
      final reconciler = container.read(homeCatalogReconcilerProvider.notifier);
      _reconciler = reconciler;
      reconciler.attachToastGate(_canShowCatalogToast);
    }
  }

  @override
  void didUpdateWidget(DiaryHomePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.returnToTopSignal != widget.returnToTopSignal) {
      oldWidget.returnToTopSignal?.removeListener(_returnToTop);
      widget.returnToTopSignal?.addListener(_returnToTop);
    }
  }

  void _returnToTop() {
    ref.read(homeReadingStateControllerProvider.notifier).clearReadingAnchor();
    _view.returnToTop();
  }

  @override
  void dispose() {
    _reconciler?.detachToastGate(_canShowCatalogToast);
    _reconcilerSub?.close();
    widget.returnToTopSignal?.removeListener(_returnToTop);
    _view.dispose();
    super.dispose();
  }

  Future<MRefreshOutcome?> _pullToSync() async {
    final result = await triggerManualSync(
      context: context,
      ref: ref,
      canPrompt: () =>
          mounted &&
          (widget.isActiveTab?.call() ?? true) &&
          (ModalRoute.of(context)?.isCurrent ?? false),
    );
    return switch (result) {
      ManualSyncCompleted(:final outcome) => switch (outcome.kind) {
        .changed => MRefreshOutcome(
          status: .success,
          message: _changedMessage(outcome.report),
        ),
        .upToDate => MRefreshOutcome(message: l10n.sync.pullUpToDate),
        .partial => MRefreshOutcome(
          status: .warning,
          message: l10n.sync.pullPartial,
        ),
        .stopped => MRefreshOutcome(message: l10n.sync.pullStopped),
        .failed => MRefreshOutcome(
          status: .error,
          message: outcome.error?.kind.isUnreachable == true
              ? l10n.sync.pullUnreachable
              : l10n.sync.pullFailed,
        ),
      },
      ManualSyncBusy() => MRefreshOutcome(message: l10n.sync.pullBusy),
      ManualSyncCancelled() => null,
      ManualSyncUnreachable() => MRefreshOutcome(
        status: .error,
        message: l10n.sync.pullUnreachable,
      ),
      ManualSyncFailed() => MRefreshOutcome(
        status: .error,
        message: l10n.sync.pullFailed,
      ),
    };
  }

  String _changedMessage(SyncReport? report) {
    final changes = report == null
        ? SyncCounts.zero
        : report.pushed + report.pulled;
    final count =
        changes.diaries +
        changes.categories +
        changes.tags +
        changes.places +
        changes.mediaFiles;
    return count == 0
        ? l10n.sync.pullSynced
        : l10n.sync.pullSyncedCount(count: count);
  }

  Widget _buildDiaryView(DiaryFilter filter) {
    final mode = ref.watch(kvValueProvider(MoodiaryKVs.homeViewMode));
    final ready = ref.watch(syncBackendReadyProvider);
    final onRefresh = switch (ready) {
      AsyncData(value: true, isLoading: false) => _pullToSync,
      _ => null,
    };
    final enabled = !ref.watch(syncOperationBusyProvider);
    final labels = MRefreshLabels(
      pull: context.l10n.sync.pullToSync,
      armed: context.l10n.sync.releaseToSync,
      loading: context.l10n.sync.statusRunning,
      complete: context.l10n.sync.pullUpToDate,
    );
    _view.activate(ViewModeType.getType(mode));
    return AnimatedSwitcher(
      duration: Durations.short3,
      child: switch (ViewModeType.getType(mode)) {
        .timeline => DiaryTimelineView(
          controller: _view,
          filter: filter,
          onRefresh: onRefresh,
          refreshEnabled: enabled,
          refreshLabels: labels,
        ),
        .feed => DiaryFeedView(
          controller: _view,
          filter: filter,
          onRefresh: onRefresh,
          refreshEnabled: enabled,
          refreshLabels: labels,
        ),
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final selecting = ref.watch(
      diarySelectionProvider.select((selection) => selection.isNotEmpty),
    );
    final filter = ref.watch(homeDiaryFilterProvider);
    ref.listen(
      homeDiaryFilterProvider,
      (_, _) => ref.read(diarySelectionProvider.notifier).clear(),
    );
    ref.listen(kvValueProvider(MoodiaryKVs.homeSortMode), (_, _) {
      ref.read(diarySelectionProvider.notifier).clear();
    });

    // Keep editor metadata warm while the home route remains mounted.
    ref.listen(orderedPlacesProvider, (_, _) {});
    ref.listen(tagsByIdProvider, (_, _) {});
    ref.listen(secretKvProvider(MoodiarySecureKVs.qweatherKey), (_, _) {});

    final body = _buildDiaryView(filter);
    return PopScope(
      canPop: !selecting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) ref.read(diarySelectionProvider.notifier).clear();
      },
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        appBar: selecting
            ? _SelectionAppBar(onDelete: _deleteSelected)
            : _normalAppBar(context, filter),
        body: Stack(
          fit: StackFit.expand,
          children: [
            body,
            if (!selecting)
              Positioned(
                bottom: MediaQuery.paddingOf(context).bottom + 12,
                left: 12,
                right: 12,
                child: Center(child: _ResumePill(controller: _view)),
              ),
          ],
        ),
      ),
    );
  }

  PreferredSizeWidget _normalAppBar(BuildContext context, DiaryFilter filter) {
    final viewModeType = ViewModeType.getType(
      ref.watch(kvValueProvider(MoodiaryKVs.homeViewMode)),
    );
    return AppBar(
      leadingWidth: 52,
      leading: _DrawerMenuButton(onPressed: widget.onOpenDrawer),
      titleSpacing: 0,
      title: _FilterTitle(filter: filter),
      actions: [
        IconButton(
          tooltip: context.l10n.diary.search,
          icon: const Icon(LucideIcons.search),
          onPressed: () => const DiarySearchRoute().push(context),
        ),
        const SyncStatusButton(),
        IconButton(
          tooltip: context.l10n.diary.pageViewModeButton,
          icon: Icon(switch (viewModeType) {
            .timeline => LucideIcons.gitCommitVertical,
            .feed => LucideIcons.layoutList,
          }),
          onPressed: () => ViewModeSheet.show(context),
        ),
      ],
    );
  }

  Future<void> _deleteSelected() async {
    final ids = ref.read(diarySelectionProvider);
    if (ids.isEmpty) return;
    final confirmed = await MAlert.confirm(
      context,
      title: l10n.app.homeDeleteTitle,
      message: l10n.app.homeDeleteMessage(count: ids.length),
      confirmLabel: l10n.common.delete,
      isDestructive: true,
    );
    if (!confirmed ||
        !mounted ||
        !identical(ref.read(diarySelectionProvider), ids)) {
      return;
    }
    final filter = ref.read(homeDiaryFilterProvider);
    final n = await ref
        .read(
          homeDiaryControllerProvider(
            categoryId: filter.categoryId,
            uncategorized: filter.uncategorized,
            tagName: filter.tagName,
          ).notifier,
        )
        .softDeleteByIds(ids);
    if (!mounted) return;
    if (identical(ref.read(diarySelectionProvider), ids)) {
      ref.read(diarySelectionProvider.notifier).clear();
    }
    if (n == 0) {
      toast.info(message: l10n.app.homeNothingToDelete);
    } else {
      toast.success(message: l10n.app.homeMovedToRecycle(count: n));
    }
  }
}

class _ResumePill extends ConsumerWidget {
  const _ResumePill({required this.controller});
  final HomeDiaryViewController controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = ref.watch(
      homeReadingStateControllerProvider.select(
        (state) => state.filterValidated ? state.pendingResumeAnchor : null,
      ),
    );
    final sort = DiarySort.getType(
      ref.watch(kvValueProvider(MoodiaryKVs.homeSortMode)),
    );
    final activePending = pending != null && pending.sort == sort
        ? pending
        : null;
    final still = MediaQuery.disableAnimationsOf(context);
    return ValueListenableBuilder(
      valueListenable: controller.resumeCandidate,
      builder: (context, candidate, _) {
        final anchor = activePending != null && candidate == activePending
            ? activePending
            : null;
        return AnimatedSwitcher(
          duration: still ? Duration.zero : Durations.short4,
          reverseDuration: still ? Duration.zero : Durations.short3,
          switchInCurve: Easing.standard,
          switchOutCurve: Easing.standard,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.45),
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
          ),
          child: anchor == null
              ? const SizedBox.shrink()
              : _GlassResumePill(
                  key: ValueKey(anchor.diaryId),
                  anchor: anchor,
                  controller: controller,
                ),
        );
      },
    );
  }
}

class _GlassResumePill extends ConsumerWidget {
  const _GlassResumePill({
    super.key,
    required this.anchor,
    required this.controller,
  });

  final HomeReadingAnchor anchor;
  final HomeDiaryViewController controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.theme.colors;
    final typo = context.theme.typography;
    final strings = context.l10n.diary;
    final date = TimeFormat.anchorDate(dbToTime(anchor.stampMicros));
    final reading = ref.read(homeReadingStateControllerProvider.notifier);

    return MGlassContainer(
      borderRadius: 20,
      child: Material(
        type: MaterialType.transparency,
        borderRadius: const BorderRadius.all(Radius.circular(20)),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 38),
          child: IntrinsicHeight(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Flexible(
                  child: MInkWell(
                    borderRadius: const BorderRadius.horizontal(
                      left: Radius.circular(20),
                    ),
                    onTap: () async {
                      if (ref
                              .read(homeReadingStateControllerProvider)
                              .pendingResumeAnchor !=
                          anchor) {
                        return;
                      }
                      final ok = await controller.jumpToResumeAnchor(anchor);
                      if (ok &&
                          context.mounted &&
                          ref
                                  .read(homeReadingStateControllerProvider)
                                  .pendingResumeAnchor ==
                              anchor) {
                        reading.consumeResumePrompt();
                      }
                    },
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 8, 12, 8),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            LucideIcons.history,
                            size: 15,
                            color: colors.primary,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              strings.resumeReadingPosition(date: date),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: typo.labelMedium.emphasized.onSurface
                                  .copyWith(
                                    fontFeatures: const [.tabularFigures()],
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                VerticalDivider(
                  width: 1,
                  thickness: 1,
                  indent: 10,
                  endIndent: 10,
                  color: colors.outlineVariant.withValues(alpha: 0.6),
                ),
                IconButton(
                  tooltip: strings.dismissResumePosition,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 36,
                    height: 38,
                  ),
                  style: const ButtonStyle(
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  iconSize: 15,
                  color: colors.onSurfaceVariant,
                  icon: const Icon(LucideIcons.x),
                  onPressed: () {
                    controller.cancelResumeJump();
                    reading.dismissResumePrompt();
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SelectionAppBar extends ConsumerWidget implements PreferredSizeWidget {
  static final _preferredSize = AppBar().preferredSize;

  final VoidCallback onDelete;

  const _SelectionAppBar({required this.onDelete});

  @override
  Size get preferredSize => _preferredSize;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(diarySelectionProvider.select((s) => s.length));
    return AppBar(
      leading: IconButton(
        tooltip: context.l10n.common.cancel,
        icon: const Icon(LucideIcons.x),
        onPressed: () => ref.read(diarySelectionProvider.notifier).clear(),
      ),
      title: Text(context.l10n.app.homeSelected(count: count)),
      actions: [
        IconButton(
          tooltip: context.l10n.common.delete,
          icon: const Icon(LucideIcons.trash2),
          onPressed: count == 0 ? null : onDelete,
        ),
      ],
    );
  }
}

class _DrawerMenuButton extends ConsumerWidget {
  final VoidCallback? onPressed;

  const _DrawerMenuButton({required this.onPressed});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasPending = ref.watch(
      syncPendingStateProvider.select((p) => p.newCategoryIds.isNotEmpty),
    );
    return IconButton(
      tooltip: context.l10n.diary.allCategories,
      onPressed: onPressed,
      icon: Badge(
        isLabelVisible: hasPending,
        smallSize: 7,
        child: const Icon(LucideIcons.menu),
      ),
    );
  }
}

class _FilterTitle extends ConsumerWidget {
  final DiaryFilter filter;

  const _FilterTitle({required this.filter});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = context.theme.colors;
    final (String label, Color? dot, int? count) = switch (filter) {
      _ when filter.isAll => (context.l10n.common.appName, null, null),
      DiaryFilter(tagName: final name?) => (
        name,
        null,
        ref
            .watch(tagCatalogProvider)
            .value
            ?.usage
            .where((tag) => tag.name == name)
            .firstOrNull
            ?.count,
      ),
      _ when filter.uncategorized => _uncategorizedTitle(context, ref),
      DiaryFilter(categoryId: final id?) => _categoryTitle(context, ref, id),
      _ => (context.l10n.common.appName, null, null),
    };

    return Row(
      mainAxisSize: .min,
      children: [
        if (filter.tagName != null) ...[
          Icon(LucideIcons.hash, size: 16, color: scheme.onSurfaceVariant),
          const SizedBox(width: 8),
        ] else if (dot != null) ...[
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(color: dot, shape: .circle),
          ),
          const SizedBox(width: 8),
        ] else if (filter.uncategorized) ...[
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(
              shape: .circle,
              border: .all(color: scheme.outline, width: 1.4),
            ),
          ),
          const SizedBox(width: 8),
        ],
        Flexible(child: Text(label, maxLines: 1, overflow: .ellipsis)),
        if (count != null) ...[
          const SizedBox(width: 8),
          Text(
            context.l10n.diary.searchResult(count: count),
            style: context.theme.typography.labelSmall.onSurfaceVariant,
          ),
        ],
      ],
    );
  }

  (String, Color?, int?) _uncategorizedTitle(
    BuildContext context,
    WidgetRef ref,
  ) {
    final counts = ref.watch(categoryDiaryCountsProvider).value;
    return (
      context.l10n.diary.categoryNoCategory,
      null,
      counts == null
          ? null
          : counts.total -
                counts.byCategory.values.fold<int>(0, (a, b) => a + b),
    );
  }

  (String, Color?, int?) _categoryTitle(
    BuildContext context,
    WidgetRef ref,
    String id,
  ) {
    final counts = ref.watch(categoryDiaryCountsProvider).value;
    final category = ref.watch(categoryByIdProvider(id));
    return (
      category?.categoryName ?? context.l10n.common.appName,
      category == null
          ? null
          : categoryColorOf(colorValue: category.color, id: category.id),
      counts?.byCategory[id],
    );
  }
}
