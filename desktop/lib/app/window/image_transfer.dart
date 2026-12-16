import 'dart:convert';

import 'package:flutter/rendering.dart' show HitTestResult, RenderMetaData;
import 'package:flutter/services.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:mui/mui.dart';
import 'package:nativeapi/nativeapi.dart' as native;

typedef DropPreview = Widget Function(
  BuildContext context,
  Offset global,
  List<String> paths,
);

_ImageDropRegionState? _hover;
bool _cancelled = false;

KeyEventResult _escape(KeyEvent event) {
  if (event is! KeyDownEvent || event.logicalKey != LogicalKeyboardKey.escape) {
    return .ignored;
  }
  endFileDrag();
  _cancelled = true;
  return .handled;
}

void endFileDrag() {
  _cancelled = false;
  if (_hover == null) return;
  FocusManager.instance.removeEarlyKeyEventHandler(_escape);
  _hover!._preview(null);
  _hover = null;
}

/// Use the same hit test as pointer input so a modal or an offstage pane
/// cannot pass a native drop through to an editor behind it.
_ImageDropRegionState? _target(Offset position, List<String> paths) {
  if (paths.isEmpty) return null;
  final hits = HitTestResult();
  WidgetsBinding.instance.renderViews.single.hitTest(hits, position: position);
  for (final hit in hits.path) {
    if (hit.target case RenderMetaData(
      metaData: final _ImageDropRegionState region,
    )) {
      if (region.widget.accepts?.call(paths) ?? true) return region;
    }
  }
  return null;
}

void updateFileDrag(Offset position, List<String> paths) {
  if (_cancelled) return;
  final target = _target(position, paths);
  if (_hover != target) {
    endFileDrag();
    if (target == null || target.widget.preview == null) return;
    FocusManager.instance.addEarlyKeyEventHandler(_escape);
    _hover = target;
  }
  _hover?._preview((position, paths));
}

void dispatchFileDrop(Offset position, List<String> paths) {
  final cancelled = _cancelled;
  endFileDrag();
  if (cancelled) return;
  final region = _target(position, paths)?.widget;
  region?.onPosition?.call(position);
  region?.onFiles?.call(paths);
}

class _DropHover extends InheritedWidget {
  const _DropHover({required this.active, required super.child});

  final bool active;

  @override
  bool updateShouldNotify(_DropHover oldWidget) => active != oldWidget.active;
}

class ImageDropRegion extends StatefulWidget {
  static bool hoveringOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_DropHover>()?.active ?? false;

  const ImageDropRegion({
    super.key,
    required this.onFiles,
    required this.child,
    this.accepts,
    this.preview,
    this.onPosition,
  });

  final ValueChanged<List<String>>? onFiles;
  final bool Function(List<String>)? accepts;
  final DropPreview? preview;
  final ValueChanged<Offset>? onPosition;
  final Widget child;

  @override
  State<ImageDropRegion> createState() => _ImageDropRegionState();
}

class _ImageDropRegionState extends State<ImageDropRegion> {
  (Offset, List<String>)? _drag;

  void _preview((Offset, List<String>)? value) => setState(() => _drag = value);

  @override
  void dispose() {
    if (_hover == this) {
      FocusManager.instance.removeEarlyKeyEventHandler(_escape);
      _hover = null;
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MetaData(
    metaData: this,
    behavior: HitTestBehavior.translucent,
    child: widget.preview == null
        ? widget.child
        : Stack(
            fit: StackFit.expand,
            children: [
              _DropHover(active: _drag != null, child: widget.child),
              if (_drag case (final position, final paths))
                Positioned.fill(
                  child: IgnorePointer(
                    child: widget.preview!(context, position, paths),
                  ),
                ),
            ],
          ),
  );
}

Future<bool> pasteDesktopImage({
  required Future<bool> Function(List<String>) insertFiles,
  required Future<void> Function(Uint8List) insertPng,
}) async {
  const clipboard = native.Clipboard.instance;
  try {
    if (clipboard.hasFilePaths() &&
        await insertFiles(await clipboard.readFilePathsAsync())) {
      return true;
    }
    if (!clipboard.hasImage()) return false;
    final image = await clipboard.readImageAsync();
    if (image == null) return false;
    try {
      final png = image.toBase64();
      if (png == null || png.isEmpty) return false;
      await insertPng(base64Decode(png));
      return true;
    } finally {
      image.dispose();
    }
  } catch (error, stack) {
    logger.e('Paste image failed', error: error, stackTrace: stack);
    return false;
  }
}

bool copyDesktopImage(String path) {
  final image = native.Image.fromFile(path);
  if (image == null) return false;
  try {
    return native.Clipboard.instance.writeImage(image);
  } finally {
    image.dispose();
  }
}
