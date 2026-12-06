import 'package:mui/mui.dart';

class MSelectionArea extends StatelessWidget {
  const MSelectionArea({super.key, required this.child});

  static final _touchControls = MTextSelectionControls();
  static final _desktopControls = _DesktopSelectionControls();

  final Widget child;

  @override
  Widget build(BuildContext context) => DefaultSelectionStyle.merge(
    selectionColor: context.theme.colors.primary.withValues(alpha: .28),
    child: SelectableRegion(
      selectionControls: switch (context.theme.platform) {
        .macOS || .windows || .linux => _desktopControls,
        _ => _touchControls,
      },
      magnifierConfiguration: mTextMagnifierConfiguration,
      contextMenuBuilder: (_, state) => MTextSelectionMenu.selectable(state),
      child: child,
    ),
  );
}

class _DesktopSelectionControls extends EmptyTextSelectionControls
    with TextSelectionHandleControls {}
