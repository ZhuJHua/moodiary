import 'package:mui/mui.dart';

class EdgeFadeScroll extends StatefulWidget {
  final Widget child;

  const EdgeFadeScroll({super.key, required this.child});

  @override
  State<EdgeFadeScroll> createState() => _EdgeFadeScrollState();
}

class _EdgeFadeScrollState extends State<EdgeFadeScroll> {
  static const _fade = 28.0;

  bool _hiddenBefore = false;
  bool _hiddenAfter = false;

  void _update(ScrollMetrics m) {
    final before = m.pixels > m.minScrollExtent + 0.5;
    final after = m.pixels < m.maxScrollExtent - 0.5;
    if (before == _hiddenBefore && after == _hiddenAfter) return;
    setState(() {
      _hiddenBefore = before;
      _hiddenAfter = after;
    });
  }

  @override
  Widget build(BuildContext context) {
    final solid = context.theme.colors.text;
    final clear = solid.withValues(alpha: 0);
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (n) {
        _update(n.metrics);
        return false;
      },
      child: NotificationListener<ScrollUpdateNotification>(
        onNotification: (n) {
          _update(n.metrics);
          return false;
        },
        child: ShaderMask(
          blendMode: .dstIn,
          shaderCallback: (bounds) {
            final f = (_fade / bounds.width).clamp(0.0, 0.5);
            return LinearGradient(
              colors: [
                _hiddenBefore ? clear : solid,
                solid,
                solid,
                _hiddenAfter ? clear : solid,
              ],
              stops: [0, f, 1 - f, 1],
            ).createShader(bounds);
          },
          child: SingleChildScrollView(
            scrollDirection: .horizontal,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}
