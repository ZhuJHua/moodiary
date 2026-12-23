import 'dart:async' show unawaited;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:mui/mui.dart';

class MSplitter extends StatefulWidget {
  const MSplitter({
    super.key,
    required this.onDelta,
    required this.onReset,
    this.semanticLabel,
    this.semanticValue,
    this.semanticIncreasedValue,
    this.semanticDecreasedValue,
    this.reverseSemantics = false,
  });
  static const hitWidth = 20.0;
  static const _coreHitWidth = 8.0;
  static const keyboardStep = 8.0;
  static const _touchDevices = {
    PointerDeviceKind.touch,
    PointerDeviceKind.stylus,
    PointerDeviceKind.invertedStylus,
  };
  final ValueChanged<double> onDelta;
  final VoidCallback onReset;
  final String? semanticLabel;
  final String? semanticValue;
  final String? semanticIncreasedValue;
  final String? semanticDecreasedValue;
  final bool reverseSemantics;

  @override
  State<MSplitter> createState() => _MSplitterState();
}

class _MSplitterState extends State<MSplitter> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final colors = theme.colors;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final semanticStep = (rtl != widget.reverseSemantics)
        ? -MSplitter.keyboardStep
        : MSplitter.keyboardStep;
    final showFocusRing = _focused && MInputScope.focusVisibleOf(context);
    final value = widget.semanticValue;
    return Semantics(
      container: true,
      slider: true,
      enabled: true,
      label: widget.semanticLabel,
      value: value,
      increasedValue: value == null
          ? null
          : widget.semanticIncreasedValue ?? value,
      decreasedValue: value == null
          ? null
          : widget.semanticDecreasedValue ?? value,
      onIncrease: () => widget.onDelta(semanticStep),
      onDecrease: () => widget.onDelta(-semanticStep),
      child: Focus(
        onFocusChange: (value) => setState(() => _focused = value),
        onKeyEvent: (node, event) {
          if (event is KeyUpEvent) return KeyEventResult.ignored;
          final delta = switch (event.logicalKey) {
            LogicalKeyboardKey.arrowLeft => -MSplitter.keyboardStep,
            LogicalKeyboardKey.arrowRight => MSplitter.keyboardStep,
            _ => 0.0,
          };
          if (delta == 0) return KeyEventResult.ignored;
          widget.onDelta(delta);
          return KeyEventResult.handled;
        },
        child: SizedBox(
          width: MSplitter.hitWidth,
          height: double.infinity,
          child: RawGestureDetector(
            behavior: HitTestBehavior.translucent,
            excludeFromSemantics: true,
            gestures: {
              HorizontalDragGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<
                    HorizontalDragGestureRecognizer
                  >(
                    () => HorizontalDragGestureRecognizer(
                      debugOwner: this,
                      supportedDevices: MSplitter._touchDevices,
                    ),
                    (recognizer) {
                      recognizer
                        ..dragStartBehavior = DragStartBehavior.down
                        ..onUpdate = (details) =>
                            widget.onDelta(details.delta.dx);
                    },
                  ),
            },
            child: Center(
              child: MouseRegion(
                cursor: SystemMouseCursors.resizeColumn,
                onEnter: (_) => setState(() => _hovered = true),
                onExit: (_) => setState(() => _hovered = false),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  dragStartBehavior: DragStartBehavior.down,
                  onHorizontalDragUpdate: (details) =>
                      widget.onDelta(details.delta.dx),
                  onDoubleTap: widget.onReset,
                  child: SizedBox(
                    width: MSplitter._coreHitWidth,
                    height: double.infinity,
                    child: DecoratedBox(
                      decoration: showFocusRing
                          ? BoxDecoration(
                              borderRadius: BorderRadius.circular(
                                MSplitter._coreHitWidth / 2,
                              ),
                              border: Border.all(
                                color: colors.focus,
                                width: theme.borders.focusRing,
                              ),
                            )
                          : const BoxDecoration(),
                      child: Center(
                        child: Container(
                          width: MDivider.strokeOf(context),
                          color: showFocusRing
                              ? colors.focus
                              : _hovered || _focused
                              ? colors.border
                              : MDivider.colorOf(context),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum MSinglePane { list, detail }

class MListDetail extends StatefulWidget {
  static const _defaultMinListWidth = 280.0;
  static const _defaultMinDetailWidth = 400.0;
  static bool fitsWidth(
    double width, {
    double minListWidth = _defaultMinListWidth,
    double minDetailWidth = _defaultMinDetailWidth,
  }) => width >= minListWidth + minDetailWidth;

  const MListDetail({
    super.key,
    required this.list,
    required this.detail,
    this.listWidth,
    this.defaultListWidth,
    this.minListWidth = _defaultMinListWidth,
    this.hideList = false,
    this.maxListWidth = double.infinity,
    this.minDetailWidth = _defaultMinDetailWidth,
    this.onListWidthChanged,
    this.onNeedsCompact,
    this.singlePane = MSinglePane.list,
  }) : assert(minDetailWidth >= 0),
       assert(minListWidth > 0 && maxListWidth >= minListWidth),
       assert(
         defaultListWidth == null ||
             (defaultListWidth >= minListWidth &&
                 defaultListWidth <= maxListWidth),
       );
  final Widget list;
  final Widget detail;
  final double? listWidth, defaultListWidth;
  final double minListWidth, maxListWidth;
  final bool hideList;
  final double minDetailWidth;
  final ValueChanged<double>? onListWidthChanged;
  final VoidCallback? onNeedsCompact;
  final MSinglePane singlePane;

  @override
  State<MListDetail> createState() => _MListDetailState();
}

class _MListDetailState extends State<MListDetail>
    with SingleTickerProviderStateMixin {
  double? _preferred;
  bool _compactRequested = false;
  late final AnimationController _listController = AnimationController(
    vsync: this,
    value: widget.hideList ? 0.0 : 1.0,
  );

  bool get _disableAnimations =>
      context
          .getInheritedWidgetOfExactType<MediaQuery>()
          ?.data
          .disableAnimations ??
      false;

  void _animateList(bool show) {
    final target = show ? 1.0 : 0.0;
    if (_disableAnimations || _listController.value == target) {
      _listController.value = target;
      return;
    }
    unawaited(
      _listController.animateTo(
        target,
        duration: const Duration(milliseconds: 240),
        curve: const Cubic(0.22, 1.0, 0.36, 1.0),
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context) &&
        _listController.isAnimating) {
      _listController.value = widget.hideList ? 0.0 : 1.0;
    }
  }

  @override
  void didUpdateWidget(MListDetail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.listWidth != widget.listWidth) _preferred = null;
    if (oldWidget.hideList != widget.hideList) {
      _animateList(!widget.hideList);
    }
  }

  @override
  void dispose() {
    _listController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final defaultWidth =
        widget.defaultListWidth ??
        (MWindowClass.of(context).isAtLeast(MWindowClass.large)
            ? 360.0
            : 320.0);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return LayoutBuilder(
      builder: (context, constraints) {
        final maximum = (constraints.maxWidth - widget.minDetailWidth).clamp(
          0.0,
          widget.maxListWidth,
        );
        final fits = MListDetail.fitsWidth(
          constraints.maxWidth,
          minListWidth: widget.minListWidth,
          minDetailWidth: widget.minDetailWidth,
        );
        final requestCompact =
            !fits && !_compactRequested && widget.onNeedsCompact != null;
        if (requestCompact) {
          _compactRequested = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _compactRequested) {
              widget.onNeedsCompact?.call();
              setState(() {});
            }
          });
        } else if (fits) {
          _compactRequested = false;
        }
        double currentWidth() =>
            (_preferred ?? widget.listWidth ?? defaultWidth).clamp(
              widget.minListWidth,
              maximum,
            );
        void resize(double value) {
          final next = value.clamp(widget.minListWidth, maximum);
          if (next == currentWidth()) return;
          setState(() => _preferred = next);
          widget.onListWidthChanged?.call(next);
        }

        String? percentOf(double value) => constraints.maxWidth > 0
            ? '${(value.clamp(widget.minListWidth, maximum) / constraints.maxWidth * 100).round()}%'
            : null;
        final dividerStroke = MDivider.strokeOf(context);
        return AnimatedBuilder(
          animation: _listController,
          builder: (context, _) {
            final fullListWidth = fits ? currentWidth() : constraints.maxWidth;
            final fraction = fits
                ? _listController.value
                : (widget.hideList ? 0.0 : 1.0);
            final animatingSplit = fits && fraction > 0.0 && fraction < 1.0;
            final width = fits
                ? fullListWidth * fraction
                : (widget.hideList ? 0.0 : constraints.maxWidth);
            final listHiddenSettled = widget.hideList && fraction == 0.0;
            final listOffstage =
                listHiddenSettled ||
                (!fits && widget.singlePane != MSinglePane.list);
            final detailOffstage =
                !widget.hideList &&
                !fits &&
                widget.singlePane != MSinglePane.detail;

            Widget listBody = FocusTraversalGroup(child: widget.list);
            if (animatingSplit) {
              listBody = IgnorePointer(
                ignoring: widget.hideList,
                child: ExcludeSemantics(
                  excluding: widget.hideList,
                  child: ClipRect(
                    child: OverflowBox(
                      alignment: AlignmentDirectional.centerEnd,
                      minWidth: fullListWidth,
                      maxWidth: fullListWidth,
                      child: listBody,
                    ),
                  ),
                ),
              );
            }

            return Stack(
              fit: StackFit.expand,
              children: [
                if (fits ||
                    requestCompact ||
                    widget.singlePane == MSinglePane.list)
                  PositionedDirectional(
                    key: const ValueKey(MSinglePane.list),
                    start: 0,
                    top: 0,
                    bottom: 0,
                    width: listHiddenSettled ? widget.minListWidth : width,
                    child: Offstage(
                      offstage: listOffstage,
                      child: ExcludeFocus(
                        excluding: listOffstage || widget.hideList,
                        child: listBody,
                      ),
                    ),
                  ),
                if (fits ||
                    widget.hideList ||
                    requestCompact ||
                    widget.singlePane == MSinglePane.detail)
                  PositionedDirectional(
                    key: const ValueKey(MSinglePane.detail),
                    start: fits ? width : 0,
                    end: 0,
                    top: 0,
                    bottom: 0,
                    child: Offstage(
                      offstage: detailOffstage,
                      child: ExcludeFocus(
                        excluding: detailOffstage,
                        child: FocusTraversalGroup(child: widget.detail),
                      ),
                    ),
                  ),
                if (fits && !widget.hideList && !animatingSplit)
                  PositionedDirectional(
                    start: width - MSplitter.hitWidth / 2,
                    top: 0,
                    bottom: 0,
                    child: MSplitter(
                      semanticValue: percentOf(width),
                      semanticIncreasedValue: percentOf(
                        width + MSplitter.keyboardStep,
                      ),
                      semanticDecreasedValue: percentOf(
                        width - MSplitter.keyboardStep,
                      ),
                      onDelta: (delta) =>
                          resize(currentWidth() + (rtl ? -delta : delta)),
                      onReset: () => resize(defaultWidth),
                    ),
                  )
                else if (animatingSplit)
                  PositionedDirectional(
                    start: width - dividerStroke,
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
