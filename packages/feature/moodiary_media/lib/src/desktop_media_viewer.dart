part of 'desktop_media_page.dart';

class _Viewer extends ConsumerStatefulWidget {
  const _Viewer({
    required this.host,
    required this.type,
    required this.initial,
  });
  final _MediaState host;
  final MediaType type;
  final MediaItem initial;
  @override
  ConsumerState<_Viewer> createState() => _ViewerState();
}

class _ViewerState extends ConsumerState<_Viewer> {
  late MediaItem item = widget.initial;
  bool get video => widget.type == .video;
  late bool details = !video;
  final transform = TransformationController();
  final strip = ScrollController();
  final stage = GlobalKey();
  final movie = GlobalKey<_MovieState>();
  DesktopMediaPage get host => widget.host.widget;
  bool enteredFullScreen = false;
  double get scale => transform.value.getMaxScaleOnAxis();
  MVideoPlaybackController? get player => movie.currentState?.player;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) centerStrip();
    });
  }

  @override
  void dispose() {
    if (enteredFullScreen && widget.host.mounted) host.setFullScreen(false);
    transform.dispose();
    strip.dispose();
    super.dispose();
  }

  void centerStrip() {
    final provider = mediaItemsProvider(type: widget.type);
    final page = ref.read(provider).value;
    if (page == null) return;
    final index = page.items.indexWhere((m) => m.id == item.id);
    if (index >= page.items.length - 4 && page.hasMore && !page.isLoadingMore) {
      unawaited(ref.read(provider.notifier).loadMore());
    }
    if (!strip.hasClients) return;
    final target = (index + .5) * 64 - strip.position.viewportDimension / 2;
    strip.jumpTo(target.clamp(0.0, strip.position.maxScrollExtent));
  }

  void choose(MediaItem next) {
    if (next.id == item.id) return;
    setState(() => item = next);
    widget.host.viewed(next);
    transform.value = Matrix4.identity();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) centerStrip();
    });
  }

  void zoom(double factor) {
    final center = stage.currentContext?.size?.center(Offset.zero);
    if (center == null) return;
    final ratio = (scale * factor).clamp(1.0, 12.0) / scale;
    transform.value = scale * ratio <= 1
        ? Matrix4.identity()
        : (Matrix4.identity()
            ..translateByDouble(center.dx, center.dy, 0, 1)
            ..scaleByDouble(ratio, ratio, 1, 1)
            ..translateByDouble(-center.dx, -center.dy, 0, 1)
            ..multiply(transform.value));
  }

  void fullscreen() {
    final next = !host.fullScreen();
    host.setFullScreen(next);
    setState(() => enteredFullScreen = next);
  }

  void close() {
    if (enteredFullScreen && host.fullScreen()) {
      fullscreen();
      return;
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final dark = buildMuiTheme(
      brightness: .dark,
      density: theme.density,
      platform: theme.platform,
      font: theme.font,
      radii: theme.radii,
      motion: theme.motion,
      contrastLevel: MediaQuery.highContrastOf(context) ? 1 : 0,
    );
    return MuiTheme(
      data: dark,
      child: Builder(builder: body),
    );
  }

  Widget body(BuildContext context) {
    final theme = context.theme;
    final t = context.l10n;
    final page = ref.watch(mediaItemsProvider(type: widget.type)).value;
    final list = page?.items ?? [item];
    final index = list.indexWhere((i) => i.id == item.id);
    final file = ref.watch(localMediaProvider(widget.type, item.fileName));
    final source = ref.watch(mediaSourceProvider(item.diaryId)).value;
    void previous() {
      if (index > 0) choose(list[index - 1]);
    }

    void next() {
      if (index + 1 < list.length) choose(list[index + 1]);
    }

    void diary() => Navigator.of(context).pop(item.diaryId);
    void toggle() => setState(() => details = !details);
    void fit() => transform.value = Matrix4.identity();
    SingleActivator cmd(LogicalKeyboardKey key) {
      final shortcut = MKeys.primary(key, platform: theme.platform);
      if (key == LogicalKeyboardKey.arrowLeft ||
          key == LogicalKeyboardKey.arrowRight) {
        return shortcut;
      }
      return SingleActivator(
        key,
        meta: shortcut.meta,
        control: shortcut.control,
        includeRepeats: false,
      );
    }

    final keys = <ShortcutActivator, VoidCallback>{
      const SingleActivator(LogicalKeyboardKey.escape, includeRepeats: false):
          close,
      const SingleActivator(LogicalKeyboardKey.keyO, includeRepeats: false):
          diary,
      const SingleActivator(LogicalKeyboardKey.keyI, includeRepeats: false):
          toggle,
      cmd(LogicalKeyboardKey.keyE): () => widget.host.exportOne(item),
      if (video) ...{
        const SingleActivator(
          LogicalKeyboardKey.space,
          includeRepeats: false,
        ): () =>
            player?.togglePlay(),
        const SingleActivator(
          LogicalKeyboardKey.keyK,
          includeRepeats: false,
        ): () =>
            player?.togglePlay(),
        const SingleActivator(LogicalKeyboardKey.keyF, includeRepeats: false):
            fullscreen,
        const SingleActivator(
          LogicalKeyboardKey.keyM,
          includeRepeats: false,
        ): () =>
            movie.currentState?.mute(),
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
            player?.skip(const Duration(seconds: -5)),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
            player?.skip(const Duration(seconds: 5)),
        const SingleActivator(LogicalKeyboardKey.keyJ): () =>
            player?.skip(const Duration(seconds: -10)),
        const SingleActivator(LogicalKeyboardKey.keyL): () =>
            player?.skip(const Duration(seconds: 10)),
        const SingleActivator(
          LogicalKeyboardKey.home,
          includeRepeats: false,
        ): () =>
            player?.seekTo(Duration.zero),
        const SingleActivator(
          LogicalKeyboardKey.end,
          includeRepeats: false,
        ): () =>
            player?.seekTo(player!.progress.value.duration),
        const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
            movie.currentState?.volume(.1),
        const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
            movie.currentState?.volume(-.1),
        const SingleActivator(LogicalKeyboardKey.bracketLeft): () =>
            movie.currentState?.speed(-1),
        const SingleActivator(LogicalKeyboardKey.bracketRight): () =>
            movie.currentState?.speed(1),
        cmd(LogicalKeyboardKey.arrowLeft): previous,
        cmd(LogicalKeyboardKey.arrowRight): next,
        const SingleActivator(LogicalKeyboardKey.arrowLeft, alt: true):
            previous,
        const SingleActivator(LogicalKeyboardKey.arrowRight, alt: true): next,
      } else ...{
        cmd(LogicalKeyboardKey.keyC): () => widget.host.copy(item),
        const SingleActivator(LogicalKeyboardKey.space, includeRepeats: false):
            close,
        const SingleActivator(LogicalKeyboardKey.arrowLeft): previous,
        const SingleActivator(LogicalKeyboardKey.arrowRight): next,
        const SingleActivator(LogicalKeyboardKey.equal): () => zoom(1.25),
        const SingleActivator(LogicalKeyboardKey.equal, shift: true): () =>
            zoom(1.25),
        const SingleActivator(LogicalKeyboardKey.minus): () => zoom(.8),
        const SingleActivator(LogicalKeyboardKey.digit0, includeRepeats: false):
            fit,
      },
    };
    final bar = LayoutBuilder(
      builder: (context, box) {
        final compact = box.maxWidth < 830;
        Widget action(String label, IconData icon, VoidCallback? run) => compact
            ? MIconButton(tooltip: label, icon: Icon(icon), onPressed: run)
            : MButton(
                variant: video ? .tonal : .plain,
                label: label,
                icon: Icon(icon, size: 16),
                onPressed: run,
              );
        return Row(
          spacing: 6,
          children: [
            MIconButton(
              icon: const Icon(LucideIcons.x),
              tooltip: t.common.close,
              tone: video ? .tonal : .plain,
              onPressed: close,
            ),
            if (!compact && video) ...[
              Flexible(
                child: Text(
                  _sourceTitle(context, source),
                  style: theme.typography.bodyMedium.emphasized.text,
                  maxLines: 1,
                  overflow: .ellipsis,
                ),
              ),
              Text(
                TimeFormat.longDateTime(item.time),
                style: theme.typography.bodySmall.textMuted,
              ),
            ],
            if (!compact && !video)
              Expanded(
                child: Column(
                  mainAxisAlignment: .center,
                  crossAxisAlignment: .start,
                  children: [
                    Text(
                      _sourceTitle(context, source),
                      style: theme.typography.bodyMedium.emphasized.text,
                      maxLines: 1,
                      overflow: .ellipsis,
                    ),
                    Text(
                      TimeFormat.longDateTime(item.time),
                      style: theme.typography.bodySmall.textMuted,
                      maxLines: 1,
                      overflow: .ellipsis,
                    ),
                  ],
                ),
              ),
            if (index >= 0)
              Text(
                '${index + 1} / ${list.length}',
                style: theme.typography.bodySmall.textMuted.tabular,
              ),
            if (!video) ...[
              MIconButton(
                tooltip: t.media.zoomOut,
                icon: const Icon(LucideIcons.minus),
                onPressed: () => zoom(.8),
              ),
              ListenableBuilder(
                listenable: transform,
                builder: (_, _) => Text(
                  '${(scale * 100).round()}%',
                  style: theme.typography.bodySmall.text.tabular,
                ),
              ),
              MIconButton(
                tooltip: t.media.zoomIn,
                icon: const Icon(LucideIcons.plus),
                onPressed: () => zoom(1.25),
              ),
              action(t.media.fit, LucideIcons.minimize, fit),
            ],
            const Spacer(),
            action(t.diary.graphOpenDiary, LucideIcons.bookOpen, diary),
            if (video)
              action(
                t.media.openWith,
                LucideIcons.externalLink,
                file.value == null ? null : () => widget.host.openWith(item),
              ),
            action(
              t.media.exportOne,
              LucideIcons.download,
              file.value == null ? null : () => widget.host.exportOne(item),
            ),
            MIconButton(
              icon: Icon(video ? LucideIcons.info : LucideIcons.panelRight),
              tooltip: t.desktop.detailsTitle,
              tone: details
                  ? .selected
                  : video
                  ? .tonal
                  : .plain,
              onPressed: toggle,
            ),
          ],
        );
      },
    );
    final content = Column(
      children: [
        Expanded(
          child: Row(
            children: [
              MIconButton(
                tooltip: t.media.previous,
                shape: .circle,
                tone: video ? .tonal : .plain,
                icon: const Icon(LucideIcons.chevronLeft),
                onPressed: index > 0 ? previous : null,
              ),
              Expanded(
                child: file.value == null
                    ? (file.isLoading
                          ? const Center(child: MSpinner())
                          : Center(
                              child: MEmptyState(
                                icon: LucideIcons.cloud,
                                title: t.media.waitingSync,
                                action: MButton(
                                  label: t.media.checkAgain,
                                  onPressed: () => widget.host.recheck(item),
                                ),
                              ),
                            ))
                    : video
                    ? _Movie(
                        key: movie,
                        locked: host.locked,
                        deliveryGuard: widget.host.deliveryGuard,
                        path: file.value!.file.path,
                        fullscreen: fullscreen,
                        expanded: enteredFullScreen,
                      )
                    : GestureDetector(
                        onDoubleTap: () => scale > 1 ? fit() : zoom(2),
                        child: InteractiveViewer(
                          key: stage,
                          transformationController: transform,
                          maxScale: 12,
                          trackpadScrollCausesScale: true,
                          child: SizedBox.expand(
                            child: Image(
                              image: FastImage(file.value!.file.path),
                              fit: BoxFit.contain,
                              errorBuilder: (_, _, _) => Center(
                                child: MEmptyState(
                                  icon: LucideIcons.imageOff,
                                  title: t.common.loadFailed,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
              ),
              MIconButton(
                tooltip: t.media.next,
                shape: .circle,
                tone: video ? .tonal : .plain,
                icon: const Icon(LucideIcons.chevronRight),
                onPressed: index + 1 < list.length ? next : null,
              ),
            ],
          ),
        ),
        if (!video)
          SizedBox(
            height: 88,
            child: Center(
              child: ListView.builder(
                shrinkWrap: true,
                controller: strip,
                scrollDirection: Axis.horizontal,
                itemExtent: 64,
                itemCount: list.length,
                itemBuilder: (context, i) {
                  final r = BorderRadius.circular(
                    theme.containerRadius(.group),
                  );
                  return Center(
                    child: SizedBox.square(
                      dimension: 58,
                      child: MInkWell(
                        onTap: () => choose(list[i]),
                        borderRadius: r,
                        child: DecoratedBox(
                          position: DecorationPosition.foreground,
                          decoration: MuiShape.decoration(
                            borderRadius: r,
                            side: i == index
                                ? BorderSide(color: theme.colors.text, width: 2)
                                : BorderSide.none,
                          ),
                          child: _Thumbnail(
                            item: list[i],
                            type: widget.type,
                            small: true,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
      ],
    );
    return Actions(
      actions: {
        if (!video)
          CopySelectionTextIntent: CallbackAction<CopySelectionTextIntent>(
            onInvoke: (intent) {
              if (!intent.collapseSelection) unawaited(widget.host.copy(item));
              return null;
            },
          ),
      },
      child: CallbackShortcuts(
        bindings: keys,
        child: Focus(
          autofocus: true,
          child: ColoredBox(
            color: theme.colors.background,
            child: DefaultTextStyle(
              style: theme.typography.bodyMedium.text,
              child: IconTheme(
                data: IconThemeData(color: theme.colors.text),
                child: Column(
                  children: [
                    host.viewerBar?.call(bar) ??
                        SizedBox(height: 56, child: bar),
                    Expanded(
                      child: MDockedPane(
                        width: 288,
                        minWidth: 288,
                        resizable: false,
                        minContentWidth: 340,
                        collapsed: !details,
                        pane: _Inspector(
                          host: widget.host,
                          type: widget.type,
                          item: item,
                          viewer: true,
                        ),
                        child: content,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Movie extends ConsumerStatefulWidget {
  const _Movie({
    super.key,
    required this.locked,
    required this.deliveryGuard,
    required this.path,
    required this.fullscreen,
    required this.expanded,
  });
  final ValueListenable<bool>? locked;
  final bool Function() Function() deliveryGuard;
  final String path;
  final VoidCallback fullscreen;
  final bool expanded;
  @override
  ConsumerState<_Movie> createState() => _MovieState();
}

class _MovieState extends ConsumerState<_Movie> with WidgetsBindingObserver {
  late MVideoPlaybackController player;
  static const rates = [.5, .75, 1.0, 1.25, 1.5, 2.0];
  double lastVolume = 1;
  bool Function()? _tapGuard;

  void _surfaceTap() {
    final allowed = _tapGuard ?? widget.deliveryGuard();
    _tapGuard = null;
    if (allowed()) unawaited(player.togglePlay());
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.locked?.addListener(_lockChanged);
    start();
  }

  void _lockChanged() {
    if (widget.locked?.value ?? false) unawaited(player.pause());
  }

  void start() {
    player = MVideoPlaybackController(
      source: VideoSource.file(widget.path),
      portFactory: ref.read(videoPlayerPortFactoryProvider),
    );
    unawaited(player.initialize());
    _lockChanged();
  }

  @override
  void didUpdateWidget(_Movie old) {
    super.didUpdateWidget(old);
    if (widget.locked != old.locked) {
      old.locked?.removeListener(_lockChanged);
      widget.locked?.addListener(_lockChanged);
      _lockChanged();
    }
    if (widget.path != old.path) {
      player.dispose();
      start();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == .hidden || state == .paused) unawaited(player.pause());
  }

  @override
  void dispose() {
    widget.locked?.removeListener(_lockChanged);
    WidgetsBinding.instance.removeObserver(this);
    player.dispose();
    super.dispose();
  }

  void mute() {
    final v = player.settings.value.volume;
    if (v > 0) lastVolume = v;
    unawaited(player.setVolume(v == 0 ? lastVolume : 0));
  }

  void volume(double delta) => unawaited(
    player.setVolume((player.settings.value.volume + delta).clamp(0, 1)),
  );
  void speed(int delta) => unawaited(
    player.setSpeed(
      rates[(rates.indexOf(player.settings.value.speed) + delta).clamp(
        0,
        rates.length - 1,
      )],
    ),
  );
  String rate(double n) => '${n == n.round() ? n.round() : n}×';

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final surface = ref.watch(videoSurfaceBuilderProvider);
    return ListenableBuilder(
      listenable: Listenable.merge([
        player.state,
        player.settings,
        player.geometry,
      ]),
      builder: (context, _) {
        final state = player.state.value;
        final settings = player.settings.value;
        final port = player.port;
        if (state is VideoError) {
          return Center(
            child: MEmptyState(
              icon: LucideIcons.circleAlert,
              title: t.ui.videoPlayerLoadFailed,
              action: state.canRetry
                  ? MButton(label: t.common.retry, onPressed: player.retry)
                  : null,
            ),
          );
        }
        if (port == null || !state.isInitialized) {
          return const Center(child: MSpinner());
        }
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1088),
            child: Column(
              children: [
                Expanded(
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: port.snapshot.displayAspect ?? 16 / 9,
                      // The double-tap recognizer can defer onTap beyond a lock
                      // and unlock. Capture the gate at the actual pointer event.
                      child: Listener(
                        onPointerDown: (_) =>
                            _tapGuard = widget.deliveryGuard(),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: _surfaceTap,
                          onDoubleTap: widget.fullscreen,
                          child: Stack(
                            fit: .expand,
                            children: [
                              MClip(
                                borderRadius: BorderRadius.circular(
                                  MuiRadius.forHeight(32),
                                ),
                                child: surface(port),
                              ),
                              if (state.isBusy) const Center(child: MSpinner()),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                _Scrubber(player: player),
                LayoutBuilder(
                  builder: (context, box) => FittedBox(
                    fit: BoxFit.scaleDown,
                    child: SizedBox(
                      width: math.max(560, box.maxWidth),
                      child: Row(
                        mainAxisSize: .min,
                        spacing: 8,
                        children: [
                          MIconButton(
                            icon: Icon(
                              state.isPlayIntent
                                  ? LucideIcons.pause
                                  : LucideIcons.play,
                            ),
                            shape: .circle,
                            tone: .filled,
                            diameter: 36,
                            tooltip: state.isPlayIntent
                                ? t.ui.pause
                                : t.ui.play,
                            onPressed: player.togglePlay,
                          ),
                          MIconButton(
                            icon: const Icon(LucideIcons.rotateCcw),
                            tooltip: t.media.back(seconds: 5),
                            onPressed: () =>
                                player.skip(const Duration(seconds: -5)),
                          ),
                          MIconButton(
                            icon: const Icon(LucideIcons.rotateCw),
                            tooltip: t.media.forward(seconds: 5),
                            onPressed: () =>
                                player.skip(const Duration(seconds: 5)),
                          ),
                          ValueListenableBuilder(
                            valueListenable: player.progress,
                            builder: (context, p, _) => Text(
                              TimeFormat.mediaPosition(p.position, p.duration),
                              style: context
                                  .theme
                                  .typography
                                  .bodySmall
                                  .text
                                  .tabular,
                            ),
                          ),
                          const Spacer(),
                          MIconButton(
                            icon: Icon(
                              settings.volume == 0
                                  ? LucideIcons.volumeX
                                  : LucideIcons.volume2,
                            ),
                            tooltip: settings.volume == 0
                                ? t.media.unmute
                                : t.media.mute,
                            onPressed: mute,
                          ),
                          SizedBox(
                            width: 100,
                            child: MSlider(
                              value: settings.volume,
                              onChanged: player.setVolume,
                            ),
                          ),
                          MMenuButton<double>(
                            tooltip: t.media.speed,
                            selected: settings.speed,
                            entries: [
                              for (final n in rates)
                                MMenuEntry(value: n, label: rate(n)),
                            ],
                            onSelected: player.setSpeed,
                            child: Container(
                              decoration: MuiShape.decoration(
                                color: context.theme.colors.fill,
                                borderRadius: BorderRadius.circular(
                                  MuiRadius.forHeight(32),
                                ),
                              ),
                              padding: const EdgeInsets.all(8),
                              child: Text(rate(settings.speed)),
                            ),
                          ),
                          MIconButton(
                            icon: Icon(
                              widget.expanded
                                  ? LucideIcons.minimize
                                  : LucideIcons.maximize,
                            ),
                            tooltip: widget.expanded
                                ? t.media.exitFullscreen
                                : t.media.fullscreen,
                            onPressed: widget.fullscreen,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Scrubber extends StatefulWidget {
  const _Scrubber({required this.player});
  final MVideoPlaybackController player;
  @override
  State<_Scrubber> createState() => _ScrubberState();
}

class _ScrubberState extends State<_Scrubber> {
  double? hover;
  @override
  Widget build(BuildContext context) {
    final player = widget.player;
    return ValueListenableBuilder(
      valueListenable: player.progress,
      builder: (context, p, _) {
        double fraction(Offset offset) =>
            (offset.dx / context.size!.width).clamp(0, 1);
        Duration time(Offset offset) => p.duration * fraction(offset);
        return Semantics(
          label: context.l10n.ui.playbackProgress,
          child: MouseRegion(
            onHover: (e) => setState(() => hover = fraction(e.localPosition)),
            onExit: (_) => setState(() => hover = null),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) => player.seekTo(time(d.localPosition)),
              onHorizontalDragStart: (d) {
                setState(() => hover = null);
                player.beginScrub(time(d.localPosition));
              },
              onHorizontalDragUpdate: (d) =>
                  player.updateScrub(time(d.localPosition)),
              onHorizontalDragEnd: (_) =>
                  player.endScrub(player.progress.value.position),
              onHorizontalDragCancel: player.cancelScrub,
              child: MSeekLine(
                value: p.fraction ?? 0,
                pressed: hover != null || p.draft,
                labelFraction: hover,
                label: TimeFormat.mediaDuration(
                  hover == null ? p.position : p.duration * hover!,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
