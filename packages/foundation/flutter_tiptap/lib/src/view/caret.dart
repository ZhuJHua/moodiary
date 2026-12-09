part of '../editor.dart';

// A separate repaint listenable keeps cursor frames out of document painting.
class _CaretMotion extends ChangeNotifier {
  _CaretMotion(TickerProvider vsync) {
    _ticker = vsync.createTicker(_tick);
  }
  late final Ticker _ticker;
  int _lastElapsed = 0;
  bool enabled = false, reduced = false;
  Rect? rect, _from, _target;
  Rect? _floatingRect;
  double opacity = 0;
  int _idle = 0, _movement = 100;
  bool get running => _ticker.isActive;

  Rect? get floatingRect => _floatingRect;
  bool get floating => _floatingRect != null;

  void _startTicker() {
    if (_ticker.isActive) return;
    _lastElapsed = 0;
    _ticker.start();
  }

  void setFloating(Rect rect) {
    _ticker.stop();
    if (_floatingRect == rect) return;
    _floatingRect = rect;
    notifyListeners();
  }

  void clearFloating({bool animate = false}) {
    if (_floatingRect == null) return;
    if (animate) {
      rect = _floatingRect;
      _target = null;
    }
    _floatingRect = null;
    if (enabled) {
      _startTicker();
      activity();
    } else {
      _ticker.stop();
      notifyListeners();
    }
  }

  void _tick(Duration elapsed) {
    final oldOpacity = opacity, oldRect = rect;
    final delta = elapsed.inMilliseconds - _lastElapsed;
    _lastElapsed = elapsed.inMilliseconds;
    _idle += delta;
    if (_idle > 500) {
      final phase = ((_idle - 500) % 1000) / 500;
      opacity = reduced
          ? (phase < 1 ? 1 : 0)
          : (phase < 1
                ? 1 - Curves.easeInOut.transform(phase)
                : Curves.easeInOut.transform(phase - 1));
    }
    if (_movement < 100) {
      _movement = math.min(100, _movement + delta);
      rect = Rect.lerp(
        _from,
        _target,
        Curves.easeOut.transform(_movement / 100),
      );
    }
    if (opacity != oldOpacity || rect != oldRect) notifyListeners();
  }

  void enable(bool value, {required bool reduced}) {
    this.reduced = reduced;
    if (enabled == value) return;
    enabled = value;
    _ticker.stop();
    opacity = value ? 1 : 0;
    if (value && !floating) _startTicker();
    notifyListeners();
  }

  void activity() {
    _idle = 0;
    if (enabled) opacity = 1;
    notifyListeners();
  }

  void move(Rect target, Size viewport, {required bool snap}) {
    if (floating) {
      _target = target;
      rect = target;
      _movement = 100;
      return;
    }
    if (_target == target) {
      if (snap && rect != target) {
        rect = target;
        _movement = 100;
        notifyListeners();
      }
      return;
    }
    final bounds = Offset.zero & viewport;
    final old = rect;
    final animate =
        enabled &&
        !snap &&
        old != null &&
        bounds.contains(old.topLeft) &&
        bounds.contains(old.bottomRight) &&
        bounds.contains(target.topLeft) &&
        bounds.contains(target.bottomRight) &&
        (target.center - old.center).distance <= viewport.height;
    _from = old;
    _target = target;
    _movement = animate ? 0 : 100;
    if (!animate) rect = target;
    activity();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}

class _CaretPainter extends CustomPainter {
  _CaretPainter(this.motion, this.style, this.dpr) : super(repaint: motion);
  final _CaretMotion motion;
  final TiptapEditorStyle style;
  final double dpr;
  @override
  void paint(Canvas canvas, Size size) {
    final floating = motion.floatingRect;
    final rect = floating ?? motion.rect;
    final opacity = floating == null ? motion.opacity : 0.75;
    if ((floating == null && !motion.enabled) || rect == null || opacity == 0) {
      return;
    }
    double pixel(double n) => (n * dpr).roundToDouble() / dpr;
    final paintedRect =
        floating ??
        Rect.fromLTRB(
          pixel(rect.left),
          pixel(rect.top),
          pixel(rect.right),
          pixel(rect.bottom),
        );
    if (floating != null) {
      canvas.save();
      canvas.clipRect(Offset.zero & size);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          floating.shift(const Offset(0, 1)),
          Radius.circular(style.caretRadius),
        ),
        Paint()
          ..color = const Color(0x38000000)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(paintedRect, Radius.circular(style.caretRadius)),
      Paint()
        ..color = style.caretColor.withValues(
          alpha: style.caretColor.a * opacity,
        ),
    );
    if (floating != null) canvas.restore();
  }

  @override
  bool shouldRepaint(_CaretPainter old) =>
      old.style != style || old.dpr != dpr || old.motion != motion;
}
