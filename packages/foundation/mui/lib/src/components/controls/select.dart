import 'package:flutter/foundation.dart' show internal;
import 'package:mui/mui.dart';

/// Text-only on purpose; icons are reserved for command menus ([MMenu]).
class MSelectOption<T> {
  const MSelectOption({
    required this.value,
    required this.label,
    this.subtitle,
    this.enabled = true,
  });

  final T value;
  final String label;
  final String? subtitle;
  final bool enabled;
}

/// Returns the picked option, or `null` when dismissed.
@internal
Future<MSelectOption<T>?> openSelectMenu<T>({
  required BuildContext anchorContext,
  required T? value,
  required List<MSelectOption<T>> options,
}) {
  MSelectOption<T>? selected;
  for (final option in options) {
    if (option.value == value) {
      selected = option;
      break;
    }
  }
  MHaptics.selection(anchorContext);
  return MMenu.show<MSelectOption<T>>(
    anchorContext,
    alignEnd: true,
    selected: selected,
    entries: [
      for (final option in options)
        MMenuEntry<MSelectOption<T>>(
          value: option,
          label: option.label,
          subtitle: option.subtitle,
          enabled: option.enabled,
        ),
    ],
  );
}

class MSelect<T> extends StatefulWidget {
  const MSelect({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
    this.placeholder,
    this.semanticLabel,
  });

  final T? value;
  final List<MSelectOption<T>> options;
  final ValueChanged<T>? onChanged;
  final String? placeholder;
  final String? semanticLabel;

  @override
  State<MSelect<T>> createState() => _MSelectState<T>();
}

class _MSelectState<T> extends State<MSelect<T>> {
  bool _open = false;

  bool get _enabled =>
      widget.onChanged != null &&
      widget.options.any((option) => option.enabled);

  MSelectOption<T>? get _current {
    for (final option in widget.options) {
      if (option.value == widget.value) return option;
    }
    return null;
  }

  Future<void> _openMenu(BuildContext triggerContext) async {
    if (!_enabled || _open) return;
    setState(() => _open = true);
    MSelectOption<T>? picked;
    try {
      picked = await openSelectMenu<T>(
        anchorContext: triggerContext,
        value: widget.value,
        options: widget.options,
      );
    } finally {
      if (mounted) setState(() => _open = false);
    }
    if (!mounted || picked == null) return;
    final stillAllowed = widget.options.any(
      (option) => option.enabled && option.value == picked!.value,
    );
    if (stillAllowed && picked.value != widget.value) {
      widget.onChanged?.call(picked.value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final colors = theme.colors;
    final pointer = theme.density.mode == MuiDensityMode.pointer;
    final enabled = _enabled;
    final current = _current;
    final label = current?.label ?? widget.placeholder ?? '';

    final textColor = !enabled
        ? theme.disabledForeground
        : current == null
        ? colors.textMuted
        : colors.text;
    final chevronColor = enabled ? colors.textMuted : theme.disabledForeground;
    final height = theme.density.controlMd;
    final labelStyle =
        (pointer ? theme.typography.bodyMedium : theme.typography.bodyLarge)
            .withColor(textColor);

    return Builder(
      builder: (triggerContext) => Semantics(
        button: true,
        enabled: enabled,
        label: widget.semanticLabel,
        value: label,
        child: MInkWell(
          enabled: enabled,
          semanticButton: false,
          borderRadius: BorderRadius.circular(MuiRadius.forHeight(height)),
          backgroundColor: _open ? colors.fillHover : colors.fill,
          hoverColor: colors.fillHover,
          pressedColor: colors.fillPressed,
          onTap: enabled ? () => _openMenu(triggerContext) : null,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: height),
            child: Padding(
              padding: EdgeInsetsDirectional.fromSTEB(
                pointer ? 12 : 14,
                0,
                pointer ? 9 : 11,
                0,
              ),
              child: Row(
                mainAxisSize: .min,
                children: [
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: .ellipsis,
                      style: labelStyle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    LucideIcons.chevronsUpDown,
                    size: 14,
                    color: chevronColor,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
