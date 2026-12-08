import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_mobile/app/locale.dart';
import 'package:moodiary_mobile/app/settings/presentation/widget/setting_choice_sheet.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:mui/mui.dart';

class LanguageDialog extends StatelessWidget {
  const LanguageDialog({super.key});

  static Future<void> show(BuildContext context) =>
      MSheet.show<Language>(context, builder: (_) => const LanguageDialog());

  @override
  Widget build(BuildContext context) {
    final code = MoodiaryKVs.language.get();
    return SettingChoiceSheet<Language>(
      icon: LucideIcons.languages,
      title: context.l10n.app.language,
      selected: Language.values.firstWhere(
        (language) => language.languageCode == code,
        orElse: () => Language.system,
      ),
      options: [
        for (final language in Language.values)
          MSheetOption(
            value: language,
            label: language.label(context),
            icon: LucideIcons.languages,
          ),
      ],
      onSelected: (language) {
        MoodiaryKVs.language.set(language.languageCode);
        return applyStoredLanguage();
      },
    );
  }
}
