import 'dart:async' show unawaited;
import 'dart:math' as math;

import 'package:mui/mui.dart';

import 'content_defaults.dart';

enum MDockedPaneSide { start, end }

class MDockedPane extends StatefulWidget {
  const MDockedPane({
    super.key,
    required this.child,
    required this.pane,
    this.side = MDockedPaneSide.end,
    this.width,
    this.defaultWidth,
    this.minWidth = defaultMinWidth,
    this.maxWidth = defaultMaxWidth,
    this.minContentWidth = defaultMinContentWidth,
    this.collapsed = false,
    this.resizable = true,
    this.backgroundColor,
    this.semanticLabel,
    this.onWidthChanged,
    this.onFitsChanged,
  }) : assert(minWidth > 0 && minWidth <= maxWidth),
       assert(maxWidth < double.infinity),
       assert(
         defaultWidth == null ||
             (defaultWidth >= minWidth && defaultWidth <= maxWidth),
       ),
       assert(width == null || (width > 0 && width < double.infinity)),
       assert(minContentWidth >= 0);

  static const defaultPaneWidth = 260.0;
  static const defaultMinWidth = 220.0;
  static const defaultMaxWidth = 380.0;
  static const defaultMinContentWidth = 400.0;

  static bool fitsWidth(
    double availableWidth, {
    double minWidth = defaultMinWidth,
    double minContentWidth = defaultMinContentWidth,
  }) => availableWidth >= minWidth + minContentWidth;

  final Widget child;
  final Widget pane;
  final MDockedPaneSide side;
  final double? width;
  final double? defaultWidth;
  final double minWidth;
  final double maxWidth;
  final double minContentWidth;
  final bool collapsed;
  final bool resizable;
  final Color? backgroundColor;
  final String? semanticLabel;
  final ValueChanged<double>? onWidthChanged;
  final ValueChanged<bool>? onFitsChanged;

  @override
  State<MDockedPane> createState() => _MDockedPaneState();
}

