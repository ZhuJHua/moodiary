part of 'mobile_photo_picker.dart';

Widget _missing(BuildContext context, Object error, StackTrace? stack) =>
    Icon(LucideIcons.imageOff, color: context.theme.colors.textMuted);

Widget _thumb(
  BuildContext context,
  PhotoLibrary library,
  PhotoAsset a,
  double side,
) {
  final ratio = max(a.width, a.height) / max(1, min(a.width, a.height));
  final pixels =
      side * MediaQuery.devicePixelRatioOf(context) * ratio.clamp(1, 3);
  final bucket = const [
    192,
    384,
    576,
    768,
    1152,
  ].firstWhere((b) => b >= pixels, orElse: () => 1152);
  return Image(
    image: PhotoThumbnail(library, a, bucket),
    fit: .cover,
    excludeFromSemantics: true,
    errorBuilder: _missing,
    frameBuilder: (context, child, frame, sync) =>
        sync || MediaQuery.disableAnimationsOf(context)
        ? child
        : AnimatedOpacity(
            opacity: frame == null ? 0 : 1,
            duration: context.theme.motion.fast,
            child: child,
          ),
  );
}

String _describe(BuildContext context, PhotoAsset a) {
  final kind = a.isVideo
      ? '${context.l10n.common.video} ${TimeFormat.mediaDuration(Duration(milliseconds: a.durationMs))}'
      : context.l10n.picker.photo;
  return '$kind, ${TimeFormat.fullDateTime(DateTime.fromMillisecondsSinceEpoch(a.createdMs))}';
}

class _Cell extends StatefulWidget {
  const _Cell({
    super.key,
    required this.asset,
    required this.source,
    required this.side,
    this.onPreview,
    this.onInsert,
    this.radius,
  });
  final PhotoAsset asset;
  final MobilePhotoSource source;
  final double side;
  final BorderRadius? radius;
  final VoidCallback? onPreview, onInsert;
  @override
  State<_Cell> createState() => _CellState();
}

class _CellState extends State<_Cell> with SingleTickerProviderStateMixin {
  MobilePhotoSelection get selection => widget.source.selection;
  late int order = selection.order(widget.asset.id);
  late final _shake = AnimationController(vsync: this);
  @override
  void initState() {
    super.initState();
    selection.addListener(_changed);
  }

  void _changed() {
    final next = selection.order(widget.asset.id);
    if (next == order) return;
    setState(() => order = next);
  }

  @override
  void didUpdateWidget(_Cell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.source != widget.source) {
      oldWidget.source.selection.removeListener(_changed);
      selection.addListener(_changed);
    }
    order = selection.order(widget.asset.id);
  }

  @override
  void dispose() {
    selection.removeListener(_changed);
    _shake.dispose();
    super.dispose();
  }

  void _toggle() {
    if (!selection.pick(widget.asset)) {
      _limit(context, selection);
      if (!MediaQuery.disableAnimationsOf(context)) {
        _shake.duration = context.theme.motion.normal;
        unawaited(_shake.forward(from: 0));
      }
    } else if (selection.limit == 1 && selection.count == 1) {
      widget.onInsert?.call();
    }
  }

  Widget _mark(BuildContext context, bool active) {
    final theme = context.theme;
    final c = theme.colors;
    return AnimatedContainer(
      duration: _duration(context, theme.motion.fast),
      width: 18,
      height: 18,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: active ? c.accent : c.scrim.withValues(alpha: .16),
        border: Border.all(width: 1.25, color: c.onMedia),
      ),
      child: active
          ? FittedBox(
              fit: .scaleDown,
              child: Text(
                '$order',
                style: theme.typography.labelSmall.emphasized
                    .withColor(c.onAccent)
                    .tabular,
              ),
            )
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final c = theme.colors;
    final a = widget.asset;
    final active = order > 0;
    final radius = widget.radius;
    final t = context.l10n.picker;
    final thumb = _thumb(context, widget.source.library, a, widget.side);
    final preview = widget.onPreview;
    final cell = Stack(
      fit: .expand,
      children: [
        Semantics(
          label: _describe(context, a),
          selected: active,
          button: true,
          onTap: _toggle,
          customSemanticsActions: preview == null
              ? null
              : {CustomSemanticsAction(label: t.preview): preview},
          excludeSemantics: true,
          value: active ? t.order(count: order) : null,
          child: MInkWell(
            onTap: _toggle,
            onLongPress: preview == null
                ? null
                : () {
                    MHaptics.light(context);
                    preview();
                  },
            canRequestFocus: false,
            overlayColor: c.scrim.withValues(alpha: .12),
            child: ColoredBox(
              color: c.fill,
              child: SizedBox.expand(
                child: preview == null
                    ? thumb
                    : Hero(tag: (widget.source, a.id), child: thumb),
              ),
            ),
          ),
        ),
        IgnorePointer(
          child: ExcludeSemantics(
            child: Stack(
              fit: .expand,
              children: [
                if (a.isVideo) _VideoDuration(a),
                AnimatedOpacity(
                  opacity: active ? 1 : 0,
                  duration: _duration(context, theme.motion.fast),
                  child: ColoredBox(color: c.scrim.withValues(alpha: .36)),
                ),
                if (selection.limit > 1)
                  Positioned(top: 5, right: 5, child: _mark(context, active)),
              ],
            ),
          ),
        ),
      ],
    );
    return AnimatedBuilder(
      animation: _shake,
      builder: (_, child) => Transform.translate(
        offset: Offset(4 * sin(_shake.value * 4 * pi) * (1 - _shake.value), 0),
        child: child,
      ),
      child: radius == null ? cell : MClip(borderRadius: radius, child: cell),
    );
  }
}

class _VideoDuration extends StatelessWidget {
  const _VideoDuration(this.asset);
  final PhotoAsset asset;
  @override
  Widget build(BuildContext context) {
    final c = context.theme.colors;
    return Align(
      alignment: Alignment.bottomCenter,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              c.scrim.withValues(alpha: 0),
              c.scrim.withValues(alpha: .5),
            ],
          ),
        ),
        child: SizedBox(
          width: double.infinity,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 10, 6, 4),
            child: Text(
              TimeFormat.mediaDuration(
                Duration(milliseconds: asset.durationMs),
              ),
              maxLines: 1,
              style: context.theme.typography.labelMedium
                  .withColor(c.onMedia)
                  .tabular,
            ),
          ),
        ),
      ),
    );
  }
}
