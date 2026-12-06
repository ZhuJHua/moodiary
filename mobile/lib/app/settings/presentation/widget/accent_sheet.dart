import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_mobile/app/settings/presentation/widget/setting_choice_sheet.dart';
import 'package:moodiary_mobile/app/settings/setting_routes.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_theme/moodiary_theme.dart';
import 'package:mui/mui.dart';

class AccentSheet extends ConsumerWidget {
  const AccentSheet({super.key});

  static Future<void> show(BuildContext context) {
    return MSheet.show<void>(context, builder: (_) => const AccentSheet());
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsControllerProvider);
    final modes = [
      AccentMode.neutral,
      if (settings.supportDynamic) AccentMode.system,
      AccentMode.custom,
    ];
    final index = ref.watch(kvValueProvider(MoodiaryKVs.themeAccentMode));
    return SettingChoiceSheet<AccentMode>(
      icon: LucideIcons.palette,
      title: context.l10n.app.accentTitle,
      selected: AccentMode.fromIndex(index),
      options: [
        for (final mode in modes)
          MSheetOption(
            value: mode,
            label: _AccentSwatch.label(context, mode),
            leading: _AccentSwatch(
              mode: mode,
              systemAccentSeed: settings.systemAccentSeed,
            ),
          ),
      ],
      onSelected: (mode) async {
        if (mode == .custom) {
          // Opens the editor above the sheet; the sheet removes itself once
          // it is no longer the current route.
          unawaited(GoRouter.of(context).pushRoute(const AccentRoute()));
          return;
        }
        MoodiaryKVs.themeAccentMode.set(mode.index);
        await ref.read(appSettingsControllerProvider.notifier).bumpTheme();
      },
    );
  }
}

class _AccentSwatch extends StatelessWidget {
  final AccentMode mode;
  final Color? systemAccentSeed;

  const _AccentSwatch({required this.mode, required this.systemAccentSeed});

  static String label(BuildContext context, AccentMode mode) => switch (mode) {
    .neutral => context.l10n.app.accentNeutral,
    .system => context.l10n.app.accentSystem,
    .custom => context.l10n.app.accentCustomTitle,
  };

  @override
  Widget build(BuildContext context) {
    final scheme = context.theme.colors;
    return SizedBox.square(
      dimension: 22,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: .circle,
          border: Border.all(color: scheme.divider),
          color: switch (mode) {
            .neutral => null,
            .system => systemAccentSeed ?? scheme.accent,
            .custom => Color(MoodiaryKVs.themeAccentColor.get()!),
          },
          gradient: mode == .neutral
              ? const LinearGradient(
                  begin: .topLeft,
                  end: .bottomRight,
                  stops: [0.5, 0.5],
                  colors: [Color(0xFFFFFFFF), Color(0xFF000000)],
                )
              : null,
        ),
      ),
    );
  }
}
