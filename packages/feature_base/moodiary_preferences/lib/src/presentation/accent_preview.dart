import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:mui/mui.dart';

MuiAccent watchAccent(WidgetRef ref) {
  return MuiAccent.fromName(
    ref.watch(kvValueProvider(MoodiaryKVs.themeAccent)),
  );
}

extension AccentLabel on MuiAccent {
  String label(BuildContext context) => switch (this) {
    .tomato => context.l10n.app.accentTomato,
    .red => context.l10n.app.accentRed,
    .ruby => context.l10n.app.accentRuby,
    .crimson => context.l10n.app.accentCrimson,
    .pink => context.l10n.app.accentPink,
    .plum => context.l10n.app.accentPlum,
    .purple => context.l10n.app.accentPurple,
    .violet => context.l10n.app.accentViolet,
    .iris => context.l10n.app.accentIris,
    .indigo => context.l10n.app.accentIndigo,
    .blue => context.l10n.app.accentBlue,
    .cyan => context.l10n.app.accentCyan,
    .teal => context.l10n.app.accentTeal,
    .jade => context.l10n.app.accentJade,
    .green => context.l10n.app.accentGreen,
    .grass => context.l10n.app.accentGrass,
    .brown => context.l10n.app.accentBrown,
    .orange => context.l10n.app.accentOrange,
    .sky => context.l10n.app.accentSky,
    .mint => context.l10n.app.accentMint,
    .lime => context.l10n.app.accentLime,
    .yellow => context.l10n.app.accentYellow,
    .amber => context.l10n.app.accentAmber,
    .gold => context.l10n.app.accentGold,
    .bronze => context.l10n.app.accentBronze,
    .gray => context.l10n.app.accentGray,
  };
}

class AccentPreview extends StatelessWidget {
  const AccentPreview({
    super.key,
    this.flat = false,
    required this.accent,
    required this.flipped,
    required this.switchValue,
    required this.onSwitchChanged,
    required this.onToggleBrightness,
  });

  final bool flat;
  final MuiAccent accent;
  final bool flipped;
  final bool switchValue;
  final ValueChanged<bool> onSwitchChanged;
  final VoidCallback onToggleBrightness;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final colors = theme.colors;
    final l10n = context.l10n.app;
    final isDark = theme.isDark;

    final body = Column(
      crossAxisAlignment: .stretch,
      spacing: flat ? 12 : 14,
      children: [
        Row(
          children: [
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(color: colors.accent, shape: .circle),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                accent.label(context),
                style: theme.typography.titleSmall.emphasized.text,
              ),
            ),
            MButton(
              variant: .tonal,
              size: .sm,
              icon: Icon(isDark ? LucideIcons.sun : LucideIcons.moon, size: 14),
              label: isDark ? l10n.accentPreviewLight : l10n.accentPreviewDark,
              onPressed: onToggleBrightness,
            ),
          ],
        ),
        Row(
          children: [
            Expanded(
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  MButton(
                    variant: .filled,
                    size: .sm,
                    label: l10n.accentPreviewAction,
                    onPressed: () {},
                  ),
                  MChip(
                    label: l10n.accentPreviewTag,
                    selected: true,
                    onTap: () {},
                  ),
                  MChip(
                    label: l10n.accentPreviewTagMuted,
                    selected: false,
                    onTap: () {},
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            MSwitch(value: switchValue, onChanged: onSwitchChanged),
          ],
        ),
        Row(
          spacing: 16,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: .stretch,
                spacing: 6,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    spacing: 8,
                    children: [
                      Flexible(
                        child: Text(
                          l10n.accentPreviewProgress,
                          style: theme.typography.labelSmall.textMuted,
                        ),
                      ),
                      Text(
                        '72%',
                        style: theme.typography.labelSmall.emphasized.withColor(
                          colors.accentText,
                        ),
                      ),
                    ],
                  ),
                  const MProgressBar(value: 0.72),
                ],
              ),
            ),
            Row(
              spacing: 4,
              children: [
                for (final t in const [0.0, 0.25, 0.5, 0.75, 1.0])
                  Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: Color.lerp(colors.chartLow, colors.chartHigh, t),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ],
    );

    if (flat) {
      return ColoredBox(
        color: colors.background,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: body,
        ),
      );
    }
    if (flipped) {
      return MSurface.outlined(
        color: colors.background,
        padding: const EdgeInsets.all(16),
        child: body,
      );
    }
    return MSurface(
      level: .low,
      padding: const EdgeInsets.all(16),
      child: body,
    );
  }
}
