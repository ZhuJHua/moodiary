import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_desktop/app/window/desktop_window.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_startup/moodiary_startup.dart';
import 'package:moodiary_storage/moodiary_storage.dart';

class DesktopAppearanceSettingsPage extends ConsumerWidget {
  const DesktopAppearanceSettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = context.theme;
    final accent = watchAccent(ref);
    final font = ref.watch(kvValueProvider(MoodiaryKVs.customFont));
    final palette = MoodPalette.fromName(
      ref.watch(kvValueProvider(MoodiaryKVs.moodPalette)),
    );
    final code = ref.watch(kvValueProvider(MoodiaryKVs.language));
    final closeBehavior = DesktopCloseBehavior.fromValue(
      ref.watch(kvValueProvider(MoodiaryKVs.desktopCloseBehavior)),
    );
    return DesktopSettingsPage(
      title: context.l10n.app.settingsAppearance,
      slivers: [
        MSliverSettingGroup(
          first: true,
          title: context.l10n.app.sectionDisplay,
          children: [
            MListTile.select<MThemeMode>(
              title: context.l10n.app.themeMode,
              value: ref.watch(
                appSettingsControllerProvider.select((s) => s.themeMode),
              ),
              options: [
                MSelectOption(
                  value: .system,
                  label: context.l10n.app.themeModeSystem,
                ),
                MSelectOption(
                  value: .light,
                  label: context.l10n.app.themeModeLight,
                ),
                MSelectOption(
                  value: .dark,
                  label: context.l10n.app.themeModeDark,
                ),
              ],
              onChanged: ref
                  .read(appSettingsControllerProvider.notifier)
                  .setThemeMode,
            ),
            SettingsLink(
              title: context.l10n.app.accentTitle,
              color: accent.swatch,
              value: accent.label(context),
              onTap: () => const AccentRoute().push(context),
            ),
            SettingsLink(
              title: context.l10n.app.fontStyle,
              value: font.isEmpty ? context.l10n.app.fontSystemDefault : font,
              onTap: () => const FontRoute().push(context),
            ),
            MListTile.select<MoodPalette>(
              title: context.l10n.app.moodColors,
              secondaryTrailing: Row(
                mainAxisSize: .min,
                spacing: 4,
                children: [
                  for (final mood in DiaryMood.values)
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        shape: .circle,
                        color: palette.color(mood, theme.colors),
                      ),
                    ),
                ],
              ),
              value: palette,
              options: [
                for (final item in MoodPalette.values)
                  MSelectOption(value: item, label: item.label(context)),
              ],
              onChanged: (item) => MoodiaryKVs.moodPalette.set(item.name),
            ),
          ],
        ),
        MSliverSettingGroup(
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
            title: context.l10n.desktop.windowSection,
            children: [
              MListTile.select<DesktopCloseBehavior>(
                title: context.l10n.desktop.closeBehaviorTitle,
                value: closeBehavior,
                options: [
                  MSelectOption(
                    value: .quit,
                    label: context.l10n.desktop.closeBehaviorQuit,
                  ),
                  MSelectOption(
                    value: .tray,
                    label: context.l10n.desktop.closeBehaviorTray,
                  ),
                ],
                onChanged: (value) =>
                    MoodiaryKVs.desktopCloseBehavior.set(value.value),
              ),
            ],
          ),
      ],
    );
  }
}
