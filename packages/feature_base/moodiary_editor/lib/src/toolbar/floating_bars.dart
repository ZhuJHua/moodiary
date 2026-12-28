import 'dart:async';
import 'dart:math';

import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:mui/mui.dart';

import '../editor/editor_widget.dart' show DiaryLinkPreview;
import 'editor_state.dart';
import 'toolbar_button.dart';

const _minPercent = 25;
const _maxPercent = 100;
const _widthPercents = [_minPercent, 50, 75, _maxPercent];

class FloatingCard extends StatelessWidget {
  final EdgeInsetsGeometry padding;
  final Widget child;

  const FloatingCard({super.key, required this.padding, required this.child});

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final radius = theme.containerBorderRadius(.group);
    return ExcludeFocus(
      child: DecoratedBox(
        decoration: MuiShape.decoration(
          color: theme.colors.raised,
          borderRadius: radius,
          shadows: theme.elevations.low,
        ),
        child: MClip(
          borderRadius: radius,
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: MuiShape.decoration(
              borderRadius: radius,
              side: BorderSide(color: theme.colors.border),
            ),
            child: MuiRadiusScope(
              radius: radius,
              child: Padding(padding: padding, child: child),
            ),
          ),
        ),
      ),
    );
  }
}

class PopoverHeader extends StatelessWidget {
  final String title;
  final String value;

  const PopoverHeader({super.key, required this.title, required this.value});

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final role = context.theme.typography.labelLarge;
    return Row(
      children: [
        Expanded(child: Text(title, style: role.withColor(colors.text))),
        Expanded(
          child: Text(
            value,
            textAlign: .end,
            style: role.withColor(colors.textMuted).tabular,
          ),
        ),
      ],
    );
  }
}

class LinkBar extends StatelessWidget {
  final String href;
  final VoidCallback onOpen;
  final VoidCallback onCopy;
  final VoidCallback onEdit;
  final VoidCallback onRemove;

