import 'package:mui/mui.dart';

enum MWindowBarStatusTone { neutral, success, warning, danger, busy }

/// A compact window-bar action. Supply either a panel or a direct action.
/// The busy tone replaces [icon] with a spinner and uses tabular figures.
class MWindowBarStatusButton extends StatefulWidget {
  const MWindowBarStatusButton({
    super.key,
    required this.label,
    this.icon,
    this.tone = .neutral,
    this.semanticLabel,
    this.tooltip,
    this.iconOnly = false,
    this.popoverBuilder,
    this.onPressed,
  }) : assert(icon != null || tone == MWindowBarStatusTone.busy),
       assert((popoverBuilder == null) != (onPressed == null));

  final String label;
  final IconData? icon;
  final MWindowBarStatusTone tone;
  final String? semanticLabel;
  final String? tooltip;
  final bool iconOnly;
  final WidgetBuilder? popoverBuilder;
  final VoidCallback? onPressed;

  @override
  State<MWindowBarStatusButton> createState() => _MWindowBarStatusButtonState();
}

class _MWindowBarStatusButtonState extends State<MWindowBarStatusButton> {
  bool _open = false;

  Future<void> _activate() async {
    if (_open) return;
    MHaptics.light(context);
    final builder = widget.popoverBuilder;
    if (builder == null) {
      widget.onPressed!();
      return;
    }
    setState(() => _open = true);
    try {
      await MPopover.show<void>(
        context,
        anchor: MOverlayAnchor.widget(context),
        alignEnd: true,
        builder: (context) => SizedBox(
          width: 296,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: Builder(builder: builder),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _open = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const height = 28.0;
    final theme = context.theme;
    final colors = theme.colors;
    final busy = widget.tone == MWindowBarStatusTone.busy;
    final (iconColor, labelColor) = switch (widget.tone) {
      .neutral => (colors.textMuted, colors.textMuted),
      .success => (colors.success.text, colors.text),
      .warning => (colors.warning.text, colors.warning.text),
      .danger => (colors.danger.text, colors.danger.text),
      .busy => (colors.text, colors.text),
    };
    final button = Semantics(
      label: widget.semanticLabel ?? widget.label,
      expanded: widget.popoverBuilder == null ? null : _open,
      child: MInkWell(
        onTap: _activate,
        borderRadius: BorderRadius.circular(MuiRadius.forHeight(height)),
        backgroundColor: _open ? colors.fillHover : MColors.transparent,
        hoverColor: _open ? colors.fillHover : colors.fill,
        pressedColor: colors.fillHover,
        child: ExcludeSemantics(
          child: SizedBox(
            height: height,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                mainAxisSize: .min,
                spacing: 5,
                children: [
                  if (busy)
                    MSpinner(size: MSpinner.sm, color: iconColor)
                  else
                    Icon(widget.icon, size: 16, color: iconColor),
                  if (!widget.iconOnly)
                    Flexible(
                      child: Text(
                        widget.label,
                        maxLines: 1,
                        overflow: .ellipsis,
                        style: theme.typography.labelMedium
                            .withColor(labelColor)
                            .copyWith(
                              fontFeatures: busy
                                  ? const [.tabularFigures()]
                                  : null,
                            ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    final tooltip = widget.tooltip ?? (widget.iconOnly ? widget.label : null);
    return tooltip == null ? button : MTooltip(message: tooltip, child: button);
  }
}
