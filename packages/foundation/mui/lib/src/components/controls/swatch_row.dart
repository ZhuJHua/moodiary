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

/// A full-width multi-row grid of uniform square color swatches.
class MSwatchGrid extends StatefulWidget {
  const MSwatchGrid({
    super.key,
    required this.swatches,
    required this.selected,
    required this.onSelected,
    this.labelFor,
    this.maxSwatchSize,
    this.selectionRing = false,
    this.spacing = 10,
  });

  final List<Color> swatches;
  final Color selected;
  final ValueChanged<Color> onSelected;
  final String Function(Color)? labelFor;
  final double? maxSwatchSize;
  final bool selectionRing;
  final double spacing;

  @override
  State<MSwatchGrid> createState() => _MSwatchGridState();
}

class _MSwatchGridState extends State<MSwatchGrid> {
  final _nodes = <FocusNode>[];

  void _syncNodes() {
    final target = widget.swatches.length;
    while (_nodes.length < target) {
      _nodes.add(FocusNode());
    }
    if (_nodes.length > target) {
      final obsolete = _nodes.sublist(target);
      _nodes.length = target;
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
  void didUpdateWidget(covariant MSwatchGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.swatches.length != widget.swatches.length) {
      _syncNodes();
    }
  }

  @override
  void dispose() {
    for (final node in _nodes) {
      node.dispose();
    }
    super.dispose();
  }

  void _focus(int index) {
    final node = _nodes[index];
    node.requestFocus();
    if (node.context case final ctx?) {
      Scrollable.ensureVisible(ctx);
    }
  }

  void _moveHorizontal(int delta) {
    final current = _nodes.indexWhere((node) => node.hasPrimaryFocus);
    if (current < 0 || _nodes.isEmpty) return;
    _focus((current + delta) % _nodes.length);
  }

  void _moveVertical(int rowDelta, int columns) {
    final current = _nodes.indexWhere((node) => node.hasPrimaryFocus);
    if (current < 0 || _nodes.isEmpty) return;
    final total = _nodes.length;
    final next = current + rowDelta * columns;
    if (next >= 0 && next < total) {
      _focus(next);
    } else if (rowDelta > 0 && current ~/ columns < (total - 1) ~/ columns) {
      _focus(total - 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final swatches = widget.swatches;
    if (swatches.isEmpty) return const SizedBox.shrink();
    final density = context.theme.density;
    final pointer = density.mode == MuiDensityMode.pointer;
    final maxExtent = widget.maxSwatchSize ?? (pointer ? 44.0 : 56.0);
    final spacing = widget.spacing;
    final selectedArgb = widget.selected.toARGB32();
    final right = Directionality.of(context) == TextDirection.ltr ? 1 : -1;

    return LayoutBuilder(
      builder: (context, constraints) {
        final usableWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : maxExtent * swatches.length + spacing * (swatches.length - 1);
        final columns = ((usableWidth + spacing) / (maxExtent + spacing))
            .ceil()
            .clamp(1, swatches.length);
        final tileSize = (usableWidth - spacing * (columns - 1)) / columns;
        final radius = BorderRadius.circular(MuiRadius.forHeight(tileSize));

        Widget grid = GridView.builder(
          shrinkWrap: true,
          primary: false,
          physics: constraints.hasBoundedHeight
              ? null
              : const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          itemCount: swatches.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: spacing,
            crossAxisSpacing: spacing,
            childAspectRatio: 1,
          ),
          itemBuilder: (context, index) {
            final swatch = swatches[index];
            final isSelected = swatch.toARGB32() == selectedArgb;
            return Semantics(
              label: widget.labelFor?.call(swatch),
              selected: isSelected,
              child: DecoratedBox(
                decoration: MuiShape.decoration(
                  color: swatch,
                  side: isSelected && widget.selectionRing
                      ? BorderSide(color: context.theme.colors.text, width: 2)
                      : BorderSide.none,
                  borderRadius: radius,
                ),
                child: MInkWell(
                  borderRadius: radius,
                  focusNode: _nodes[index],
                  onTap: () {
                    if (!isSelected) MHaptics.selection(context);
                    widget.onSelected(swatch);
                  },
                  child: isSelected
                      ? Icon(
                          LucideIcons.check,
                          size: pointer ? 15 : 18,
                          color: MColors.readableOn(swatch),
                        )
                      : const SizedBox.expand(),
                ),
              ),
            );
          },
        );
        if (!constraints.maxWidth.isFinite) {
          grid = SizedBox(width: usableWidth, child: grid);
        }

        return Shortcuts(
          shortcuts: const {
            SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
            SingleActivator(LogicalKeyboardKey.numpadEnter): ActivateIntent(),
          },
          child: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
                  _moveHorizontal(-right),
              const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
                  _moveHorizontal(right),
              const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
                  _moveVertical(-1, columns),
              const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
                  _moveVertical(1, columns),
              const SingleActivator(LogicalKeyboardKey.home): () => _focus(0),
              const SingleActivator(LogicalKeyboardKey.end): () =>
                  _focus(_nodes.length - 1),
            },
            child: grid,
          ),
        );
      },
    );
  }
}
