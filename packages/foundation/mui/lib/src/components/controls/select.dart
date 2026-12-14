import 'package:flutter/foundation.dart' show internal;
import 'package:mui/mui.dart';

/// A single option presented by [MSelect] or [MListTile.select].
///
/// Value pickers are intentionally text-only; icons are reserved for command
/// menus ([MMenu]).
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

/// Visual presentation of an [MSelect] trigger.
enum MSelectVariant {
  /// Compact rounded trigger with soft fill and up/down chevrons.
  filled,

  /// Quiet borderless trigger with muted label and up/down chevrons,
  /// suited for list rows and inline headers.
  inline,
}

/// Opens an anchored single-choice menu for a snapshot of [options] and
/// returns the picked option, or `null` when dismissed.
@internal
Future<MSelectOption<T>?> openSelectMenu<T>({
  required BuildContext anchorContext,
  required T? value,
  required List<MSelectOption<T>> options,
  bool alignEnd = true,
}) async {
  if (options.isEmpty) return null;
  final snapshot = List<MSelectOption<T>>.of(options);
  MSelectOption<T>? selected;
  for (final option in snapshot) {
    if (option.value == value) {
      selected = option;
      break;
    }
  }
  MHaptics.selection(anchorContext);
  return MMenu.show<MSelectOption<T>>(
    anchorContext,
    alignEnd: alignEnd,
    selected: selected,
    entries: [
      for (final option in snapshot)
        MMenuEntry<MSelectOption<T>>(
          value: option,
          label: option.label,
          subtitle: option.subtitle,
          enabled: option.enabled,
        ),
    ],
  );
}

/// Inline single-choice trigger that opens an anchored [MMenu].
class MSelect<T> extends StatefulWidget {
  const MSelect({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
    this.placeholder,
    this.variant = .filled,
    this.alignEnd = true,
    this.semanticLabel,
  });

  const MSelect.inline({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
    this.placeholder,
    this.alignEnd = true,
    this.semanticLabel,
  }) : variant = .inline;

  final T? value;
  final List<MSelectOption<T>> options;
  final ValueChanged<T>? onChanged;
  final String? placeholder;
  final MSelectVariant variant;
  final bool alignEnd;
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
        alignEnd: widget.alignEnd,
      );
    } finally {
      if (mounted) setState(() => _open = false);
    }
    if (!mounted || picked == null || !_enabled) return;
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
    final isInline = widget.variant == MSelectVariant.inline;

    final Color textColor;
    if (!enabled) {
      textColor = theme.disabledForeground;
    } else if (isInline || current == null) {
      textColor = colors.textMuted;
    } else {
      textColor = colors.text;
    }

    final Color chevronColor = enabled
        ? colors.textMuted
        : theme.disabledForeground;

    final double height = isInline
        ? (pointer ? theme.density.controlSm : theme.density.controlMd)
        : theme.density.controlMd;

    final labelStyle =
        (isInline
                ? theme.typography.bodyMedium
                : (pointer
                      ? theme.typography.bodyMedium
                      : theme.typography.bodyLarge))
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
          backgroundColor: isInline
              ? (_open ? colors.fill : MColors.transparent)
              : (_open ? colors.fillHover : colors.fill),
          hoverColor: isInline ? colors.fill : colors.fillHover,
          pressedColor: isInline ? colors.fillHover : colors.fillPressed,
          onTap: enabled ? () => _openMenu(triggerContext) : null,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: height),
            child: Padding(
              padding: isInline
                  ? const EdgeInsets.symmetric(horizontal: 6, vertical: 4)
                  : EdgeInsetsDirectional.fromSTEB(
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
                  SizedBox(width: isInline ? 4 : 6),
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
