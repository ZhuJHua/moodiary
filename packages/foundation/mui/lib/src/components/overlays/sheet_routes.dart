part of 'sheet.dart';

const double _handleHitSize = 48;
const double _handleHeight = 4;
const double _topGapWithoutHandle = 12;
const double _bottomSheetMaxWidth = 640;
const double _minFlingVelocity = 700;
const double _closeProgressThreshold = 0.5;

class _CenteredSheetRoute<T> extends RawDialogRoute<T> {
  _CenteredSheetRoute({
    required CapturedThemes themes,
    required MuiLocalizationsData labels,
    required super.barrierColor,
    required super.barrierDismissible,
    required this.style,
    required WidgetBuilder builder,
    required double width,
    required double? height,
    required EdgeInsets? dialogInsets,
  }) : super(
         requestFocus: true,
         traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
         barrierLabel: labels.modalBarrierDismissLabel,
         transitionDuration:
             style?.duration ?? const Duration(milliseconds: 150),
         transitionBuilder: (context, animation, _, child) {
           if (style == AnimationStyle.noAnimation ||
               MediaQuery.disableAnimationsOf(context)) {
             return child;
           }
           return FadeTransition(
             opacity: animation.drive(
               CurveTween(
                 curve: animation.status == AnimationStatus.reverse
                     ? style?.reverseCurve ?? Curves.easeIn
                     : style?.curve ?? Curves.easeOut,
               ),
             ),
             child: child,
           );
         },
         pageBuilder: (context, _, _) => themes.wrap(
           MPredictiveBack(
             child: ModalDialogShell(
               constraints: BoxConstraints.tightFor(
                 width: width,
                 height: height,
               ),
               margin: dialogInsets,
               semanticLabel: labels.dialogLabel,
               disableAnimations: style == AnimationStyle.noAnimation,
               child: Builder(builder: builder),
             ),
           ),
         ),
       );

  final AnimationStyle? style;

  @override
  Duration get reverseTransitionDuration =>
      style?.reverseDuration ?? transitionDuration;
}

class _BottomSheetRoute<T> extends PopupRoute<T> {
  _BottomSheetRoute({
    required this.themes,
    required this.labels,
    required this.barrierColor,
    required this.barrierDismissible,
    required this.style,
    required this.builder,
    required this.showHandle,
    required this.enableDrag,
  }) : super(
         requestFocus: true,
         traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
       );

  final CapturedThemes themes;
  final MuiLocalizationsData labels;
  final AnimationStyle? style;
  final WidgetBuilder builder;
  final bool showHandle, enableDrag;
  @override
  final Color barrierColor;
  @override
  final bool barrierDismissible;
  @override
  String get barrierLabel => labels.modalBarrierDismissLabel;
  @override
  Duration get transitionDuration =>
      style?.duration ?? const Duration(milliseconds: 250);
  @override
  Duration get reverseTransitionDuration =>
      style?.reverseDuration ?? const Duration(milliseconds: 200);

  bool _tracking = false;
  bool _closing = false;
  final panelKey = GlobalKey();

  bool get _canDrag => enableDrag && barrierDismissible;

  double get panelHeight => panelKey.currentContext?.size?.height ?? 0;

  void move(double delta) {
    if (!_canDrag || !isCurrent || _closing || popGestureInProgress) return;
    final height = panelHeight;
    if (height <= 0) return;
    _tracking = true;
    controller!.value -= delta / height;
  }

  void settle(double velocity) {
    if (!_tracking || !isCurrent || _closing) return;
    if (velocity > _minFlingVelocity ||
        controller!.value < _closeProgressThreshold) {
      dismiss();
    } else {
      restore();
    }
  }

  void restore() {
    if (!_tracking || !isCurrent || _closing || popGestureInProgress) return;
    controller!.forward().then((_) => _tracking = false);
  }

