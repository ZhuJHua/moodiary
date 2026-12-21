import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/services.dart';
import 'package:mui/mui.dart';

const double _kDialogCompactHorizontalMargin = 28;
const double _kDialogWideHorizontalMargin = 40;
const double _kDialogVerticalMargin = 24;

@internal
class ModalDialogShell extends StatelessWidget {
  const ModalDialogShell({
    super.key,
    required this.constraints,
    required this.semanticLabel,
    this.disableAnimations = false,
    this.margin,
    required this.child,
  });

  final BoxConstraints constraints;
  final String semanticLabel;
  final bool disableAnimations;
  final EdgeInsets? margin;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final insets = MediaQuery.viewInsetsOf(context);
    final horizontal = MWindowClass.of(context) == MWindowClass.compact
        ? _kDialogCompactHorizontalMargin
        : _kDialogWideHorizontalMargin;
    final reduceMotion =
        disableAnimations || MediaQuery.disableAnimationsOf(context);

    Widget content = child;
    if (context.theme.platform == TargetPlatform.macOS) {
      content = Shortcuts(
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.period, meta: true):
              DismissIntent(),
        },
        // Keep the local shortcut reachable before a control takes focus.
        child: FocusScope(autofocus: true, child: content),
      );
    }

    return SafeArea(
      child: AnimatedPadding(
        duration: reduceMotion ? Duration.zero : context.theme.motion.quick,
        curve: Curves.easeOut,
        padding:
            insets +
            (margin ??
                EdgeInsets.symmetric(
                  horizontal: horizontal,
                  vertical: _kDialogVerticalMargin,
                )),
        child: Builder(
          builder: (context) => MediaQuery.removeViewInsets(
            context: context,
            removeLeft: true,
            removeTop: true,
            removeRight: true,
            removeBottom: true,
            child: Center(
              child: ConstrainedBox(
                constraints: constraints,
                child: Semantics(
                  scopesRoute: true,
                  explicitChildNodes: true,
                  namesRoute: true,
                  label: semanticLabel,
                  child: MSurface.floating(
                    radius: context.theme.containerRadius(.modal),
                    child: Listener(
                      behavior: HitTestBehavior.opaque,
                      child: DefaultTextStyle(
                        style: context.theme.typography.bodyMedium.text,
                        child: content,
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
