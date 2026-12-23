import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:mui/mui.dart';

class DesktopFontSettingsPage extends ConsumerWidget {
  const DesktopFontSettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(kvValueProvider(MoodiaryKVs.customFont));
    final fonts = ref.watch(fontControllerProvider);
    final controller = ref.read(fontControllerProvider.notifier);
    return DesktopSettingsPage(
      title: context.l10n.app.fontStyle,
      parents: [context.l10n.app.settingsAppearance],
      slivers: [
        MSliverSettingGroup(
          first: true,
          title: context.l10n.app.fontTitle,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: GridView.count(
                primary: false,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 4,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                mainAxisExtent: 86,
                children: [
                  _FontCell(
                    label: context.l10n.app.fontSystem,
                    selected: current.isEmpty,
                    onPressed: () => controller.setActive(null),
                  ),
                  for (final font in fonts.value ?? const <Font>[])
                    _FontCell(
                      label: font.fontFamily,
                      font: font,
                      selected: current == font.fontFamily,
                      onPressed: () => controller.setActive(font),
                      onDelete: () => _confirmDelete(context, ref, font),
                    ),
                  _FontCell(
                    label: context.l10n.app.fontAdd,
                    add: true,
                    onPressed: () async {
                      final error = await controller.addFont();
                      if (error != null && error.isNotEmpty) {
                        toast.error(message: error);
                      }
                    },
                  ),
                ],
              ),
            ),
            if (fonts.hasError) Text(context.l10n.common.loadFailed),
          ],
        ),
        MSliverSettingGroup(
          title: context.l10n.app.fontPreview,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: _Preview(fontFamily: current),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    Font font,
  ) async {
    final ok = await MAlert.confirm(
      context,
      title: l10n.app.fontDeleteTitle,
      message: l10n.app.fontDeleteMessage(name: font.fontFamily),
      confirmLabel: l10n.common.delete,
      isDestructive: true,
    );
    if (!ok || !context.mounted) return;
    await ref.read(fontControllerProvider.notifier).removeFont(font);
  }
}

class _FontCell extends StatefulWidget {
  const _FontCell({
    required this.label,
    required this.onPressed,
    this.selected = false,
    this.add = false,
    this.font,
    this.onDelete,
  });
  final String label;
  final bool selected, add;
  final Font? font;
  final VoidCallback onPressed;
  final VoidCallback? onDelete;

  @override
  State<_FontCell> createState() => _FontCellState();
}

class _FontCellState extends State<_FontCell> {
  bool hovered = false;
  bool focused = false;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final colors = theme.colors;
    final type = theme.typography;
    return Focus(
      canRequestFocus: false,
      onFocusChange: (v) => setState(() => focused = v),
      child: MouseRegion(
        onEnter: (_) => setState(() => hovered = true),
        onExit: (_) => setState(() => hovered = false),
        child: Semantics(
          selected: widget.selected,
          child: MInkWell(
            borderRadius: theme.containerBorderRadius(.group),
            backgroundColor: widget.selected
                ? colors.selected
                : colors.fillSubtle,
            hoverColor: widget.selected ? colors.selected : colors.fill,
            onTap: widget.onPressed,
            onSecondaryTapAt: widget.onDelete == null
                ? null
                : (point) => MMenu.showAt(
                    context,
                    point,
                    entries: [
                      MMenuEntry(
                        value: widget.font,
                        label: context.l10n.app.fontDeleteTitle,
                        icon: LucideIcons.trash2,
                        isDestructive: true,
                        onSelected: widget.onDelete,
                      ),
                    ],
                  ),
            child: Stack(
              children: [
                Center(
                  child: Column(
                    mainAxisSize: .min,
                    spacing: 6,
                    children: [
                      if (widget.add)
                        Icon(LucideIcons.plus, color: colors.textMuted)
                      else
                        Text(
                          'Aa',
                          style: type.headlineLarge.text.copyWith(
                            fontFamily: widget.font?.fontFamily,
                          ),
                        ),
                      Text(
                        widget.label,
                        style: widget.selected
                            ? type.bodySmall.emphasized.onSelected
                            : type.bodySmall.text,
                        maxLines: 1,
                        overflow: .ellipsis,
                      ),
                    ],
                  ),
                ),
                if (widget.font != null)
                  Positioned(
                    right: 6,
                    top: 6,
                    child: (hovered || focused)
                        ? MIconButton(
                            diameter: 22,
                            tooltip: context.l10n.app.fontDeleteTitle,
                            icon: const Icon(LucideIcons.trash2, size: 14),
                            onPressed: widget.onDelete,
                          )
                        : widget.font!.fontWghtAxisMap.isNotEmpty
                        ? MTag(
                            label: context.l10n.app.fontVariable,
                            tone: .inverse,
                          )
                        : const SizedBox.shrink(),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Preview extends StatelessWidget {
  final String fontFamily;

  const _Preview({required this.fontFamily});

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final family = fontFamily.isEmpty ? null : fontFamily;
    final font = MuiFontConfig(family: family, wghtAxis: theme.font.wghtAxis);
    final typography = theme.typography.copyWith(font: font);
    return Column(
      crossAxisAlignment: .start,
      children: [
        Text(
          context.l10n.app.fontPreviewTitle,
          style: typography.headlineSmall.emphasized.text,
        ),
        const SizedBox(height: 8),
        Text(context.l10n.app.fontSample, style: typography.bodyLarge.text),
      ],
    );
  }
}
