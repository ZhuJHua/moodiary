import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:mui/mui.dart';

import '../app_settings_controller.dart';

import 'accent_preview.dart';

final List<MuiAccent> _orderedAccents = [
  MuiAccent.gray,
  for (final accent in MuiAccent.values)
    if (accent != MuiAccent.gray) accent,
];

class MobileAccentPage extends ConsumerStatefulWidget {
  const MobileAccentPage({super.key});

  @override
  ConsumerState<MobileAccentPage> createState() => _MobileAccentPageState();
}

class _MobileAccentPageState extends ConsumerState<MobileAccentPage> {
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
