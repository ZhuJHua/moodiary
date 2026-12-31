import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:fast_image/fast_image.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/gestures.dart' show kDoubleTapSlop, kDoubleTapTimeout;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_native/moodiary_native.dart';
import 'package:moodiary_utils/moodiary_utils.dart';

import '../application/attachment_details.dart';
import '../application/media_controller.dart';
import '../application/media_metadata.dart';
import 'image_optimize_dialog.dart';
import 'media_layout.dart';

part 'desktop_media_actions.dart';
part 'desktop_media_grid.dart';
part 'desktop_media_inspector.dart';
part 'desktop_media_viewer.dart';

class DesktopMediaPage extends ConsumerStatefulWidget {
  const DesktopMediaPage({
    super.key,
    this.viewerBar,
    this.locked,
    this.launch = AttachmentLauncher.openPath,
    this.audioFactory = AudioPlaybackController.new,
    this.initialType = .image,
    this.initialDiaryId,
    this.initialFileName,
    this.hideDetails,
    required this.details,
    required this.gridSize,
    required this.onGridSize,
    required this.openDiary,
    this.pickFolder = FileDelivery.pickDirectory,
    this.saveFile = FileDelivery.save,
    required this.fullScreen,
    required this.setFullScreen,
  });
  final Widget Function(Widget child)? viewerBar;
  final MediaType initialType;
  final String? initialDiaryId, initialFileName;
  final VoidCallback? hideDetails;
  final ValueListenable<bool>? locked;
  final AudioPlaybackController Function(String) audioFactory;
  final bool details;
  final int gridSize;
  final ValueChanged<int> onGridSize;
  final ValueChanged<String> openDiary;
  final Future<String?> Function() pickFolder;
  final Future<bool> Function(
    File,
    String, {
    String? folder,
    required bool Function() canDeliver,
  })
  saveFile;
  final Future<bool> Function(
    String, {
    String? mime,
    required bool Function() canDeliver,
  })
  launch;
  final bool Function() fullScreen;
  final ValueChanged<bool> setFullScreen;

  @override
  ConsumerState<DesktopMediaPage> createState() => _MediaState();
}

typedef _Id = (String, String);

extension on MediaItem {
  _Id get id => (diaryId, fileName);
  String get label => name?.trim().isNotEmpty == true ? name!.trim() : fileName;
  String get extension => attachmentExtension(label, fileName).toUpperCase();
}

const _types = [
  MediaType.image,
  MediaType.video,
  MediaType.audio,
  MediaType.file,
];

extension on MediaType {
  bool get visual => this == .image || this == .video;
  String title(Translations l10n) => switch (this) {
    .image => l10n.media.images,
    .video => l10n.media.videos,
    .audio => l10n.common.audio,
    .file => l10n.media.files,
  };
  String count(Translations l10n, int n) => switch (this) {
    .image => l10n.media.imageCount(count: n),
    .video => l10n.media.videoCount(count: n),
    .audio => l10n.media.audioCount(count: n),
    .file => l10n.media.fileCount(count: n),
  };
}

