import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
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

final List<MuiAccent> _orderedAccents = [
  MuiAccent.gray,
  for (final accent in MuiAccent.values)
    if (accent != MuiAccent.gray) accent,
];

class AccentPage extends ConsumerStatefulWidget {
  const AccentPage({super.key});

  @override
  ConsumerState<AccentPage> createState() => _AccentPageState();
}

class _AccentPageState extends ConsumerState<AccentPage> {
  Brightness? _previewBrightness;
  bool _previewSwitch = true;

  void _select(MuiAccent accent) {
    if (MoodiaryKVs.themeAccent.get() == accent.name) return;
    MoodiaryKVs.themeAccent.set(accent.name);
    unawaited(ref.read(appSettingsControllerProvider.notifier).bumpTheme());
  }

  void _togglePreviewBrightness(Brightness currentBrightness) {
    final showing = _previewBrightness ?? currentBrightness;
    final next = showing == Brightness.dark
        ? Brightness.light
        : Brightness.dark;
    setState(() {
      _previewBrightness = next == currentBrightness ? null : next;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final selected = watchAccent(ref);
    final pointer = theme.density.mode == MuiDensityMode.pointer;
    final effectiveBrightness = _previewBrightness ?? theme.brightness;
    final flipped = effectiveBrightness != theme.brightness;
    final previewTheme = buildMuiTheme(
      brightness: effectiveBrightness,
      accent: selected,
      font: theme.font,
      density: theme.density,
      contrastLevel: MediaQuery.highContrastOf(context) ? 1 : 0,
      platform: theme.platform,
    );

    final presets = {
      for (final accent in _orderedAccents) accent.swatch: accent,
    };
    final paletteGrid = MSwatchGrid(
      swatches: presets.keys.toList(),
      selected: selected.swatch,
      labelFor: (color) => presets[color]!.label(context),
      onSelected: (color) => _select(presets[color]!),
    );

    return MScaffold(
      appBar: MAppBar(title: Text(context.l10n.app.accentTitle)),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 16, 16, 24 + context.safeBottom),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: .stretch,
                children: [
                  AnimatedMuiTheme(
                    data: previewTheme,
                    child: AccentPreview(
                      accent: selected,
                      flipped: flipped,
                      switchValue: _previewSwitch,
                      onSwitchChanged: (value) =>
                          setState(() => _previewSwitch = value),
                      onToggleBrightness: () =>
                          _togglePreviewBrightness(theme.brightness),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          context.l10n.app.accentTitle,
                          style: theme.typography.labelLarge.textMuted,
                        ),
                        Text(
                          selected.label(context),
                          style: theme.typography.bodySmall.textMuted,
                        ),
                      ],
                    ),
                  ),
                  if (pointer)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: paletteGrid,
                    )
                  else
                    MSurface(
                      level: .low,
                      padding: const EdgeInsets.all(14),
                      child: paletteGrid,
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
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
