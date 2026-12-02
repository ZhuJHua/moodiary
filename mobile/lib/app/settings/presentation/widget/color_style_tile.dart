import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_theme/moodiary_theme.dart';
import 'package:mui/mui.dart';

/// Picks the Material variant a seeded accent spreads into. The neutral
/// accent is always Monochrome, so this only shows with a seed.
class ColorStyleTile extends ConsumerWidget {
  const ColorStyleTile({
    super.key,
    required this.seed,
    required this.leading,
    required this.trailing,
  });

  final Color seed;
  final Widget leading;
  final Widget Function(String value) trailing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final style = colorStyleOf(
      ref.watch(kvValueProvider(MoodiaryKVs.themeColorStyle)),
    );
    return MListTile(
      title: context.l10n.app.colorStyle,
      leading: leading,
      trailing: trailing(_styleLabel(context, style)),
      onTap: () => _pick(context, ref, style),
    );
  }

  Future<void> _pick(
    BuildContext context,
    WidgetRef ref,
    MuiColorStyle current,
  ) async {
    final brightness = context.theme.brightness;
    final choice = await MSheet.picker<MuiColorStyle>(
      context,
      title: context.l10n.app.colorStyle,
      selected: current,
      options: [
        for (final style in MuiColorStyle.values)
          MSheetOption(
            value: style,
            label: _styleLabel(context, style),
            leading: _Preview(brightness, MuiAccent.seeded(seed, style: style)),
          ),
      ],
    );
    if (choice == null || choice == current) return;
    MoodiaryKVs.themeColorStyle.set(choice.name);
    await ref.read(appSettingsControllerProvider.notifier).bumpTheme();
  }
}

String _styleLabel(BuildContext context, MuiColorStyle style) =>
    switch (style) {
      .tonalSpot => context.l10n.app.colorStyleTonalSpot,
      .neutral => context.l10n.app.colorStyleNeutral,
      .vibrant => context.l10n.app.colorStyleVibrant,
      .expressive => context.l10n.app.colorStyleExpressive,
    };

/// The option's primary, selection fill and tertiary.
class _Preview extends StatelessWidget {
  const _Preview(this.brightness, this.accent);

  final Brightness brightness;
  final MuiAccent accent;

  @override
  Widget build(BuildContext context) {
    final scheme = resolveColorScheme(brightness, accent);
    return Container(
      padding: const .all(4),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: .circular(10),
        border: Border.all(color: context.theme.colors.outlineVariant),
      ),
      child: Row(
        mainAxisSize: .min,
        spacing: 3,
        children: [
          for (final color in [
            scheme.primary,
            scheme.secondaryContainer,
            scheme.tertiary,
          ])
            Container(
              width: 12,
              height: 20,
              decoration: BoxDecoration(
                color: color,
                borderRadius: .circular(4),
              ),
            ),
        ],
      ),
    );
  }
}