class _MediaState extends ConsumerState<DesktopMediaPage>
    with WidgetsBindingObserver {
  late MediaType type = widget.initialType;
  final current = <MediaType, _Id>{};
  final checked = <_Id>{};
  final eligible = <_Id>{};
  final grid = GlobalKey<_GridState>();
  final focus = FocusNode();
  bool multi = false;
  bool checking = false;
  // A null day is the whole tab. Keeps the intent while pages still load.
  ({DateTime? day, bool clear})? pendingGroup;
  bool restoringSelection = false;
  bool moreAvailable = false;
  DateTime dayOf(MediaItem item) {
    final time = item.time.toLocal();
    return DateTime(time.year, time.month, time.day);
  }

  bool incomplete(DateTime? day) =>
      moreAvailable &&
      (day == null || items.isEmpty || !dayOf(items.last).isBefore(day));
  late bool resolving = widget.initialFileName != null;
  bool get locked => widget.locked?.value ?? false;

  void _lockChanged() {
    if (locked) {
      _lockGeneration++;
      pauseAudio();
    }
  }

  @override
  void didUpdateWidget(DesktopMediaPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.locked != widget.locked) {
      oldWidget.locked?.removeListener(_lockChanged);
      widget.locked?.addListener(_lockChanged);
      _lockChanged();
    }
  }

  int _lockGeneration = 0;

  // A request that crossed a lock remains invalid after unlock.
  bool Function() deliveryGuard() {
    final generation = _lockGeneration;
    return () => mounted && !locked && generation == _lockGeneration;
  }

  _Id? anchor;
  AudioPlaybackController? audio;
  int audioRequest = 0;
  bool opening = false;
  bool viewing = false;
  bool exporting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.locked?.addListener(_lockChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The desktop shell keeps a hidden section mounted with its tickers off.
    if (!TickerMode.valuesOf(context).enabled) pauseAudio();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == .paused || state == .hidden) pauseAudio();
  }

  @override
  void dispose() {
    widget.locked?.removeListener(_lockChanged);
    WidgetsBinding.instance.removeObserver(this);
    audio?.dispose();
    focus.dispose();
    super.dispose();
  }

  void replaceAudio(AudioPlaybackController next) =>
      setState(() => audio = next);

  void pauseAudio() {
    audioRequest++;
    unawaited(audio?.pause());
  }

  List<MediaItem> get items =>
      ref.read(mediaItemsProvider(type: type)).value?.items ?? const [];
  MediaItem? selected(List<MediaItem> list) => current[type] == null
      ? list.firstOrNull
      : list.where((i) => i.id == current[type]).firstOrNull;

  void viewed(MediaItem item) => setState(() => current[type] = item.id);

  void changeSelection(bool value) {
    setState(() {
      multi = value;
      pendingGroup = null;
      checked.clear();
      anchor = null;
    });
    focus.requestFocus();
  }

  void toggleGroup({DateTime? day}) {
    if (checking || pendingGroup != null) return;
    final local = items.where(
      (i) => eligible.contains(i.id) && (day == null || dayOf(i) == day),
    );
    final clear =
        multi &&
        !incomplete(day) &&
        local.isNotEmpty &&
        local.every((i) => checked.contains(i.id));
    setState(() {
      multi = true;
      pendingGroup = (day: day, clear: clear);
    });
    focus.requestFocus();
  }

  void _applyGroup(List<MediaItem> list, DateTime? day, {required bool clear}) {
    final ids = list
        .where(
          (i) => eligible.contains(i.id) && (day == null || dayOf(i) == day),
        )
        .map((i) => i.id);
    if (clear) {
      checked.removeAll(ids);
    } else {
      checked.addAll(ids);
    }
    pendingGroup = null;
  }

  void select(MediaItem item, {bool toggle = false, bool extend = false}) {
    final list = items;
    final start = anchor ?? selected(list)?.id;
    setState(() {
      current[type] = item.id;
      if (extend && start != null) {
        anchor = start;
        final a = list.indexWhere((i) => i.id == start);
        final b = list.indexWhere((i) => i.id == item.id);
        if (a >= 0 && b >= 0) {
          multi = true;
          checked
            ..clear()
            ..addAll(
              list
                  .getRange(math.min(a, b), math.max(a, b) + 1)
                  .map((i) => i.id),
            );
        }
      } else {
        anchor = item.id;
        if (toggle) {
          multi = true;
          if (!checked.add(item.id)) checked.remove(item.id);
        }
      }
    });
    focus.requestFocus();
  }

  void refresh() {
    ref.invalidate(localMediaProvider);
    ref.invalidate(audioDurationProvider);
    ref.invalidate(mediaSourceProvider);
    ref.invalidate(mediaItemsProvider(type: type));
  }

  KeyEventResult key(FocusNode node, KeyEvent event) {
    if (resolving || pendingGroup != null || restoringSelection) {
      return .ignored;
    }
    if (event is KeyUpEvent || !node.hasPrimaryFocus) return .ignored;
    final list = items;
    final item = selected(list);
    if (item == null) return .ignored;
    final keys = HardwareKeyboard.instance;
    if (keys.isMetaPressed || keys.isControlPressed || keys.isAltPressed) {
      return .ignored;
    }
    final k = event.logicalKey;
    final index = list.indexOf(item);
    final next = grid.currentState?.move(index, k);
    if (next != null) {
      select(list[next], extend: keys.isShiftPressed);
      grid.currentState?.reveal(next);
    } else if (k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.space) {
      if (event is KeyDownEvent) {
        if (multi) {
          if (eligible.contains(item.id)) select(item, toggle: true);
        } else if (k == LogicalKeyboardKey.enter || type != .file) {
          unawaited(openItem(item));
        }
      }
    } else {
      return .ignored;
    }
    return .handled;
  }

  @override
  Widget build(BuildContext context) {
    final provider = mediaItemsProvider(type: type);
    final async = ref.watch(provider);
    final page = async.value;
    final list = page?.items ?? const <MediaItem>[];
    final kind = type;
    final id = current[kind];
    final ready = page != null && !async.isLoading && !async.hasError;
    moreAvailable = page?.hasMore ?? false;
    if (id != null && selected(list) == null) resolving = true;
    if (resolving && ready) {
      final requested = id == null
          ? list
                .where(
                  (i) =>
                      i.fileName == widget.initialFileName &&
                      (widget.initialDiaryId == null ||
                          widget.initialDiaryId == i.diaryId),
                )
                .firstOrNull
          : selected(list);
      if (requested != null) {
        resolving = false;
        current[kind] = requested.id;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && type == kind) {
            grid.currentState?.reveal(list.indexOf(requested));
          }
        });
      }
    }
    final item = resolving ? null : selected(list);
    if (item != null) current[kind] = item.id;
    // A refresh may have temporarily removed all but the first page.
    restoringSelection = false;
    if (multi && checked.isNotEmpty) {
      final loaded = list.map((i) => i.id).toSet();
      if (ready && !moreAvailable) checked.retainAll(loaded);
      restoringSelection = !ready || !loaded.containsAll(checked);
    }
    final needsPage =
        restoringSelection ||
        resolving ||
        (pendingGroup != null && incomplete(pendingGroup!.day));
    if (needsPage &&
        ready &&
        page.hasMore &&
        !page.isLoadingMore &&
        page.loadMoreError == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            type == kind &&
            (resolving || restoringSelection || pendingGroup != null) &&
            identical(ref.read(provider).value, page)) {
          unawaited(ref.read(provider.notifier).loadMore());
        }
      });
    }
    checking = restoringSelection;
    if (multi) {
      eligible.clear();
      for (final entry in list) {
        final local = ref.watch(localMediaProvider(type, entry.fileName));
        if (local.isLoading) {
          checking = true;
        } else if (local.value != null) {
          eligible.add(entry.id);
        } else {
          checked.remove(entry.id);
        }
      }
    }
    if (pendingGroup case final group?) {
      if (!checking && ready && !needsPage) {
        _applyGroup(list, group.day, clear: group.clear);
      } else {
        checking = true;
      }
    }
    final platform = context.theme.platform;
    SingleActivator cmd(LogicalKeyboardKey key) =>
        MKeys.primary(key, platform: platform);
    return Actions(
      actions: {
        if (item != null) ...{
          SelectAllTextIntent: CallbackAction<SelectAllTextIntent>(
            onInvoke: (_) {
              toggleGroup();
              return null;
            },
          ),
          if (!multi && type == .image)
            CopySelectionTextIntent: CallbackAction<CopySelectionTextIntent>(
              onInvoke: (intent) {
                if (!intent.collapseSelection) unawaited(copy(item));
                return null;
              },
            ),
        },
      },
      child: CallbackShortcuts(
        bindings: {
          cmd(LogicalKeyboardKey.keyR): refresh,
          const SingleActivator(LogicalKeyboardKey.f5): refresh,
          if (multi)
            const SingleActivator(LogicalKeyboardKey.escape): () =>
                changeSelection(false),
          if (item != null) ...{
            cmd(LogicalKeyboardKey.keyA): () => toggleGroup(),
            cmd(LogicalKeyboardKey.keyE): () =>
                multi ? exportMany() : exportOne(item),
            if (!multi && !type.visual)
              const SingleActivator(LogicalKeyboardKey.f2): () => rename(item),
            if (!multi && type == .image)
              cmd(LogicalKeyboardKey.keyC): () => copy(item),
          },
        },
        child: Focus(
          focusNode: focus,
          autofocus: true,
          onKeyEvent: key,
          child: MDockedPane(
            width: 300,
            minWidth: 300,
            minContentWidth: 410,
            resizable: false,
            collapsed: !widget.details,
            onOverlayDismiss: widget.hideDetails,
            semanticLabel: context.l10n.common.details,
            pane: item == null || multi
                ? Center(
                    child: Text(
                      context.l10n.media.detailsHint,
                      style: context.theme.typography.bodyMedium.textMuted,
                    ),
                  )
                : _Inspector(
                    key: ValueKey((type, item.id)),
                    host: this,
                    type: type,
                    item: item,
                  ),
            child: Column(
              children: [
                toolbar(context, resolving ? const [] : list),
                Expanded(
                  child: resolving || restoringSelection || pendingGroup != null
                      ? _linkState(async, page)
                      : page == null
                      ? async.hasError
                            ? Center(
                                child: MEmptyState(
                                  icon: LucideIcons.circleAlert,
                                  title: context.l10n.common.loadFailed,
                                  description: context.l10n.media.loadError,
                                  action: MButton(
                                    label: context.l10n.common.retry,
                                    variant: .tonal,
                                    onPressed: refresh,
                                  ),
                                ),
                              )
                            : const Center(child: MSpinner())
                      : list.isEmpty
                      ? Center(
                          child: MEmptyState(
                            icon: switch (type) {
                              .image => LucideIcons.images,
                              .video => LucideIcons.film,
                              .audio => LucideIcons.music,
                              .file => LucideIcons.paperclip,
                            },
                            title: switch (type) {
                              .image => context.l10n.media.emptyImage,
                              .video => context.l10n.media.emptyVideo,
                              .audio => context.l10n.media.emptyAudio,
                              .file => context.l10n.media.emptyFile,
                            },
                            description: context.l10n.media.emptyHint,
                          ),
                        )
                      : Stack(
                          fit: .expand,
                          children: [
                            _Grid(
                              key: grid,
                              host: this,
                              type: type,
                              page: page,
                              selected: item!.id,
                            ),
                            if (multi)
                              Positioned(
                                left: 12,
                                right: 12,
                                bottom: 20,
                                child: Center(
                                  child: selectionBar(context, list),
                                ),
                              ),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _linkState(
    AsyncValue<PagedList<MediaItem>> async,
    PagedList<MediaItem>? page,
  ) {
    final failed = async.hasError || page?.loadMoreError != null;
    if (async.isLoading ||
        (!failed && (pendingGroup != null || page?.hasMore != false))) {
      return const Center(child: MSpinner());
    }
    return MEmptyState(
      icon: LucideIcons.circleAlert,
      title: failed
          ? context.l10n.media.loadError
          : context.l10n.media.linkMissing,
      action: Wrap(
        spacing: 8,
        children: [
          if (failed)
            MButton(label: context.l10n.common.retry, onPressed: refresh),
          MButton(
            variant: .neutral,
            label: context.l10n.common.media,
            onPressed: () => setState(() {
              if (resolving) current.remove(type);
              if (restoringSelection) checked.clear();
              resolving = false;
              pendingGroup = null;
            }),
          ),
        ],
      ),
    );
  }

  Widget toolbar(BuildContext context, List<MediaItem> list) {
    final typo = context.theme.typography;
    return SizedBox(
      height: DesktopPaneHeader.height,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: LayoutBuilder(
          builder: (context, box) {
            final narrow = box.maxWidth < 520;
            return Row(
              spacing: 8,
              children: [
                if (!narrow)
                  Expanded(
                    child: Row(
                      spacing: 8,
                      children: [
                        Text(
                          context.l10n.common.media,
                          style: typo.titleMedium.emphasized.text,
                        ),
                        if (list.isNotEmpty)
                          Flexible(
                            child: Text(
                              type.count(context.l10n, list.length),
                              maxLines: 1,
                              overflow: .ellipsis,
                              style: typo.bodySmall.textMuted,
                            ),
                          ),
                      ],
                    ),
                  ),
                Expanded(
                  flex: 2,
                  child: FittedBox(
                    fit: .scaleDown,
                    child: MSegmentedControl<MediaType>(
                      selected: type,
                      options: [
                        for (final kind in _types)
                          MSegmentOption(
                            value: kind,
                            label: kind.title(context.l10n),
                          ),
                      ],
                      onChanged: (kind) {
                        if (kind == type) return;
                        pauseAudio();
                        changeSelection(false);
                        setState(() {
                          resolving = false;
                          type = kind;
                        });
                      },
                    ),
                  ),
                ),
                Expanded(
                  child: Row(
                    mainAxisAlignment: .end,
                    children: [
                      Flexible(
                        child: MButton(
                          variant: multi ? .tonal : .plain,
                          label: multi
                              ? context.l10n.common.done
                              : context.l10n.media.select,
                          onPressed: list.isEmpty && !multi
                              ? null
                              : () => changeSelection(!multi),
                        ),
                      ),
                      Builder(
                        builder: (anchor) => MIconButton(
                          icon: const Icon(LucideIcons.ellipsis),
                          tooltip: context.l10n.common.more,
                          onPressed: () => showOptions(anchor),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget selectionBar(BuildContext context, List<MediaItem> list) {
    final chosen = list
        .where((i) => checked.contains(i.id) && eligible.contains(i.id))
        .toList();
    return MSurface.floating(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Wrap(
        crossAxisAlignment: .center,
        spacing: 8,
        children: [
          Consumer(
            builder: (context, ref, _) {
              var bytes = 0;
              for (final item in chosen) {
                bytes +=
                    ref
                        .watch(localMediaProvider(type, item.fileName))
                        .value
                        ?.bytes ??
                    0;
              }
              return Text(
                '${context.l10n.media.selected(items: type.count(context.l10n, chosen.length))} · ${_size(bytes)}',
                style:
                    context.theme.typography.bodyMedium.emphasized.text.tabular,
              );
            },
          ),
          MButton(
            variant: .plain,
            label:
                !moreAvailable &&
                    chosen.isNotEmpty &&
                    chosen.length == eligible.length
                ? context.l10n.media.clearAll
                : context.l10n.common.selectAll,
            onPressed: checking || (eligible.isEmpty && !moreAvailable)
                ? null
                : () => toggleGroup(),
          ),
          MButton(
            icon: const Icon(LucideIcons.download),
            label: context.l10n.media.downloadToFolder,
            onPressed: checking || chosen.isEmpty ? null : exportMany,
          ),
          MIconButton(
            icon: const Icon(LucideIcons.x),
            tooltip: context.l10n.common.cancel,
            onPressed: () => changeSelection(false),
          ),
        ],
      ),
    );
  }
}

String _size(int bytes) => attachmentSubtitle('', bytes, '');
