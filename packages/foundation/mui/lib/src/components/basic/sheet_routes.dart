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
  }) : super(
         requestFocus: true,
         traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
         barrierLabel: labels.modalBarrierDismissLabel,
         transitionDuration:
             style?.duration ?? const Duration(milliseconds: 150),
         transitionBuilder: (context, animation, _, child) => FadeTransition(
           opacity: animation.drive(
             CurveTween(
               curve: animation.status == AnimationStatus.reverse
                   ? style?.reverseCurve ?? Curves.easeIn
                   : style?.curve ?? Curves.easeOut,
             ),
           ),
           child: child,
         ),
         pageBuilder: (context, _, _) => themes.wrap(
           Builder(
             builder: (context) {
               final insets = MediaQuery.viewInsetsOf(context);
               final panel = SizedBox(
                 width: width,
                 child: Semantics(
                   namesRoute: true,
                   explicitChildNodes: true,
                   label: labels.dialogLabel,
                   child: MSurface.outlined(
                     level: .raised,
                     borderWidth: context.theme.borders.hairline,
                     radius: context.theme.containerRadius(.modal),
                     child: DefaultTextStyle(
                       style: context.theme.typography.bodyMedium.text,
                       child: Padding(
                         padding: const EdgeInsets.only(top: _kPanelTopPadding),
                         child: Builder(builder: builder),
                       ),
                     ),
                   ),
                 ),
               );
               return MPredictiveBack(
                 child: SafeArea(
                   child: AnimatedPadding(
                     duration:
                         style == AnimationStyle.noAnimation ||
                             MediaQuery.disableAnimationsOf(context)
                         ? Duration.zero
                         : const Duration(milliseconds: 100),
                     padding:
                         insets +
                         const EdgeInsets.symmetric(
                           horizontal: 40,
                           vertical: 24,
                         ),
                     child: Builder(
                       builder: (context) => MediaQuery.removeViewInsets(
                         context: context,
                         removeLeft: true,
                         removeTop: true,
                         removeRight: true,
                         removeBottom: true,
                         child: Center(child: panel),
                       ),
                     ),
                   ),
                 ),
               );
             },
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

  double get panelHeight => panelKey.currentContext?.size?.height ?? 0;

  void move(double delta) {
    if (!isCurrent || _closing || popGestureInProgress) return;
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
    if (!isCurrent || _closing) return;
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
    final handle = Semantics(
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
    return enableDrag ? handle : _draggable(handle);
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
    final panel = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: _bottomSheetMaxWidth),
      child: ClipRRect(
        key: panelKey,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(theme.containerRadius(.modal)),
        ),
        child: ColoredBox(
          color: theme.colors.raised,
          child: DefaultTextStyle(
            style: theme.typography.bodyMedium.text,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (showHandle)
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
    );
    if (!enableDrag) return panel;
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
