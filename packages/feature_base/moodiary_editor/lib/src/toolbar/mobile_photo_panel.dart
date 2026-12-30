import 'dart:async';
import 'dart:math';

import 'package:flutter/physics.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';

class MobilePhotoPanel extends StatefulWidget {
  const MobilePhotoPanel({
    super.key,
    required this.source,
    required this.visibleHeight,
    required this.collapsedHeight,
    required this.onInsert,
    required this.onCapture,
  });
  final MobilePhotoSource source;
  // How much shows while the panel moves to or from collapsedHeight.
  final double visibleHeight;
  final double collapsedHeight;
  final VoidCallback onCapture;
  final VoidCallback onInsert;
  @override
  MobilePhotoPanelState createState() => MobilePhotoPanelState();
}

class MobilePhotoPanelState extends State<MobilePhotoPanel>
    with SingleTickerProviderStateMixin {
  late final _extent = AnimationController(vsync: this);
  final _album = GlobalKey<MobilePhotoAlbumState>();
  bool _expanded = false;
  double _range = 1;

  // Reused while only the height changes, as on every frame of a move.
  MobilePhotoAlbum? _content;

  bool get expanded => _expanded;

  // One step back: the album list, then the full screen.
  bool collapse() {
    if (_album.currentState?.closeAlbums() ?? false) return true;
    if (!_expanded) return false;
    _settle(false);
    return true;
  }

  @override
  void didUpdateWidget(MobilePhotoPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.source != widget.source ||
        oldWidget.onInsert != widget.onInsert ||
        oldWidget.onCapture != widget.onCapture) {
      _content = null;
    }
  }

  @override
  void dispose() {
    _extent.dispose();
    super.dispose();
  }

  void _settle(bool expand, [double velocity = 0]) {
    if (_expanded != expand) {
      setState(() {
        _expanded = expand;
        _content = null;
      });
    }
    final target = expand ? 1.0 : 0.0;
    if (MediaQuery.disableAnimationsOf(context)) {
      _extent.value = target;
    } else {
      unawaited(
        _extent.animateWith(
          SpringSimulation(
            context.theme.motion.springSnappy,
            _extent.value,
            target,
            velocity,
            snapToEnd: true,
          ),
        ),
      );
    }
  }

  Widget _header(Widget albums) {
    final c = context.theme.colors;
    final t = context.l10n.picker;
    final reduced = MediaQuery.disableAnimationsOf(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onVerticalDragStart: (_) => _extent.stop(),
      onVerticalDragUpdate: (d) {
        if (!reduced) _extent.value -= d.delta.dy / _range;
      },
      onVerticalDragEnd: (d) {
        final v = -(d.primaryVelocity ?? 0);
        _settle(
          v.abs() > 260
              ? v > 0
              : reduced
              ? !_expanded
              : _extent.value > .5,
          v / _range,
        );
      },
      onVerticalDragCancel: () => _settle(_expanded),
      child: SizedBox(
        height: 52,
        child: AnimatedBuilder(
          animation: _extent,
          child: albums,
          builder: (context, albums) {
            final value = _extent.value.clamp(0.0, 1.0);
            final inset = 4 + context.theme.density.controlMd;
            Widget button(Alignment side, double opacity, Widget child) =>
                Align(
                  alignment: side,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
                    child: IgnorePointer(
                      ignoring: opacity < .5,
                      child: Opacity(opacity: opacity, child: child),
                    ),
                  ),
                );
            return Stack(
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(inset * value, 6, inset, 0),
                  child: Align(
                    alignment: Alignment(value - 1, 0),
                    child: albums,
                  ),
                ),
                button(
                  Alignment.centerLeft,
                  value,
                  MIconButton(
                    tooltip: t.collapse,
                    icon: const Icon(LucideIcons.chevronDown),
                    foregroundColor: c.text,
                    onPressed: () => _settle(false),
                  ),
                ),
                button(
                  Alignment.centerRight,
                  1 - value,
                  MIconButton(
                    tooltip: t.expand,
                    icon: const Icon(LucideIcons.maximize2),
                    foregroundColor: c.text,
                    onPressed: () => _settle(true),
                  ),
                ),
                Align(
                  alignment: Alignment.topCenter,
                  child: Container(
                    margin: const EdgeInsets.only(top: 4),
                    height: 4,
                    width: 36,
                    decoration: ShapeDecoration(
                      color: c.textMuted.withValues(alpha: .55),
                      shape: const StadiumBorder(),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => MobilePhotoSurface(
    child: Builder(
      builder: (context) {
        final panel = _content ??= MobilePhotoAlbum(
          key: _album,
          source: widget.source,
          expanded: _expanded,
          onInsert: widget.onInsert,
          onCapture: widget.onCapture,
          header: _header,
        );
        final view = View.of(context);
        final status = view.viewPadding.top / view.devicePixelRatio;
        return LayoutBuilder(
          builder: (context, box) {
            final top = box.maxHeight - widget.visibleHeight;
            _range = max(1, top);
            return AnimatedBuilder(
              animation: _extent,
              child: panel,
              builder: (context, child) {
                final value = _extent.value.clamp(0.0, 1.0);
                final y = top * (1 - value);
                return Stack(
                  children: [
                    Positioned(
                      key: const ValueKey('album'),
                      top: y,
                      left: 0,
                      right: 0,
                      height: max(widget.collapsedHeight, box.maxHeight - y),
                      child: BlockSemantics(
                        blocking: _expanded,
                        child: ColoredBox(
                          color: context.theme.colors.background,
                          child: Padding(
                            padding: EdgeInsets.only(top: status * value),
                            child: child,
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    ),
  );
}
