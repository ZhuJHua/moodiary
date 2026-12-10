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

class AccentSheet extends ConsumerWidget {
  const AccentSheet({super.key});

  static Future<void> show(BuildContext context) async {
    final accent = await MSheet.show<MuiAccent>(
      context,
      builder: (_) => const AccentSheet(),
    );
    if (accent == null || !context.mounted) return;
    MoodiaryKVs.themeAccent.set(accent.name);
    await ProviderScope.containerOf(
      context,
      listen: false,
    ).read(appSettingsControllerProvider.notifier).bumpTheme();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = watchAccent(ref);
    final presets = {
      for (final accent in MuiAccent.values) accent.swatch: accent,
    };
    return MSheetScaffold<MuiAccent>(
      icon: LucideIcons.palette,
      title: context.l10n.app.accentTitle,
      subtitle: selected.label(context),
      actions: [MAction(label: context.muiL10n.cancel, role: .cancel)],
      child: LayoutBuilder(
        builder: (context, constraints) {
          const spacing = 8.0;
          final width = context.theme.density.hitTarget + spacing;
          final columns = ((constraints.maxWidth + spacing) ~/ width).clamp(
            1,
            presets.length,
          );
          return Column(
            spacing: spacing,
            children: [
              for (var start = 0; start < presets.length; start += columns)
                MSwatchRow(
                  swatches: presets.keys.skip(start).take(columns).toList(),
                  selected: selected.swatch,
                  labelFor: (color) => presets[color]!.label(context),
                  onSelected: (color) =>
                      Navigator.of(context).pop(presets[color]!),
                ),
            ],
          );
        },
      ),
    );
  }
}
