import 'package:moodiary_components/moodiary_components.dart';

class EdgeFadeScroll extends StatefulWidget {
  final Widget child;

  const EdgeFadeScroll({super.key, required this.child});

  @override
  State<EdgeFadeScroll> createState() => _EdgeFadeScrollState();
}

class _EdgeFadeScrollState extends State<EdgeFadeScroll> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => EdgeFade(
    controller: _scroll,
    child: SingleChildScrollView(
      controller: _scroll,
      scrollDirection: .horizontal,
      child: widget.child,
    ),
  );
}
