import 'dart:math' as math;

import 'package:mui/mui.dart';

const defaultWindowSize = Size(1200, 800);
const minimumWindowSize = Size(880, 600);

Size effectiveMinimum(Size available) => Size(
  math.min(minimumWindowSize.width, available.width),
  math.min(minimumWindowSize.height, available.height),
);

/// Work areas use logical desktop coordinates, primary display first.
Rect fitWindowBounds(Rect? saved, List<Rect> workAreas) {
  final bounds = saved != null && saved.isFinite && !saved.isEmpty
      ? saved
      : null;
  final size = bounds?.size ?? defaultWindowSize;
  if (workAreas.isEmpty) return Offset.zero & defaultWindowSize;

  var display = workAreas.first;
  var bestArea = 0.0;
  if (bounds != null) {
    for (final area in workAreas) {
      final overlap = bounds.intersect(area);
      if (overlap.isEmpty) continue;
      final visibleArea = overlap.width * overlap.height;
      if (visibleArea > bestArea) {
        display = area;
        bestArea = visibleArea;
      }
    }
  }

  final minimum = effectiveMinimum(display.size);
  final width = size.width.clamp(minimum.width, display.width);
  final height = size.height.clamp(minimum.height, display.height);
  final desired = bestArea > 0
      ? bounds!.topLeft
      : display.center - Offset(width / 2, height / 2);
  return Rect.fromLTWH(
    desired.dx.clamp(
      display.left,
      math.max(display.left, display.right - width),
    ),
    desired.dy.clamp(
      display.top,
      math.max(display.top, display.bottom - height),
    ),
    width,
    height,
  );
}
