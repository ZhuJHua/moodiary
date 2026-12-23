import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:mui/mui.dart';

class DesktopAccentSettingsPage extends ConsumerStatefulWidget {
  const DesktopAccentSettingsPage({super.key});

  @override
  ConsumerState<DesktopAccentSettingsPage> createState() =>
      _DesktopAccentSettingsPageState();
}

class _DesktopAccentSettingsPageState
    extends ConsumerState<DesktopAccentSettingsPage> {
  Brightness? _previewBrightness;
  bool _previewSwitch = true;

  void _select(MuiAccent accent) {
    if (ref.read(kvValueProvider(MoodiaryKVs.themeAccent)) == accent.name) {
      return;
    }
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
      MuiAccent.gray.swatch: MuiAccent.gray,
      for (final accent in MuiAccent.values) accent.swatch: accent,
    };

    return DesktopSettingsPage(
      title: context.l10n.app.accentTitle,
      parents: [context.l10n.app.settingsAppearance],
      slivers: [
        SliverToBoxAdapter(
          child: AnimatedMuiTheme(
            data: previewTheme,
            child: AccentPreview(
              flat: true,
              accent: selected,
              flipped: flipped,
              switchValue: _previewSwitch,
              onSwitchChanged: (value) =>
                  setState(() => _previewSwitch = value),
              onToggleBrightness: () =>
                  _togglePreviewBrightness(theme.brightness),
            ),
          ),
        ),
        MSliverSettingGroup(
          title: context.l10n.app.accentPresets,
          trailing: Text(
            selected.label(context),
            style: theme.typography.bodySmall.textMuted,
          ),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
              child: MSwatchGrid(
                spacing: 20,
                swatches: presets.keys.toList(),
                selected: selected.swatch,
                labelFor: (color) => presets[color]!.label(context),
                onSelected: (color) => _select(presets[color]!),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
