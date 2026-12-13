import 'package:mui/mui.dart';
import 'package:mui/src/components/controls/switch.dart' show MSwitchState;

class MFormSection extends StatelessWidget {
  final String label;

  final EdgeInsetsGeometry padding;

  const MFormSection(
    this.label, {
    super.key,
    this.padding = const EdgeInsetsDirectional.only(start: 4, top: 4),
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Text(
        label,
        style: context.theme.typography.labelMedium.emphasized.textMuted
            .copyWith(letterSpacing: 0.6),
      ),
    );
  }
}

class MSwitchField extends StatefulWidget {
  final String label;
  final bool value;
  final bool busy;
  final ValueChanged<bool>? onChanged;

  const MSwitchField({
    super.key,
    required this.label,
    required this.value,
    this.onChanged,
    this.busy = false,
  });

  @override
  State<MSwitchField> createState() => _MSwitchFieldState();
}

class _MSwitchFieldState extends State<MSwitchField> {
  final _switchKey = GlobalKey<MSwitchState>();

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final scheme = theme.colors;
    return MergeSemantics(
      child: MInkWell(
        borderRadius: BorderRadius.circular(
          MuiRadius.forHeight(theme.density.fieldMin),
        ),
        backgroundColor: scheme.fill,
        hoverColor: scheme.fillHover,
        pressedColor: scheme.fillPressed,
        semanticButton: false,
        enabled: !widget.busy,
        canRequestFocus: false,
        onTap: widget.busy || widget.onChanged == null
            ? null
            : () => _switchKey.currentState?.requestToggle(),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 6, 10, 6),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  widget.label,
                  style: context.theme.typography.bodyLarge.text,
                ),
              ),
              MSwitch(
                key: _switchKey,
                value: widget.value,
                busy: widget.busy,
                onChanged: widget.onChanged,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class MDangerRow extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback? onPressed;

  const MDangerRow({
    super.key,
    required this.label,
    this.icon = LucideIcons.trash2,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final scheme = theme.colors;
    return MInkWell(
      borderRadius: BorderRadius.circular(
        MuiRadius.forHeight(theme.density.fieldMin),
      ),
      backgroundColor: scheme.danger.subtle,
      hoverColor: scheme.danger.subtleHover,
      pressedColor: scheme.danger.subtlePressed,
      onTap: onPressed,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Row(
          mainAxisAlignment: .center,
          children: [
            Icon(icon, size: 16, color: scheme.danger.onSubtle),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                style: context
                    .theme
                    .typography
                    .labelLarge
                    .emphasized
                    .onDangerSubtle,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
