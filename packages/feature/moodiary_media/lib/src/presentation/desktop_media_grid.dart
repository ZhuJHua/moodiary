part of 'desktop_media_page.dart';

class _Grid extends StatefulWidget {
  const _Grid({
    super.key,
    required this.host,
    required this.type,
    required this.page,
    required this.selected,
  });
  final _MediaState host;
  final MediaType type;
  final PagedList<MediaItem> page;
  final _Id selected;
  @override
  State<_Grid> createState() => _GridState();
}

class _GridState extends State<_Grid> {
  final scroll = ScrollController();
  late MediaFlat flat;
  late List<int> starts;
  late List<int> rows;
  late GroupedGridLayout layout;
  int columns = 0;

  @override
  void initState() {
    super.initState();
    group();
  }

  @override
  void didUpdateWidget(_Grid old) {
    super.didUpdateWidget(old);
    if (old.page.items != widget.page.items) group();
    if (old.type != widget.type && scroll.hasClients) scroll.jumpTo(0);
  }

  void group() {
    flat = MediaFlat.of(widget.page.items);
    starts = [0];
    for (final group in flat.groups) {
      starts.add(starts.last + group.length);
    }
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  int? move(int index, LogicalKeyboardKey key) {
    if (key == LogicalKeyboardKey.arrowLeft) return math.max(0, index - 1);
    if (key == LogicalKeyboardKey.arrowRight) {
      return math.min(index + 1, widget.page.items.length - 1);
    }
    if (key != LogicalKeyboardKey.arrowUp &&
        key != LogicalKeyboardKey.arrowDown) {
      return null;
    }
    final row = rows.lastIndexWhere((start) => start <= index);
    final next = row + (key == LogicalKeyboardKey.arrowUp ? -1 : 1);
    if (next < 0 || next >= rows.length - 1) return index;
    return math.min(rows[next] + index - rows[row], rows[next + 1] - 1);
  }

  void reveal(int index) {
    if (!scroll.hasClients || index < 0 || index >= widget.page.items.length) {
      return;
    }
    final group = starts.lastIndexWhere((start) => start <= index);
    final g = layout.getGeometryForChildIndex(index + group + 1);
    final offset = scroll.offset;
    final bottom =
        g.scrollOffset + g.mainAxisExtent + (widget.host.multi ? 96 : 12);
    final target = g.scrollOffset < offset
        ? g.scrollOffset - 48
        : math.max(offset, bottom - scroll.position.viewportDimension);
    scroll.jumpTo(target.clamp(0.0, scroll.position.maxScrollExtent));
  }

  @override
  Widget build(BuildContext context) {
    final host = widget.host;
    final page = widget.page;
    final type = widget.type;
    final visual = type.visual;
    final spacing = visual ? 6.0 : 2.0;
    Future<bool> more() =>
        host.ref.read(mediaItemsProvider(type: type).notifier).loadMore();
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth - 32;
        final target = (type == .video
            ? [200, 260, 340]
            : [120, 160, 210])[host.widget.gridSize.clamp(0, 2)];
        columns = visual
            ? math.max(1, (width + spacing) ~/ (target + spacing))
            : 1;
        final height = type == .video
            ? ((width + spacing) / columns - spacing) * 9 / 16
            : visual
            ? null
            : 52.0;
        rows = [
          for (var i = 0; i < starts.length - 1; i++)
            for (var j = starts[i]; j < starts[i + 1]; j += columns) j,
          page.items.length,
        ];
        final delegate = GroupedGridDelegate(
          entries: flat.entries,
          columns: columns,
          spacing: spacing,
          headerExtent: 48,
          tileMainExtent: height,
        );
        layout = delegate.layoutForWidth(width);
        final footer = page.isLoadingMore || page.loadMoreError != null;
        return MRefresh(
          paginationKey: type,
          onLoadMore: page.hasMore && !footer ? more : null,
          child: CustomScrollView(
            controller: scroll,
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverGrid(
                  gridDelegate: delegate,
                  delegate: SliverChildBuilderDelegate(
                    (context, i) {
                      final entry = flat.entries[i];
                      if (entry is MediaHeader) {
                        return header(context, entry.group);
                      }
                      final cell = entry as MediaCell;
                      final item = page.items[starts[cell.group] + cell.index];
                      return _Tile(
                        key: flat.keys[i],
                        width: width,
                        host: host,
                        type: type,
                        item: item,
                        active: host.multi
                            ? host.eligible.contains(item.id) &&
                                  host.checked.contains(item.id)
                            : item.id == widget.selected,
                      );
                    },
                    childCount: flat.entries.length,
                    findChildIndexCallback: flat.indexOfKey,
                  ),
                ),
              ),
              if (footer)
                SliverToBoxAdapter(
                  child: PaginationFooter(
                    onRetry: page.loadMoreError == null ? null : more,
                  ),
                ),
              SliverToBoxAdapter(
                child: SizedBox(height: host.multi ? 110 : 24),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget header(BuildContext context, int group) {
    final host = widget.host;
    final l10n = context.l10n;
    final typo = context.theme.typography;
    final day = widget.page.items.sublist(starts[group], starts[group + 1]);
    final partial = host.incomplete(flat.dates[group]);
    final selectable = day.where((i) => host.eligible.contains(i.id));
    final n = selectable.where((i) => host.checked.contains(i.id)).length;
    final count = widget.type.count(l10n, day.length);
    return Row(
      spacing: 10,
      children: [
        Expanded(
          child: Text(
            formatDesktopFullDateWeekday(context, flat.dates[group]),
            style: typo.bodyMedium.emphasized.text,
            maxLines: 1,
            overflow: .ellipsis,
          ),
        ),
        Text(
          host.multi && n > 0
              ? l10n.media.selected(items: '$n / $count')
              : count,
          style: typo.bodySmall.textMuted.tabular,
        ),
        if (host.multi) ...[
          MButton(
            size: .sm,
            variant: .link,
            label: !partial && n > 0 && n == selectable.length
                ? l10n.media.clearDay
                : l10n.media.selectDay,
            onPressed: host.checking || (selectable.isEmpty && !partial)
                ? null
                : () => host.toggleGroup(day: flat.dates[group]),
          ),
        ],
      ],
    );
  }
}

class _Tile extends ConsumerStatefulWidget {
  const _Tile({
    super.key,
    required this.host,
    required this.item,
    required this.type,
    required this.active,
    required this.width,
  });
  final _MediaState host;
  final MediaItem item;
  final MediaType type;
  final bool active;
  final double width;
  @override
  ConsumerState<_Tile> createState() => _TileState();
}

class _TileState extends ConsumerState<_Tile> {
  bool hover = false;
  Duration? lastTap;
  Duration down = Duration.zero;
  Offset position = Offset.zero;
  Offset lastPosition = Offset.zero;

  @override
  Widget build(BuildContext context) {
    final host = widget.host;
    final item = widget.item;
    final type = widget.type;
    final local = ref.watch(localMediaProvider(type, item.fileName));
    final ready = local.value != null;
    final colors = context.theme.colors;
    final radius = BorderRadius.circular(context.theme.containerRadius(.group));
    final active = widget.active;
    final cursor = host.multi && host.current[type] == item.id;
    final fill = active
        ? (host.multi ? colors.fillHover : colors.selected)
        : cursor
        ? colors.fillTint
        : MColors.transparent;
    void click() {
      final kb = HardwareKeyboard.instance;
      final modified =
          host.multi ||
          kb.isMetaPressed ||
          kb.isControlPressed ||
          kb.isShiftPressed;
      if (modified && !ready) return;
      final previous = lastTap;
      final doubleClick =
          !modified &&
          previous != null &&
          down - previous < kDoubleTapTimeout &&
          (position - lastPosition).distance < kDoubleTapSlop;
      lastTap = modified || doubleClick ? null : down;
      lastPosition = position;
      host.select(
        item,
        toggle: host.multi || kb.isMetaPressed || kb.isControlPressed,
        extend: kb.isShiftPressed,
      );
      if (doubleClick) unawaited(host.openItem(item));
    }

    return MouseRegion(
      onEnter: (_) => setState(() => hover = true),
      onExit: (_) => setState(() => hover = false),
      child: Semantics(
        selected: active,
        label: type.visual ? item.label : null,
        child: MTooltip(
          message: host.multi && !ready ? context.l10n.media.waitingHint : '',
          child: Listener(
            onPointerDown: (e) {
              down = e.timeStamp;
              position = e.position;
            },
            child: MInkWell(
              borderRadius: radius,
              canRequestFocus: false,
              onTap: click,
              onSecondaryTapAt: (position) {
                if (!host.multi) host.select(item);
                unawaited(
                  MMenu.showAt<void>(
                    context,
                    position,
                    entries: host.menu(item, ready: ready),
                  ),
                );
              },
              backgroundColor: fill,
              hoverColor: active ? fill : colors.fill,
              pressedColor: colors.fillHover,
              child: type.visual
                  ? DecoratedBox(
                      position: DecorationPosition.foreground,
                      decoration: MuiShape.decoration(
                        borderRadius: radius,
                        side: active
                            ? BorderSide(color: colors.accent, width: 2)
                            : cursor
                            ? BorderSide(color: colors.focus)
                            : BorderSide.none,
                      ),
                      child: Stack(
                        fit: .expand,
                        children: [
                          _Thumbnail(item: item, type: type),
                          if (hover || host.multi)
                            Positioned(
                              left: 4,
                              top: 4,
                              child: MInkWell(
                                onTap: ready
                                    ? () => host.select(item, toggle: true)
                                    : null,
                                child: Padding(
                                  padding: const EdgeInsets.all(5),
                                  child: MSelectMark(
                                    selected: host.multi && active,
                                    onMedia: true,
                                    enabled: ready,
                                    size: 20,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    )
                  : row(context, local),
            ),
          ),
        ),
      ),
    );
  }

  Widget row(BuildContext context, AsyncValue<LocalMedia?> local) {
    final item = widget.item;
    final host = widget.host;
    final l10n = context.l10n;
    final typo = context.theme.typography;
    final isAudio = widget.type == .audio;
    final source = ref.watch(mediaSourceProvider(item.diaryId)).value;
    final info = local.value;
    final waiting = info == null && !local.isLoading;
    final duration = isAudio && info != null
        ? ref.watch(audioDurationProvider(item.fileName)).value
        : null;
    final audio = host.audio;
    Widget content(AudioProgress p) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Row(
        spacing: 10,
        children: [
          if (host.multi)
            MSelectMark(selected: widget.active, enabled: info != null),
          if (isAudio)
            MIconButton(
              shape: .circle,
              diameter: 32,
              tone: p.playing ? .filled : .tonal,
              tooltip: p.playing ? l10n.ui.pause : l10n.ui.play,
              icon: Icon(
                p.playing ? LucideIcons.pause : LucideIcons.play,
                size: 15,
              ),
              onPressed: info == null || host.multi
                  ? null
                  : () {
                      host.select(item);
                      unawaited(host.playAudio(item));
                    },
            )
          else
            FileTypeIcon(
              item.extension,
              size: 32,
              color: context.theme.colors.textMuted,
            ),
          Expanded(
            flex: 3,
            child: Text(
              item.label,
              maxLines: 1,
              overflow: .ellipsis,
              style: typo.bodyMedium.text,
            ),
          ),
          SizedBox(
            width: math.min(200, widget.width * .32),
            child: Align(
              alignment: Alignment.centerLeft,
              child: MInkWell(
                onTap: host.multi
                    ? null
                    : () => host.widget.openDiary(item.diaryId),
                child: Row(
                  spacing: 6,
                  children: [
                    Icon(
                      LucideIcons.bookOpen,
                      size: 14,
                      color: context.theme.colors.textMuted,
                    ),
                    Expanded(
                      child: Text(
                        _sourceTitle(context, source),
                        maxLines: 1,
                        overflow: .ellipsis,
                        style: typo.bodySmall.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(
            width: 96,
            child: Align(
              alignment: Alignment.centerRight,
              child: !isAudio && hover && info != null && !host.multi
                  ? Row(
                      mainAxisSize: .min,
                      children: [
                        MIconButton(
                          icon: const Icon(LucideIcons.externalLink),
                          tooltip: l10n.media.openWith,
                          onPressed: () => host.openWith(item),
                        ),
                        MIconButton(
                          icon: const Icon(LucideIcons.download),
                          tooltip: l10n.media.download,
                          onPressed: () => host.exportOne(item),
                        ),
                      ],
                    )
                  : Text(
                      waiting
                          ? l10n.media.waitingSync
                          : info == null
                          ? ''
                          : !isAudio
                          ? _size(info.bytes)
                          : p.duration > Duration.zero
                          ? TimeFormat.mediaPosition(p.position, p.duration)
                          : duration != null
                          ? TimeFormat.mediaDuration(duration)
                          : _size(info.bytes),
                      style: typo.bodySmall.textMuted.tabular,
                    ),
            ),
          ),
        ],
      ),
    );
    if (isAudio && audio != null && audio.path == info?.file.path) {
      return ValueListenableBuilder(
        valueListenable: audio.progress,
        builder: (_, p, _) => content(p),
      );
    }
    return Opacity(
      opacity: waiting ? context.theme.states.disabledOpacity : 1,
      child: content(AudioProgress.zero),
    );
  }
}

class _Thumbnail extends ConsumerWidget {
  const _Thumbnail({
    required this.item,
    required this.type,
    this.small = false,
  });
  final MediaItem item;
  final MediaType type;
  final bool small;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.theme.colors;
    final local = ref.watch(localMediaProvider(type, item.fileName));
    final video = type == .video;
    final duration = video && !small
        ? ref.watch(visualInfoProvider(type, item.fileName)).value?.duration
        : null;
    return ColoredBox(
      color: colors.fillSubtle,
      child: local.value == null
          ? Center(
              child: local.isLoading
                  ? const SizedBox.shrink()
                  : Icon(
                      LucideIcons.cloud,
                      color: colors.textMuted,
                      semanticLabel: context.l10n.media.waitingSync,
                    ),
            )
          : Stack(
              fit: .expand,
              children: [
                Image(
                  image: video
                      ? FastImage(
                          AppFiles.getRealPath('thumbnail', item.fileName),
                          decodeWidth: FastImageTier.s.width,
                        )
                      : FastImage(local.requireValue!.file.path, tier: .s),
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => video
                      ? const SizedBox.shrink()
                      : Center(
                          child: Icon(
                            LucideIcons.imageOff,
                            color: colors.textMuted,
                          ),
                        ),
                ),
                if (video && !small) ...[
                  Center(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: colors.scrim.withValues(alpha: .48),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Icon(
                          LucideIcons.play,
                          size: 20,
                          color: colors.onMedia,
                        ),
                      ),
                    ),
                  ),
                  if (duration != null && duration > Duration.zero)
                    Positioned(
                      right: 8,
                      bottom: 8,
                      child: DecoratedBox(
                        decoration: ShapeDecoration(
                          shape: const StadiumBorder(),
                          color: colors.scrim.withValues(alpha: .65),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          child: Text(
                            TimeFormat.mediaDuration(duration),
                            style: context.theme.typography.labelMedium
                                .withColor(colors.onMedia)
                                .tabular,
                          ),
                        ),
                      ),
                    ),
                ],
              ],
            ),
    );
  }
}
