import 'package:mui/mui.dart';

class MFormSection extends StatelessWidget {
  final String label;

  const MFormSection(this.label, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const .only(left: 4, top: 4),
      child: Text(
        label,
        style: context.theme.typography.labelMedium.emphasized.primary.copyWith(
          letterSpacing: 0.6,
        ),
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
    final scheme = context.theme.colors;
    return MSurface(
      color: scheme.surfaceContainerHighest,
      radius: MuiRadius.md.topLeft.x,
      child: MergeSemantics(
        child: MInkWell(
          semanticButton: false,
          enabled: !widget.busy,
          canRequestFocus: false,
          onTap: widget.busy || widget.onChanged == null
              ? null
              : () => _switchKey.currentState?.requestToggle(),
          child: Padding(
            padding: const .fromLTRB(16, 6, 10, 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    widget.label,
                    style: context.theme.typography.bodyLarge.onSurface,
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
    final scheme = context.theme.colors;
    return MSurface(
      color: scheme.error.withValues(alpha: 0.08),
      radius: MuiRadius.md.topLeft.x,
      child: MInkWell(
        onTap: onPressed,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(
            mainAxisAlignment: .center,
            children: [
              Icon(icon, size: 16, color: scheme.error),
              const SizedBox(width: 8),
              Text(
                label,
                style: context.theme.typography.labelLarge.emphasized.error,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
