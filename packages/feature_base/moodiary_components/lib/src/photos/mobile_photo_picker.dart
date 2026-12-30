import 'dart:async';
import 'dart:math';

import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_utils/moodiary_utils.dart';
import 'package:mui/mui.dart';
import 'package:photo_view/photo_view.dart';
import 'package:photo_view/photo_view_gallery.dart';

import '../common/edge_fade.dart';
import 'mobile_photo_selection.dart';

part 'mobile_photo_cell.dart';
part 'mobile_photo_grid.dart';
part 'mobile_photo_preview.dart';

extension MobilePhotoErrorMessage on PhotoError {
  String messageFor(Translations t) => switch (this) {
    .offline => t.picker.offline,
    .noSpace => t.picker.noSpace,
    .noAccess => t.picker.permissionDenied,
    .notFound => t.picker.notFound,
    .cancelled || .unknown => t.picker.failed,
  };
}

class MobilePhotoPickerPage extends ConsumerStatefulWidget {
  const MobilePhotoPickerPage({
    super.key,
    required this.kind,
    required this.limit,
    this.camera,
  });
  final PhotoKind kind;
  final int limit;
  final MobilePhotoCamera? camera;

  static Future<List<PhotoAsset>> pick(
    BuildContext context, {
    required PhotoKind kind,
    int limit = 1,
    MobilePhotoCamera? camera,
  }) async {
    if (limit < 1) return const [];
    return await Navigator.of(
          context,
          rootNavigator: true,
        ).push<List<PhotoAsset>>(
          MPageRoute(
            builder: (_) =>
                MobilePhotoPickerPage(kind: kind, limit: limit, camera: camera),
          ),
        ) ??
        const [];
  }

  @override
  ConsumerState<MobilePhotoPickerPage> createState() => _PickerPageState();
}

class _PickerPageState extends ConsumerState<MobilePhotoPickerPage> {
  late final source = MobilePhotoSource(
    ref.read(photoLibraryProvider)!,
    camera: widget.camera,
    kind: widget.kind,
    limit: widget.limit,
  );

  @override
  void initState() {
    super.initState();
    unawaited(source.start(albumOpen: true));
    unawaited(_capture(recover: true));
  }

  Future<void> _capture({bool recover = false}) async {
    final camera = widget.camera;
    if (camera == null) return;
    try {
      final a = recover
          ? await camera.recover()
          : await camera.capture(video: widget.kind == .video);
      if (a == null || !mounted || !source.selection.allows(a)) return;
      // Without library access there is no grid to confirm the shot in.
      if (!recover && (widget.limit == 1 || !source.readable)) {
        source.selection.pick(a);
        _done();
      } else if (!source.selection.add([a])) {
        _limit(context, source.selection);
      }
    } catch (_) {
      if (mounted) toast.error(message: context.l10n.picker.captureFailed);
    }
  }

  void _done() {
    if (ModalRoute.of(context)?.isCurrent == true) {
      Navigator.of(context).pop(source.selection.items);
    }
  }

  @override
  void dispose() {
    source.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: context.theme.colors.background,
    child: SafeArea(
      bottom: false,
      child: MobilePhotoAlbum(
        source: source,
        expanded: true,
        onClose: () => Navigator.of(context).pop(),
        onInsert: _done,
        onCapture: widget.camera == null ? null : () => unawaited(_capture()),
      ),
    ),
  );
}

void _limit(BuildContext context, MobilePhotoSelection selection) {
  toast.info(message: context.l10n.picker.limit(count: selection.limit));
}

Duration _duration(BuildContext context, Duration duration) =>
    MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;

