import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_startup/moodiary_startup.dart';
import 'package:moodiary_storage/moodiary_storage.dart';

class DesktopGeneralSettingsPage extends ConsumerWidget {
  const DesktopGeneralSettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = context.theme;
    final code = ref.watch(kvValueProvider(MoodiaryKVs.language));
    return DesktopSettingsPage(
      title: context.l10n.app.settingsGeneral,
      slivers: [
        MSliverSettingGroup(
          first: true,
          title: context.l10n.app.language,
          children: [
            MListTile.select<Language>(
              title: context.l10n.app.appLanguage,
              value: Language.values.firstWhere(
                (e) => e.languageCode == code,
                orElse: () => .system,
              ),
              options: [
                for (final lang in Language.values)
                  MSelectOption(value: lang, label: lang.label(context)),
              ],
              onChanged: (lang) {
                MoodiaryKVs.language.set(lang.languageCode);
                unawaited(applyStoredLanguage());
              },
            ),
          ],
        ),
        if (theme.platform == TargetPlatform.windows)
          MSliverSettingGroup(
            title: context.l10n.desktop.window,
            children: [
              MListTile.select<bool>(
                title: context.l10n.desktop.closeBehaviorTitle,
                value: ref.watch(
                  kvValueProvider(MoodiaryKVs.desktopCloseToTray),
                ),
                options: [
                  MSelectOption(
                    value: false,
                    label: context.l10n.desktop.closeBehaviorQuit,
                  ),
                  MSelectOption(
                    value: true,
                    label: context.l10n.desktop.closeBehaviorTray,
                  ),
                ],
                onChanged: MoodiaryKVs.desktopCloseToTray.set,
              ),
            ],
          ),
      ],
    );
  }
}
