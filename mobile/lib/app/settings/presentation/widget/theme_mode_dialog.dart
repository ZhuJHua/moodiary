import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_mobile/app/settings/presentation/widget/setting_choice_sheet.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:mui/mui.dart';

class ThemeModeDialog extends ConsumerWidget {
  const ThemeModeDialog({super.key});

  static Future<void> show(BuildContext context) =>
      MSheet.show<void>(context, builder: (_) => const ThemeModeDialog());

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      SettingChoiceSheet<MThemeMode>(
        icon: LucideIcons.sunMoon,
        title: context.l10n.app.themeMode,
        selected: themeModeFromIndex(
          ref.watch(kvValueProvider(MoodiaryKVs.themeMode)),
        ),
        options: [
          MSheetOption(
            value: MThemeMode.system,
            label: context.l10n.app.themeModeSystem,
            icon: LucideIcons.sunMoon,
          ),
          MSheetOption(
            value: MThemeMode.light,
            label: context.l10n.app.themeModeLight,
            icon: LucideIcons.sun,
          ),
          MSheetOption(
            value: MThemeMode.dark,
            label: context.l10n.app.themeModeDark,
            icon: LucideIcons.moon,
          ),
        ],
        onSelected: (value) {
          MoodiaryKVs.themeMode.set(value.index);
          return ref.read(appSettingsControllerProvider.notifier).bumpTheme();
        },
      );
}
