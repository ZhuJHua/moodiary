import 'package:flutter/services.dart';
import 'package:mui/mui.dart';

const List<Color> kColorSwatches = [
  Color(0xFF0A0A0A),
  Color(0xFF525252),
  Color(0xFFA3A3A3),
  Color(0xFFA72126),
  Color(0xFFC2703A),
  Color(0xFFECD452),
  Color(0xFF4F794A),
  Color(0xFF2E59A7),
  Color(0xFF45465E),
];

class MSwatchRow extends StatefulWidget {
  final List<Color> swatches;
  final String Function(Color)? labelFor;
  final Color selected;
  final ValueChanged<Color> onSelected;
  final List<FocusNode>? focusNodes;
  final bool handleArrows;

  const MSwatchRow({
    super.key,
    this.swatches = kColorSwatches,
    this.labelFor,
    required this.selected,
    required this.onSelected,
    this.focusNodes,
    this.handleArrows = true,
  }) : assert(
         focusNodes == null || focusNodes.length == swatches.length,
         'focusNodes length must match swatches length',
       );

  @override
  State<MSwatchRow> createState() => _MSwatchRowState();
}

class _MSwatchRowState extends State<MSwatchRow> {
  final _localNodes = <FocusNode>[];

  List<FocusNode> get _nodes => widget.focusNodes ?? _localNodes;

  void _syncNodes() {
    final target = widget.focusNodes == null ? widget.swatches.length : 0;
    while (_localNodes.length < target) {
      _localNodes.add(FocusNode());
    }
    if (_localNodes.length > target) {
      final obsolete = _localNodes.sublist(target);
      _localNodes.length = target;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        for (final node in obsolete) {
          node.dispose();
        }
      });
    }
  }

  @override
  void initState() {
    super.initState();
    _syncNodes();
  }

  @override
  void didUpdateWidget(MSwatchRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.swatches.length != widget.swatches.length ||
        (oldWidget.focusNodes == null) != (widget.focusNodes == null)) {
      _syncNodes();
    }
  }

  @override
  void dispose() {
    for (final node in _localNodes) {
      node.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final swatches = widget.swatches;
    final selected = widget.selected;
    final density = context.theme.density;
    final pointer = density.mode == MuiDensityMode.pointer;
    final maxSize = pointer ? density.controlMd : density.hitTarget;
    final radius = BorderRadius.circular(MuiRadius.forHeight(maxSize));
    final nodes = _nodes;
    final row = Row(
      spacing: 8,
      children: [
        for (final (index, swatch) in swatches.indexed)
          Flexible(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxSize),
              child: Semantics(
                label: widget.labelFor?.call(swatch),
                selected: swatch.toARGB32() == selected.toARGB32(),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: DecoratedBox(
                    decoration: MuiShape.decoration(
                      color: swatch,
                      borderRadius: radius,
                    ),
                    child: MInkWell(
                      borderRadius: radius,
                      focusNode: nodes[index],
                      onTap: () {
                        if (swatch.toARGB32() != selected.toARGB32()) {
                          MHaptics.selection(context);
                        }
                        widget.onSelected(swatch);
                      },
                      child: swatch.toARGB32() == selected.toARGB32()
                          ? Icon(
                              LucideIcons.check,
                              size: 15,
                              color: MColors.readableOn(swatch),
                            )
                          : const SizedBox.expand(),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
    final child = Shortcuts(
      shortcuts: const {
        SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.numpadEnter): ActivateIntent(),
      },
      child: row,
    );
    if (!widget.handleArrows || nodes.isEmpty) return child;
    void move(int direction) {
      final current = nodes.indexWhere((node) => node.hasPrimaryFocus);
      if (current >= 0) {
        nodes[(current + direction) % nodes.length].requestFocus();
      }
    }

    final right = Directionality.of(context) == TextDirection.ltr ? 1 : -1;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () => move(-right),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () => move(right),
        const SingleActivator(LogicalKeyboardKey.arrowUp): () => move(-1),
        const SingleActivator(LogicalKeyboardKey.arrowDown): () => move(1),
      },
      child: child,
    );
  }
}
