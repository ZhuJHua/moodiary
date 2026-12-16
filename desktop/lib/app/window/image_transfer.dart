import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/rendering.dart' show HitTestResult, RenderMetaData;
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:mui/mui.dart';
import 'package:nativeapi/nativeapi.dart' as native;

/// Use the same hit test as pointer input so a modal or an offstage pane
/// cannot pass a native drop through to an editor behind it.
void dispatchFileDrop(Offset position, List<String> paths) {
  if (paths.isEmpty) return;
  final hits = HitTestResult();
  WidgetsBinding.instance.renderViews.single.hitTest(hits, position: position);
  for (final hit in hits.path) {
    if (hit.target case RenderMetaData(
      metaData: final ImageDropRegion region,
    )) {
      region.onFiles?.call(paths);
      return;
    }
  }
}

class ImageDropRegion extends StatelessWidget {
  const ImageDropRegion({
    super.key,
    required this.onFiles,
    required this.child,
  });

  final ValueChanged<List<String>>? onFiles;
  final Widget child;

  @override
  Widget build(BuildContext context) => MetaData(
    metaData: this,
    behavior: HitTestBehavior.translucent,
    child: child,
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
