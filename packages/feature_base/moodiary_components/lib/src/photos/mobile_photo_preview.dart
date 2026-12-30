part of 'mobile_photo_picker.dart';

class _Preview extends StatefulWidget {
  const _Preview({
    required this.source,
    required this.index,
    required this.side,
    this.onPage,
    this.picks,
  });

  static Future<bool> show(
    BuildContext context, {
    required MobilePhotoSource source,
    required double side,
    int index = 0,
    ValueChanged<int>? onPage,
    List<PhotoAsset>? picks,
  }) async =>
      await Navigator.of(context, rootNavigator: true).push<bool>(
        MPageRoute(
          fullscreenDialog: true,
          allowSnapshotting: false,
          builder: (_) => _Preview(
            source: source,
            index: index,
            side: side,
            onPage: onPage,
            picks: picks,
          ),
        ),
      ) ??
      false;

  final MobilePhotoSource source;
  final int index;
  final double side;
  final ValueChanged<int>? onPage;

  /// Pages through these instead of the open album.
  final List<PhotoAsset>? picks;
  @override
  State<_Preview> createState() => _PreviewState();
}

class _PreviewState extends State<_Preview> {
  late final pages = PageController(initialPage: widget.index);
  late int index = widget.index;
  MobilePhotoSource get source => widget.source;
  List<PhotoAsset> get assets => widget.picks ?? source.assets;
  late String id;
  bool repositioning = false;
  bool zoomed = false;
  double drag = 0;
  @override
  void initState() {
    super.initState();
    id = assets[index].id;
    if (widget.picks == null) source.addListener(_update);
  }

  void _update() {
    if (source.assets.isEmpty && source.hasMore) return;
    final next = source.assets.indexWhere((a) => a.id == id);
    if (next < 0) {
      if (ModalRoute.isCurrentOf(context) == true) Navigator.pop(context);
    } else {
      final moved = next != index;
      setState(() => index = next);
      if (moved && !repositioning) {
        repositioning = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          if (pages.hasClients) pages.jumpToPage(index);
          widget.onPage?.call(index);
          repositioning = false;
        });
      }
    }
  }

  @override
  void dispose() {
    source.removeListener(_update);
    pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final assets = this.assets;
    if (index >= assets.length) return const SizedBox.shrink();
    final selection = source.selection;
    final a = assets[index];
    final t = context.l10n.picker;
    final c = context.theme.colors;
    return ColoredBox(
      color: c.fillSubtle,
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                mainAxisAlignment: .spaceBetween,
                children: [
                  _Action(
                    label: context.l10n.common.close,
                    icon: LucideIcons.arrowLeft,
                    tile: c.fill,
                    onTap: () => Navigator.pop(context),
                  ),
                  Flexible(
                    child: ListenableBuilder(
                      listenable: selection,
                      builder: (context, _) {
                        final order = selection.order(a.id);
                        final label = order == 0 || selection.limit == 1
                            ? t.a11ySelect
                            : '${t.a11yUnselect} · ${t.order(count: order)}';
                        return _Action(
                          label: label,
                          tile: order == 0 ? c.fill : c.accent,
                          foreground: order == 0 ? c.text : c.onAccent,
                          onTap: () {
                            if (!selection.pick(a)) {
                              _limit(context, selection);
                              return;
                            }
                            if (selection.limit == 1) {
                              Navigator.pop(context, true);
                            }
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: GestureDetector(
                onVerticalDragStart: (_) => drag = 0,
                onVerticalDragUpdate: (d) => drag += d.delta.dy,
                onVerticalDragEnd: (d) {
                  if (!zoomed &&
                      (drag > 72 || (d.primaryVelocity ?? 0) > 650)) {
                    Navigator.pop(context);
                  }
                },
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    PhotoViewGallery.builder(
                      backgroundDecoration: BoxDecoration(color: c.fillSubtle),
                      itemCount: assets.length,
                      pageController: pages,
                      scaleStateChangedCallback: (state) =>
                          zoomed = state != PhotoViewScaleState.initial,
                      onPageChanged: (i) {
                        if (repositioning ||
                            !identical(assets, this.assets) ||
                            i >= assets.length) {
                          return;
                        }
                        setState(() {
                          index = i;
                          id = assets[i].id;
                          zoomed = false;
                        });
                        widget.onPage?.call(i);
                        if (widget.picks == null && i + 8 >= assets.length) {
                          unawaited(source.loadMore());
                        }
                      },
                      builder: (context, i) {
                        final item = assets[i];
                        final size = Size(
                          max(1, item.width).toDouble(),
                          max(1, item.height).toDouble(),
                        );
                        final pixels =
                            (MediaQuery.sizeOf(context).longestSide *
                                    MediaQuery.devicePixelRatioOf(context) *
                                    1.5)
                                .ceil()
                                .clamp(1024, 4096);
                        return PhotoViewGalleryPageOptions.customChild(
                          childSize: size,
                          minScale: PhotoViewComputedScale.contained,
                          maxScale: PhotoViewComputedScale.covered * 3,
                          child: Hero(
                            tag: (source, item.id),
                            child: Semantics(
                              label: _describe(context, item),
                              image: true,
                              child: Image(
                                image: PhotoThumbnail(
                                  source.library,
                                  item,
                                  pixels,
                                  exact: true,
                                ),
                                fit: .contain,
                                errorBuilder: _missing,
                                frameBuilder: (context, child, frame, _) =>
                                    frame != null
                                    ? child
                                    : _thumb(
                                        context,
                                        source.library,
                                        item,
                                        widget.side,
                                      ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                    if (a.isVideo) IgnorePointer(child: _VideoDuration(a)),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                TimeFormat.fullDateTime(
                  DateTime.fromMillisecondsSinceEpoch(a.createdMs),
                ),
                maxLines: 1,
                overflow: .ellipsis,
                style: context.theme.typography.bodySmall.withColor(
                  c.textMuted,
                ),
              ),
            ),
            if (selection.limit > 1)
              _Bar(
                selection: selection,
                onInsert: () => Navigator.pop(context, true),
              ),
          ],
        ),
      ),
    );
  }
}