  Future<void> dismiss() async {
    if (!_canDrag || !isCurrent || _closing) return;
    _closing = true;
    await navigator!.maybePop();
    if (!isActive) return;
    _closing = false;
    restore();
  }

  @override
  void didPopNext(Route<dynamic> nextRoute) {
    super.didPopNext(nextRoute);
    restore();
  }

  @override
  Widget buildModalBarrier() => AnimatedModalBarrier(
    color: animation!.drive(
      ColorTween(
        begin: barrierColor.withValues(alpha: 0),
        end: barrierColor,
      ).chain(CurveTween(curve: barrierCurve)),
    ),
    dismissible: barrierDismissible,
    semanticsLabel: barrierLabel,
    semanticsOnTapHint: '${labels.close} ${labels.bottomSheetLabel}',
  );

  Widget _draggable(Widget child) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    excludeFromSemantics: true,
    onVerticalDragUpdate: (details) => move(details.primaryDelta!),
    onVerticalDragEnd: (details) => settle(details.primaryVelocity!),
    onVerticalDragCancel: restore,
    child: child,
  );

  Widget _buildHandle(BuildContext context) {
    return Semantics(
      button: true,
      label: labels.close,
      onTap: dismiss,
      child: SizedBox(
        width: _handleHitSize,
        height: _handleHitSize,
        child: Center(
          child: Container(
            width: 32,
            height: _handleHeight,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(2),
              color: context.theme.colors.textMuted,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPanel(BuildContext context) {
    final theme = context.theme;
    final media = MediaQuery.of(context);
    final content = Padding(
      padding: EdgeInsets.only(
        bottom: media.viewInsets.bottom > 0
            ? media.viewInsets.bottom
            : media.viewPadding.bottom,
      ),
      child: MediaQuery(
        data: media
            .removeViewInsets(removeBottom: true)
            .removeViewPadding(removeBottom: true),
        child: Builder(builder: builder),
      ),
    );
    final corners = BorderRadius.vertical(
      top: Radius.circular(theme.containerRadius(.modal)),
    );
    final panel = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: _bottomSheetMaxWidth),
      child: DecoratedBox(
        key: panelKey,
        decoration: MuiShape.decoration(
          color: theme.colors.raised,
          borderRadius: corners,
        ),
        child: MClip(
          borderRadius: corners,
          child: MuiRadiusScope(
            radius: corners,
            child: DefaultTextStyle(
              style: theme.typography.bodyMedium.text,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (showHandle && _canDrag)
                    _buildHandle(context)
                  else
                    const SizedBox(height: _topGapWithoutHandle),
                  Flexible(
                    child: SizedBox(width: double.infinity, child: content),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (!_canDrag) return panel;
    return _draggable(
      _SheetScrollHandoff(
        move: move,
        end: settle,
        cancel: restore,
        displacement: () => (1 - controller!.value) * panelHeight,
        child: panel,
      ),
    );
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    return themes.wrap(
      Builder(
        builder: (context) {
          final theme = context.theme;
          final entryCurve = style?.curve ?? theme.motion.enterCurve;
          return MPredictiveBack(
            route: this,
            renderCurve: entryCurve,
            child: DisplayFeatureSubScreen(
              child: SafeArea(
                bottom: false,
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: AnimatedBuilder(
                    animation: animation,
                    builder: (context, child) {
                      final curve = _tracking || popGestureInProgress
                          ? Curves.linear
                          : animation.status == AnimationStatus.reverse
                          ? style?.reverseCurve ?? theme.motion.exitCurve
                          : entryCurve;
                      return FractionalTranslation(
                        translation: Offset(
                          0,
                          1 - curve.transform(animation.value),
                        ),
                        child: child,
                      );
                    },
                    child: Semantics(
                      scopesRoute: true,
                      namesRoute: true,
                      explicitChildNodes: true,
                      label: labels.bottomSheetLabel,
                      child: Builder(builder: _buildPanel),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