class _MDockedPaneState extends State<MDockedPane>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    value: widget.collapsed ? 0.0 : 1.0,
  );

  double? _preferred;
  bool _reduced = false;
  bool _fits = true;
  bool _latestFits = true;
  bool _pendingFitsSync = false;

  double get _resolvedDefaultWidth =>
      (widget.defaultWidth ?? MDockedPane.defaultPaneWidth).clamp(
        widget.minWidth,
        widget.maxWidth,
      );

  void _animateTo(bool open, {bool immediate = false}) {
    final target = open ? 1.0 : 0.0;
    final reduced =
        _reduced ||
        (context
                .getInheritedWidgetOfExactType<MediaQuery>()
                ?.data
                .disableAnimations ??
            false);
    if (reduced || immediate || _controller.value == target) {
      _controller.value = target;
      return;
    }
    final motion = context.theme.motion;
    unawaited(
      _controller.animateTo(
        target,
        duration: open ? motion.enter : motion.exit,
        curve: open ? motion.enterCurve : motion.exitCurve,
      ),
    );
  }

  void _scheduleFitsSync(bool fits, {bool forceNotify = false}) {
    _latestFits = fits;
    if (_pendingFitsSync && !forceNotify) return;
    _pendingFitsSync = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pendingFitsSync = false;
      if (!mounted) return;
      final next = _latestFits;
      final changed = next != _fits;
      _fits = next;
      if (!next) {
        _controller.value = 0.0;
      } else if (changed && !widget.collapsed) {
        _animateTo(true);
      }
      if (changed || forceNotify) {
        widget.onFitsChanged?.call(next);
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.disableAnimationsOf(context);
    if (_reduced && _controller.isAnimating) {
      _controller.value = (!widget.collapsed && _fits) ? 1.0 : 0.0;
    }
  }

  @override
  void didUpdateWidget(MDockedPane oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.width != widget.width) _preferred = null;
    if (oldWidget.collapsed != widget.collapsed) {
      if (_fits) {
        _animateTo(!widget.collapsed);
      } else {
        _controller.value = 0.0;
      }
    }
    if (oldWidget.onFitsChanged == null &&
        widget.onFitsChanged != null &&
        !_fits) {
      _scheduleFitsSync(false, forceNotify: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final start = widget.side == MDockedPaneSide.start;
    final onLeft = start != rtl;
    final dividerStroke = MDivider.strokeOf(context);
    final splitterLabel =
        widget.semanticLabel ??
        MuiLocalizations.of(context, allowFallback: true).resizePane;

    return LayoutBuilder(
      builder: (context, constraints) {
        final fits = MDockedPane.fitsWidth(
          constraints.maxWidth,
          minWidth: widget.minWidth,
          minContentWidth: widget.minContentWidth,
        );
        if (fits != _fits) _scheduleFitsSync(fits);

        final maxAvailable = constraints.maxWidth.isFinite
            ? constraints.maxWidth - widget.minContentWidth
            : widget.maxWidth;
        final maximum = math.min(widget.maxWidth, maxAvailable);
        final defaultWidth = _resolvedDefaultWidth;

        double currentWidth() => (_preferred ?? widget.width ?? defaultWidth)
            .clamp(widget.minWidth, maximum);

        final paneWidth = fits ? currentWidth() : defaultWidth;
        final effectiveOpen = fits && !widget.collapsed;

        void resize(double value) {
          if (!fits) return;
          final next = value.clamp(widget.minWidth, maximum);
          if (next == currentWidth()) return;
          setState(() => _preferred = next);
          widget.onWidthChanged?.call(next);
        }

        final hasFiniteWidth =
            constraints.maxWidth.isFinite && constraints.maxWidth > 0;
        String? percentOf(double value) => hasFiniteWidth
            ? '${(value.clamp(widget.minWidth, maximum) / constraints.maxWidth * 100).round()}%'
            : null;
        final paneSurface = Semantics(
          container: true,
          label: widget.semanticLabel,
          explicitChildNodes: true,
          child: FocusTraversalGroup(
            child: ColoredBox(
              color:
                  widget.backgroundColor ??
                  (context.theme.density.mode == .pointer
                      ? colors.background
                      : colors.fillSubtle),
              child: ContentDefaults(child: widget.pane),
            ),
          ),
        );
        final content = FocusTraversalGroup(child: widget.child);

        return AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final fraction = fits ? _controller.value : 0.0;
            final shownWidth = paneWidth * fraction;
            final showPane = shownWidth > 0;

            Widget? buildPane() {
              if (!showPane) return null;
              return PositionedDirectional(
                key: const ValueKey('docked_pane'),
                start: start ? 0 : null,
                end: start ? null : 0,
                top: 0,
                bottom: 0,
                width: shownWidth,
                child: IgnorePointer(
                  ignoring: !effectiveOpen,
                  child: ExcludeSemantics(
                    excluding: !effectiveOpen,
                    child: ExcludeFocus(
                      excluding: !effectiveOpen,
                      child: ClipRect(
                        child: OverflowBox(
                          alignment: start
                              ? AlignmentDirectional.centerEnd
                              : AlignmentDirectional.centerStart,
                          minWidth: paneWidth,
                          maxWidth: paneWidth,
                          child: paneSurface,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }

            final paneSlot = buildPane();

            return Stack(
              fit: StackFit.expand,
              children: [
                if (start) ?paneSlot,
                PositionedDirectional(
                  key: const ValueKey('docked_content'),
                  start: start ? shownWidth : 0,
                  end: start ? 0 : shownWidth,
                  top: 0,
                  bottom: 0,
                  child: content,
                ),
                if (!start) ?paneSlot,
                if (showPane && widget.resizable)
                  PositionedDirectional(
                    start: start ? shownWidth - MSplitter.hitWidth / 2 : null,
                    end: start ? null : shownWidth - MSplitter.hitWidth / 2,
                    top: 0,
                    bottom: 0,
                    child: IgnorePointer(
                      ignoring: !effectiveOpen,
                      child: ExcludeSemantics(
                        excluding: !effectiveOpen,
                        child: ExcludeFocus(
                          excluding: !effectiveOpen,
                          child: MSplitter(
                            semanticLabel: splitterLabel,
                            reverseSemantics: !start,
                            semanticValue: percentOf(paneWidth),
                            semanticIncreasedValue: percentOf(
                              paneWidth + MSplitter.keyboardStep,
                            ),
                            semanticDecreasedValue: percentOf(
                              paneWidth - MSplitter.keyboardStep,
                            ),
                            onDelta: (delta) => resize(
                              currentWidth() + (onLeft ? delta : -delta),
                            ),
                            onReset: () => resize(defaultWidth),
                          ),
                        ),
                      ),
                    ),
                  )
                else if (showPane)
                  PositionedDirectional(
                    start: start ? shownWidth - dividerStroke : null,
                    end: start ? null : shownWidth - dividerStroke,
                    top: 0,
                    bottom: 0,
                    child: const IgnorePointer(child: MDivider.vertical()),
                  ),
              ],
            );
          },
        );
      },
    );
  }
}