  const LinkBar({
    super.key,
    required this.href,
    required this.onOpen,
    required this.onCopy,
    required this.onEdit,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.l10n.editor.toolbar;
    final colors = context.theme.colors;
    const buttonInset = 4.0;
    return FloatingCard(
      padding: const .only(left: 12, right: buttonInset),
      child: Builder(
        builder: (context) {
          final outer =
              MuiRadius.of(context) ??
              context.theme.containerBorderRadius(.group);
          final buttonRadius = MuiRadius.inside(outer, buttonInset);
          return SizedBox(
            height: 44,
            child: Row(
              spacing: 4,
              children: [
                Icon(LucideIcons.link, size: 18, color: colors.textMuted),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    href.replaceFirst(RegExp(r'^[a-zA-Z][\w+.-]*://'), ''),
                    maxLines: 1,
                    overflow: .ellipsis,
                    style: context.theme.typography.bodyMedium.textMuted,
                  ),
                ),
                ToolbarIconButton(
                  icon: LucideIcons.externalLink,
                  tooltip: t.openLink,
                  borderRadius: buttonRadius,
                  onTap: onOpen,
                ),
                ToolbarIconButton(
                  icon: LucideIcons.copy,
                  tooltip: t.copyLink,
                  borderRadius: buttonRadius,
                  onTap: onCopy,
                ),
                ToolbarIconButton(
                  icon: LucideIcons.pencil,
                  tooltip: t.editLink,
                  borderRadius: buttonRadius,
                  onTap: onEdit,
                ),
                ToolbarIconButton(
                  icon: LucideIcons.unlink,
                  tooltip: t.removeLink,
                  borderRadius: buttonRadius,
                  onTap: onRemove,
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class DiaryLinkBar extends StatefulWidget {
  final EditorDiaryLink link;
  final Future<DiaryLinkPreview?> Function(String id)? onPreview;
  final VoidCallback onOpen;

  const DiaryLinkBar({
    super.key,
    required this.link,
    required this.onPreview,
    required this.onOpen,
  });

  @override
  State<DiaryLinkBar> createState() => _DiaryLinkBarState();
}

class _DiaryLinkBarState extends State<DiaryLinkBar> {
  String? _date;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void didUpdateWidget(DiaryLinkBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.link.id == widget.link.id) return;
    _date = null;
    unawaited(_load());
  }

  Future<void> _load() async {
    final id = widget.link.id;
    final preview = await widget.onPreview?.call(id);
    if (mounted && id == widget.link.id) setState(() => _date = preview?.date);
  }

  @override
  Widget build(BuildContext context) {
    final typography = context.theme.typography;
    const buttonInset = 4.0;
    return FloatingCard(
      padding: const .only(left: 12, right: buttonInset),
      child: Builder(
        builder: (context) => SizedBox(
          height: 44,
          child: Row(
            spacing: 10,
            children: [
              Icon(
                LucideIcons.bookOpen,
                size: 18,
                color: context.theme.colors.textMuted,
              ),
              Expanded(
                child: Text(
                  widget.link.label,
                  maxLines: 1,
                  overflow: .ellipsis,
                  style: typography.bodyMedium.text,
                ),
              ),
              if (_date case final date?)
                Text(date, style: typography.bodySmall.textMuted.tabular),
              ToolbarIconButton(
                icon: LucideIcons.externalLink,
                tooltip: context.l10n.editor.toolbar.openLink,
                borderRadius: MuiRadius.inside(
                  MuiRadius.of(context) ??
                      context.theme.containerBorderRadius(.group),
                  buttonInset,
                ),
                onTap: widget.onOpen,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class WidthPicker extends StatefulWidget {
  final int? current;
  final ValueChanged<int> onPreview;
  final ValueChanged<int?> onPick;

  const WidthPicker({
    super.key,
    required this.current,
    required this.onPreview,
    required this.onPick,
  });

  @override
  State<WidthPicker> createState() => _WidthPickerState();
}

class _WidthPickerState extends State<WidthPicker> {
  int? _draft;
  bool _dragging = false;

  @override
  void didUpdateWidget(WidthPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.current == oldWidget.current) return;
    if (!_dragging) _draft = null;
  }

  static int _snap(double value) {
    final percent = value.round().clamp(_minPercent, _maxPercent);
    for (final stop in _widthPercents) {
      if ((percent - stop).abs() <= 3) return stop;
    }
    return percent;
  }

  void _pick(int? percent) {
    if (percent != widget.current) return widget.onPick(percent);
    if (_draft != null) setState(() => _draft = null);
  }

  void _show(int percent) {
    if (percent == _draft) return;
    setState(() => _draft = percent);
    widget.onPreview(percent);
  }

  void _preview(double value) => _show(_snap(value));

  void _release() {
    _dragging = false;
    if (_draft case final percent?) _pick(percent);
  }

  void _step(int delta) {
    _show(
      ((_draft ?? widget.current ?? _maxPercent) + delta).clamp(
        _minPercent,
        _maxPercent,
      ),
    );
    _release();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n.editor.toolbar;
    final typo = context.theme.typography;
    final colors = context.theme.colors;
    final shown = _draft ?? widget.current;
    Widget segment(int? percent) {
      final label = percent == null ? t.original : '$percent%';
      return MSegment(
        selected: shown == percent,
        onTap: () => _pick(percent),
        semanticLabel: percent == null ? t.originalSize : label,
        child: MSegmentText(label, style: typo.labelLarge.text),
      );
    }

    final slider = LayoutBuilder(
      builder: (context, constraints) {
        double at(Offset position) =>
            _minPercent +
            (position.dx / constraints.maxWidth).clamp(0.0, 1.0) *
                (_maxPercent - _minPercent);
        final value = shown ?? _maxPercent;
        return Semantics(
          slider: true,
          label: t.width,
          value: '$value%',
          increasedValue: '${min(value + 1, _maxPercent)}%',
          decreasedValue: '${max(value - 1, _minPercent)}%',
          onIncrease: () => _step(1),
          onDecrease: () => _step(-1),
          child: GestureDetector(
            excludeFromSemantics: true,
            behavior: .opaque,
            onTapUp: (d) {
              _preview(at(d.localPosition));
              _release();
            },
            onHorizontalDragStart: (d) {
              _dragging = true;
              _preview(at(d.localPosition));
            },
            onHorizontalDragUpdate: (d) => _preview(at(d.localPosition)),
            onHorizontalDragEnd: (_) => _release(),
            onHorizontalDragCancel: _release,
            child: SizedBox(
              height: 40,
              child: Center(
                child: MSlider.compact(
                  value: value.toDouble(),
                  min: _minPercent.toDouble(),
                  max: _maxPercent.toDouble(),
                ),
              ),
            ),
          ),
        );
      },
    );

    return FloatingCard(
      padding: const .all(16),
      child: Column(
        mainAxisSize: .min,
        crossAxisAlignment: .stretch,
        children: [
          PopoverHeader(
            title: t.width,
            value: shown == null ? t.originalSize : '$shown%',
          ),
          const SizedBox(height: 4),
          slider,
          const SizedBox(height: 6),
          SizedBox(
            height: 36,
            child: Row(
              spacing: 4,
              children: [
                for (final percent in [..._widthPercents, null])
                  Expanded(
                    child: DecoratedBox(
                      decoration: MuiShape.decoration(
                        color: colors.fillSubtle,
                        borderRadius: .circular(context.theme.radii.sm),
                      ),
                      child: segment(percent),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class TableMenuBar extends StatelessWidget {
  final VoidCallback onToggleHeader;
  final VoidCallback onDelete;

  const TableMenuBar({
    super.key,
    required this.onToggleHeader,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.l10n.editor.toolbar;
    const cardPadding = 4.0;
    return FloatingCard(
      padding: const .all(cardPadding),
      child: Builder(
        builder: (context) {
          final outer =
              MuiRadius.of(context) ??
              context.theme.containerBorderRadius(.group);
          final buttonRadius = MuiRadius.inside(outer, cardPadding);
          final theme = context.theme;
          final text = theme.colors.text;
          Widget action(IconData icon, String label, VoidCallback onTap) =>
              MInkWell(
                onTap: onTap,
                borderRadius: buttonRadius,
                child: Container(
                  height: 36,
                  padding: const .only(left: 10, right: 12),
                  child: Row(
                    mainAxisSize: .min,
                    spacing: 6,
                    children: [
                      Icon(icon, size: 16, color: text),
                      Text(
                        label,
                        style: theme.typography.labelLarge.withColor(text),
                      ),
                    ],
                  ),
                ),
              );
          return Row(
            mainAxisSize: .min,
            spacing: 4,
            children: [
              action(LucideIcons.panelTop, t.tableHeaderRow, onToggleHeader),
              action(LucideIcons.trash2, t.tableDelete, onDelete),
            ],
          );
        },
      ),
    );
  }
}