/// Paints the album on the mobile editor's panel surfaces.
class MobilePhotoBlocks extends StatelessWidget {
  const MobilePhotoBlocks({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final b = theme.colors.blocks;
    return MuiTheme(
      data: theme.copyWith(
        colors: theme.colors.copyWith(
          background: b.canvas,
          fill: b.fill,
          fillHover: b.fillHover,
          fillPressed: b.fillPressed,
        ),
      ),
      child: child,
    );
  }
}

class MobilePhotoStrip extends StatefulWidget {
  const MobilePhotoStrip({super.key, required this.source});
  final MobilePhotoSource source;
  @override
  State<MobilePhotoStrip> createState() => _MobilePhotoStripState();
}

class _MobilePhotoStripState extends State<MobilePhotoStrip> {
  // A partly shown photo says the row scrolls.
  static const _visible = 2.6;
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MobilePhotoBlocks(
    child: ListenableBuilder(
      listenable: widget.source,
      builder: (context, _) {
        final source = widget.source;
        final items = source.recent;
        if (!source.readable || items.isEmpty) {
          return _Access(source: source, strip: true);
        }
        return LayoutBuilder(
          builder: (context, box) {
            final stride = (box.maxWidth + 6) / _visible;
            return MClip(
              borderRadius: BorderRadius.circular(context.theme.radii.md),
              child: EdgeFade(
                controller: _scroll,
                extent: 20,
                shade: context.theme.colors.scrim.withValues(alpha: .24),
                child: ListView.separated(
                  key: PageStorageKey(source),
                  controller: _scroll,
                  scrollDirection: .horizontal,
                  physics: const ClampingScrollPhysics(),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 6),
                  itemBuilder: (context, i) => SizedBox(
                    width: stride - 6,
                    child: _Cell(
                      key: ValueKey(items[i].id),
                      source: source,
                      asset: items[i],
                      side: max(stride - 6, box.maxHeight),
                      radius: BorderRadius.circular(context.theme.radii.sm),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    ),
  );
}

class _Access extends StatelessWidget {
  const _Access({
    required this.source,
    this.strip = false,
    this.system,
    this.capture,
  });
  final MobilePhotoSource source;
  final bool strip;
  final VoidCallback? system, capture;

  String _captureLabel(BuildContext context) => source.selection.kind == .video
      ? context.l10n.picker.record
      : context.l10n.picker.capture;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final c = theme.colors;
    final t = context.l10n.picker;
    final denied = !source.failed && !source.readable;
    final settings =
        source.access == .deniedForever || source.access == .restricted;
    final action = source.failed
        ? context.l10n.common.retry
        : source.access == .limited
        ? t.limitedManage
        : denied
        ? (settings ? t.openSettings : t.allow)
        : null;
    final label = source.failed
        ? context.l10n.common.loadFailed
        : source.access == .limited
        ? t.limitedTip(count: source.visibleCount)
        : source.readable
        ? t.empty
        : t.accessHint;
    return DecoratedBox(
      decoration: MuiShape.decoration(
        color: strip ? c.fill : MColors.transparent,
        borderRadius: BorderRadius.circular(theme.radii.md),
      ),
      child: Center(
        child: source.access == null && !source.failed
            ? const MSpinner()
            : SingleChildScrollView(
                primary: false,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                child: Column(
                  mainAxisSize: .min,
                  children: [
                    if (denied && !strip) ...[
                      DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: c.fill,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Icon(
                            LucideIcons.images,
                            size: 24,
                            color: c.text,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        t.noAccess,
                        style: theme.typography.labelLarge.emphasized.withColor(
                          c.text,
                        ),
                        textAlign: .center,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        system == null ? t.accessHint : t.systemHint,
                        style: theme.typography.bodySmall.withColor(
                          c.textMuted,
                        ),
                        textAlign: .center,
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          if (system != null)
                            _Action(
                              label: t.systemPicker,
                              onTap: system!,
                              tile: c.accent,
                              foreground: c.onAccent,
                            ),
                          _Action(
                            label: action!,
                            onTap: source.manage,
                            tile: c.fill,
                            foreground: c.text,
                          ),
                          if (capture != null)
                            _Action(
                              label: _captureLabel(context),
                              onTap: capture!,
                              tile: c.fill,
                              foreground: c.text,
                            ),
                        ],
                      ),
                    ] else ...[
                      if (strip && denied)
                        const Icon(LucideIcons.images, size: 18),
                      Text(
                        label,
                        style: theme.typography.bodySmall.withColor(c.text),
                        textAlign: .center,
                        maxLines: strip ? 1 : null,
                        overflow: strip ? TextOverflow.ellipsis : null,
                      ),
                      if (action != null)
                        _Action(
                          label: action,
                          onTap: source.failed ? source.refresh : source.manage,
                        ),
                      if (!source.failed && source.readable && capture != null)
                        SizedBox.square(
                          dimension: 88,
                          child: MClip.circular(
                            radius: MuiRadius.forHeight(88),
                            child: _CameraCell(
                              onTap: capture!,
                              video: source.selection.kind == .video,
                            ),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({
    required this.label,
    required this.onTap,
    this.icon,
    this.child,
    this.tile,
    this.foreground,
  });
  final String label;
  final VoidCallback onTap;
  final IconData? icon;
  final Widget? child;
  final Color? tile, foreground;
  @override
  Widget build(BuildContext context) {
    final c = context.theme.colors;
    final color = foreground ?? (icon == null ? c.accentText : c.text);
    return Semantics(
      label: label,
      button: true,
      excludeSemantics: true,
      onTap: onTap,
      child: MInkWell(
        onTap: onTap,
        shape: const StadiumBorder(),
        canRequestFocus: false,
        backgroundColor: tile ?? MColors.transparent,
        hoverColor: tile == c.accent ? c.accentHover : c.fillHover,
        pressedColor: tile == c.accent ? c.accentPressed : c.fillPressed,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child:
                child ??
                (icon != null
                    ? Icon(icon, color: color, size: 20)
                    : Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: FittedBox(
                          fit: .scaleDown,
                          child: Text(
                            label,
                            style: context
                                .theme
                                .typography
                                .labelLarge
                                .emphasized
                                .withColor(color),
                          ),
                        ),
                      )),
          ),
        ),
      ),
    );
  }
}

class MobilePhotoAlbum extends StatefulWidget {
  const MobilePhotoAlbum({
    super.key,
    required this.source,
    required this.expanded,
    required this.onInsert,
    this.onClose,
    this.header,
    this.onCapture,
  }) : assert(header != null || onClose != null);
  final MobilePhotoSource source;
  final bool expanded;
  final VoidCallback onInsert;
  final VoidCallback? onClose, onCapture;

  /// Replaces the page header, given the album switcher to place in it.
  final Widget Function(Widget albums)? header;

  @override
  State<MobilePhotoAlbum> createState() => MobilePhotoAlbumState();
}

class MobilePhotoAlbumState extends State<MobilePhotoAlbum> {
  MobilePhotoSource get source => widget.source;
  // Set while the album list covers the grid.
  Future<List<PhotoAlbum>>? _albums;

  bool closeAlbums() {
    if (_albums == null) return false;
    setState(() => _albums = null);
    return true;
  }

  void _toggleAlbums() {
    if (closeAlbums() || !source.readable) return;
    final albums = source.library.albums(kind: source.selection.kind);
    setState(() {
      _albums = albums;
    });
  }

  void _open(PhotoAlbum album) {
    closeAlbums();
    final current = source.album;
    if (current == null ? album.isRecents : album.id == current.id) return;
    unawaited(source.openAlbum(album));
  }

  Future<void> _system() async {
    final selection = source.selection;
    final limit = selection.limit - selection.count;
    if (limit <= 0) {
      _limit(context, selection);
      return;
    }
    try {
      final files = await source.camera!.pickSystem(selection.kind, limit);
      if (!mounted || files.isEmpty) return;
      selection.add(files.take(limit));
      if (selection.count > 0) widget.onInsert();
    } catch (_) {
      if (mounted) toast.error(message: context.l10n.picker.failed);
    }
  }

  Future<void> _previewPicks() async {
    final insert = await _Preview.show(
      context,
      source: source,
      side: _maxSide,
      picks: source.selection.items,
    );
    if (insert && mounted) widget.onInsert();
  }

  Widget _name(BuildContext context) {
    final theme = context.theme;
    final name = source.album?.name ?? context.l10n.picker.recentAlbum;
    final open = _albums != null;
    return Semantics(
      expanded: open,
      child: _Action(
        label: name,
        onTap: _toggleAlbums,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            mainAxisSize: .min,
            spacing: 4,
            children: [
              Flexible(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: .ellipsis,
                  style: theme.typography.titleMedium.emphasized.withColor(
                    theme.colors.text,
                  ),
                ),
              ),
              AnimatedRotation(
                turns: open ? .5 : 0,
                duration: _duration(context, theme.motion.fast),
                child: const Icon(LucideIcons.chevronDown, size: 16),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pageHeader(BuildContext context) => SizedBox(
    height: 52,
    child: Row(
      children: [
        const SizedBox(width: 4),
        MIconButton(
          tooltip: context.l10n.common.close,
          icon: const Icon(LucideIcons.x),
          foregroundColor: context.theme.colors.text,
          onPressed: widget.onClose,
        ),
        Expanded(child: Center(child: _name(context))),
        SizedBox(width: 4 + context.theme.density.controlMd),
      ],
    ),
  );

  Widget _content(BuildContext context, double bottom) {
    if (source.failed || !source.readable || source.assets.isEmpty) {
      return source.readable && source.hasMore && !source.failed
          ? const Center(child: MSpinner())
          : _Access(
              source: source,
              // The editor's own toolbar covers this without library access.
              capture: source.readable || widget.header == null
                  ? widget.onCapture
                  : null,
              system: source.camera == null ? null : () => unawaited(_system()),
            );
    }
    return _Grid(
      key: ValueKey(source.album?.id),
      onCapture: widget.onCapture,
      source: source,
      bottom: bottom,
      onInsert: widget.onInsert,
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: source,
    builder: (context, _) {
      final motion = context.theme.motion;
      final bottom = MediaQuery.viewPaddingOf(context).bottom;
      final bar =
          widget.expanded &&
          _albums == null &&
          source.readable &&
          source.selection.limit > 1;
      final album = Column(
        children: [
          widget.header?.call(_name(context)) ?? _pageHeader(context),
          Expanded(
            child: Stack(
              fit: .expand,
              children: [
                _content(context, bar ? 0 : bottom),
                AnimatedSwitcher(
                  duration: _duration(context, motion.fast),
                  child: _albums == null
                      ? const SizedBox.shrink()
                      : _AlbumList(
                          albums: _albums!,
                          source: source,
                          bottom: bottom,
                          onOpen: _open,
                        ),
                ),
              ],
            ),
          ),
          AnimatedSize(
            duration: _duration(context, motion.enter),
            curve: motion.enterCurve,
            alignment: Alignment.topCenter,
            child: !bar
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: EdgeInsets.only(bottom: bottom),
                    child: _Bar(
                      selection: source.selection,
                      onPreview: () => unawaited(_previewPicks()),
                      onInsert: widget.onInsert,
                    ),
                  ),
          ),
        ],
      );
      if (widget.header != null) return album;
      return PopScope(
        canPop: _albums == null,
        onPopInvokedWithResult: (popped, _) {
          if (!popped) closeAlbums();
        },
        child: album,
      );
    },
  );
}

class _Bar extends StatelessWidget {
  const _Bar({required this.selection, required this.onInsert, this.onPreview});
  final MobilePhotoSelection selection;
  final VoidCallback onInsert;
  final VoidCallback? onPreview;
  @override
  Widget build(BuildContext context) {
    final c = context.theme.colors;
    final t = context.l10n.picker;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: c.divider)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 6, 16, 6),
        child: ListenableBuilder(
          listenable: selection,
          builder: (context, _) {
            final count = selection.count;
            return Row(
              mainAxisAlignment: .spaceBetween,
              children: [
                if (onPreview == null)
                  const SizedBox.shrink()
                else
                  Flexible(
                    child: MButton(
                      variant: .plain,
                      label: t.preview,
                      foregroundColor: c.text,
                      onPressed: count == 0 ? null : onPreview,
                    ),
                  ),
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 88),
                  child: MButton(
                    label: count == 0 ? t.insert : '${t.insert} $count',
                    onPressed: count == 0 ? null : onInsert,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _AlbumList extends StatelessWidget {
  const _AlbumList({
    required this.albums,
    required this.source,
    required this.bottom,
    required this.onOpen,
  });
  final Future<List<PhotoAlbum>> albums;
  final MobilePhotoSource source;
  final double bottom;
  final ValueChanged<PhotoAlbum> onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final c = theme.colors;
    return ColoredBox(
      color: c.background,
      child: FutureBuilder(
        future: albums,
        builder: (context, snapshot) {
          final list = snapshot.data;
          if (list == null || list.isEmpty) {
            return Center(
              child: list == null && !snapshot.hasError
                  ? const MSpinner()
                  : Text(
                      snapshot.hasError
                          ? context.l10n.common.loadFailed
                          : context.l10n.picker.empty,
                    ),
            );
          }
          return ListView.separated(
            primary: false,
            physics: const ClampingScrollPhysics(),
            padding: EdgeInsets.only(bottom: bottom),
            itemCount: list.length,
            separatorBuilder: (_, _) => ColoredBox(
              color: c.divider,
              child: const SizedBox(height: _gap),
            ),
            itemBuilder: (context, index) {
              final album = list[index];
              final current = source.album;
              final selected = current == null
                  ? album.isRecents
                  : album.id == current.id;
              return Semantics(
                button: true,
                selected: selected,
                child: MInkWell(
                  onTap: () => onOpen(album),
                  canRequestFocus: false,
                  hoverColor: c.fill,
                  pressedColor: c.fill,
                  child: Row(
                    children: [
                      SizedBox.square(
                        dimension: 68,
                        child: Image(
                          image: PhotoThumbnail.cover(
                            source.library,
                            album.newestId,
                          ),
                          fit: BoxFit.cover,
                          excludeFromSemantics: true,
                          errorBuilder: _missing,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          album.name,
                          maxLines: 1,
                          overflow: .ellipsis,
                          style: theme.typography.bodyMedium.emphasized
                              .withColor(c.text),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        '${album.count}',
                        style: theme.typography.bodySmall
                            .withColor(c.textMuted)
                            .tabular,
                      ),
                      SizedBox(
                        width: 48,
                        child: selected
                            ? Icon(
                                LucideIcons.check,
                                color: c.accentText,
                                size: 18,
                              )
                            : null,
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
