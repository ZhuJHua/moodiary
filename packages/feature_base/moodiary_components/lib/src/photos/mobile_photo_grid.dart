part of 'mobile_photo_picker.dart';

const _gap = 2.0;
const _maxSide = 112.0;

class _Grid extends StatefulWidget {
  const _Grid({
    super.key,
    required this.source,
    required this.onCapture,
    required this.onInsert,
    required this.bottom,
  });
  final MobilePhotoSource source;
  final double bottom;
  final VoidCallback? onCapture;
  final VoidCallback onInsert;
  @override
  State<_Grid> createState() => _GridState();
}

class _GridState extends State<_Grid> {
  final scroll = ScrollController(keepScrollOffset: false);
  MobilePhotoSource get source => widget.source;
  int get extra => widget.onCapture == null ? 0 : 1;
  int columns = 1;
  double side = 0;
  // Kept while only the height changes, as when the panel is dragged.
  Widget? _view;

  @override
  void didUpdateWidget(_Grid oldWidget) {
    super.didUpdateWidget(oldWidget);
    _view = null;
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  // The viewer can page past the mounted cells its Hero returns to.
  void _revealPreview(int index) {
    if (!mounted || !scroll.hasClients) return;
    final top =
        (index + extra) ~/ columns * (side + _gap) +
        (source.access == .limited ? _noticeHeight : 0);
    final position = scroll.position;
    final height = position.viewportDimension;
    if (top >= position.pixels && top + side <= position.pixels + height) {
      return;
    }
    scroll.jumpTo(
      (top - (height - side) / 2).clamp(0.0, position.maxScrollExtent),
    );
  }

  Future<void> _preview(int index) async {
    if (await _Preview.show(
          context,
          source: source,
          index: index,
          side: side,
          onPage: _revealPreview,
        ) &&
        mounted) {
      widget.onInsert();
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final count = max(1, (box.maxWidth / (_maxSide + _gap)).ceil());
      final width = (box.maxWidth - _gap * (count - 1)) / count;
      if (width != side) _view = null;
      columns = count;
      side = width;
      return _view ??= CustomScrollView(
        controller: scroll,
        physics: const ClampingScrollPhysics(),
        scrollCacheExtent: const ScrollCacheExtent.viewport(.65),
        slivers: [
          if (source.access == .limited)
            SliverToBoxAdapter(child: _LimitedNotice(source: source)),
          SliverGrid.builder(
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: _maxSide,
              mainAxisSpacing: _gap,
              crossAxisSpacing: _gap,
            ),
            itemCount: source.assets.length + extra,
            addAutomaticKeepAlives: false,
            itemBuilder: (context, index) {
              final i = index - extra;
              if (i < 0) {
                return _CameraCell(
                  onTap: widget.onCapture!,
                  video: source.selection.kind == .video,
                );
              }
              final a = source.assets[i];
              if (i >= source.assets.length - 12 && source.hasMore) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) unawaited(source.loadMore());
                });
              }
              return _Cell(
                key: ValueKey(a.id),
                asset: a,
                side: side,
                source: source,
                onInsert: widget.onInsert,
                onPreview: () => unawaited(_preview(i)),
              );
            },
          ),
          SliverToBoxAdapter(child: SizedBox(height: widget.bottom)),
        ],
      );
    },
  );
}

const _noticeHeight = 48.0;

class _LimitedNotice extends StatelessWidget {
  const _LimitedNotice({required this.source});
  final MobilePhotoSource source;
  @override
  Widget build(BuildContext context) {
    final t = context.l10n.picker;
    return SizedBox(
      height: _noticeHeight,
      child: Padding(
        padding: const EdgeInsets.only(left: 16, right: 8),
        child: Row(
          children: [
            Expanded(
              child: Text(
                t.limitedTip(count: source.visibleCount),
                style: context.theme.typography.bodySmall.withColor(
                  context.theme.colors.text,
                ),
                maxLines: 2,
                overflow: .ellipsis,
              ),
            ),
            _Action(label: t.limitedManage, onTap: source.manage),
          ],
        ),
      ),
    );
  }
}

class _CameraCell extends StatelessWidget {
  const _CameraCell({required this.onTap, required this.video});
  final VoidCallback onTap;
  final bool video;
  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final c = theme.colors;
    final t = context.l10n.picker;
    return MInkWell(
      onTap: onTap,
      canRequestFocus: false,
      backgroundColor: c.fill,
      hoverColor: c.fillHover,
      pressedColor: c.fillPressed,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 6,
            children: [
              Icon(video ? LucideIcons.video : LucideIcons.camera, size: 24),
              Text(
                video ? t.record : t.capture,
                style: theme.typography.labelMedium.withColor(c.text),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
