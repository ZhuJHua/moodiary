import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:mui/mui.dart';

import 'insert_item.dart';
import 'panel_parts.dart';

class MobileInsertPanel extends StatelessWidget {
  final bool inTable;
  final bool canTakePhoto;
  final ValueChanged<InsertItem> onInsert;

  const MobileInsertPanel({
    super.key,
    required this.inTable,
    required this.canTakePhoto,
    required this.onInsert,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final blocks = [
      for (final item in InsertItem.values)
        if (!item.media && !(inTable && item == .table)) item,
    ];
    return PanelScroll(
      top: 20,
      gap: 24,
      children: [
        _Section(
          title: l10n.editor.toolbar.mediaAndFiles,
          items: [
            for (final item in InsertItem.values)
              if (item.media && (item != .camera || canTakePhoto)) item,
          ],
          onInsert: onInsert,
        ),
        _Section(
          title: l10n.editor.toolbar.blocks,
          items: blocks,
          onInsert: onInsert,
        ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final List<InsertItem> items;
  final ValueChanged<InsertItem> onInsert;

  const _Section({
    required this.title,
    required this.items,
    required this.onInsert,
  });

  @override
  Widget build(BuildContext context) {
    final typo = context.theme.typography;
    return Column(
      crossAxisAlignment: .stretch,
      spacing: 10,
      children: [
        Padding(
          padding: const .only(left: 2),
          child: Text(
            title,
            style: typo.labelMedium.withColor(context.theme.colors.textMuted),
          ),
        ),
        Row(
          children: [
            for (var i = 0; i < 6; i++)
              Expanded(
                child: i < items.length
                    ? _Tile(item: items[i], onTap: () => onInsert(items[i]))
                    : const SizedBox.shrink(),
              ),
          ],
        ),
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  final InsertItem item;
  final VoidCallback onTap;

  const _Tile({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final label = item.label(context);
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: MInkWell.fade(
        semanticButton: false,
        onTap: onTap,
        child: Column(
          spacing: 7,
          children: [
            Container(
              width: 48,
              height: 48,
              alignment: .center,
              decoration: MuiShape.decoration(
                color: colors.fill,
                borderRadius: .circular(MuiRadius.forHeight(48)),
              ),
              child: Icon(item.icon, size: 21, color: colors.text),
            ),
            Text(
              label,
              maxLines: 1,
              overflow: .ellipsis,
              style: context.theme.typography.labelMedium.withColor(
                colors.text,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
