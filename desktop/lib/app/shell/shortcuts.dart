part of 'commands.dart';

class _ShortcutGroup {
  _ShortcutGroup(this.title);
  final String title;
  final rows = <(String, String?, List<SingleActivator>)>[];
  void add(String label, SingleActivator key, [SingleActivator? other]) =>
      rows.add((label, null, [key, ?other]));
}

class _ShortcutSheet extends StatelessWidget {
  const _ShortcutSheet({required this.groups, required this.close});
  final List<_ShortcutGroup> groups;
  final VoidCallback close;

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final theme = context.theme;
    final type = theme.typography;
    final platform = theme.platform;
    String label(SingleActivator chord) =>
        MKeys.label(chord, platform: platform);
    Widget group(_ShortcutGroup group) => Column(
      crossAxisAlignment: .stretch,
      children: [
        Text(group.title, style: type.titleMedium.emphasized.text),
        const SizedBox(height: 6),
        for (final (title, literal, keys) in group.rows)
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 32),
            child: Row(
              spacing: 8,
              children: [
                Expanded(child: Text(title, style: type.bodyMedium.text)),
                if (literal != null || keys.isNotEmpty)
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: theme.colors.fill,
                      borderRadius: BorderRadius.circular(
                        MuiRadius.forHeight(22),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      child: Text(
                        literal ?? keys.map(label).join(' / '),
                        style: type.bodySmall.emphasized.text.tabular,
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): close},
      child: Focus(
        autofocus: true,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: .stretch,
            spacing: 20,
            children: [
              Row(
                spacing: 12,
                children: [
                  Icon(
                    LucideIcons.keyboard,
                    size: 32,
                    color: theme.colors.textMuted,
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: .start,
                      children: [
                        Text(
                          t.desktop.shortcuts,
                          style: type.titleLarge.emphasized.text,
                        ),
                        Text(
                          t.desktop.shortcutHint,
                          style: type.bodySmall.textMuted,
                        ),
                      ],
                    ),
                  ),
                  MIconButton(
                    icon: const Icon(LucideIcons.x),
                    tooltip: t.common.close,
                    onPressed: close,
                  ),
                ],
              ),
              Expanded(
                child: SingleChildScrollView(
                  child: Row(
                    crossAxisAlignment: .start,
                    spacing: 32,
                    children: [
                      Expanded(
                        child: Column(
                          spacing: 24,
                          children: [group(groups[0]), group(groups[1])],
                        ),
                      ),
                      Expanded(
                        child: Column(
                          spacing: 24,
                          children: [group(groups[2]), group(groups[3])],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Text(
                t.desktop.closeShortcuts(
                  key: label(
                    MKeys.primary(LogicalKeyboardKey.slash, platform: platform),
                  ),
                ),
                style: type.bodySmall.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
