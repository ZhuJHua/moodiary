import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_editor/moodiary_editor.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:mui/mui.dart';

class DesktopDiarySettingsPage extends ConsumerWidget {
  const DesktopDiarySettingsPage({super.key, this.search});

  /// A sliver with the search settings.
  final Widget? search;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shown = DesktopToolbarPrefs.decode(
      ref.watch(kvValueProvider(MoodiaryKVs.desktopEditorToolbar)),
    );
    return DesktopSettingsPage(
      title: context.l10n.app.settingsDiaryAndEditor,
      slivers: [
        MSliverSettingGroup(
          first: true,
          title: context.l10n.app.diaryPrefsEditor,
          children: [
            DiaryPreferenceTile(
              kv: .firstLineIndent,
              title: context.l10n.app.firstLineIndent,
            ),
            DiaryPreferenceTile(
              kv: .showWritingTime,
              title: context.l10n.app.showWritingTime,
            ),
            DiaryPreferenceTile(
              kv: .showWordCount,
              title: context.l10n.app.showWordCount,
            ),
            SettingsLink(
              title: context.l10n.editor.toolbar.settingsTitle,
              value: context.l10n.editor.enabledToolCount(count: shown.length),
              onTap: () => const EditorToolbarSettingRoute().push(context),
            ),
          ],
        ),
        ?search,
        MSliverSettingGroup(
          title: context.l10n.app.diaryPrefsWeather,
          children: [
            WeatherPreferenceTile(
              kv: .autoWeather,
              title: context.l10n.app.autoWeather,
              subtitle: context.l10n.app.autoWeatherSubtitle,
            ),
            WeatherPreferenceTile(
              kv: .autoPosition,
              title: context.l10n.app.autoPosition,
              subtitle: context.l10n.app.autoPositionSubtitle,
            ),
            DiaryPreferenceTile(
              kv: .autoNearestPlace,
              title: context.l10n.app.autoNearestPlace,
              subtitle: context.l10n.app.autoNearestPlaceSubtitle,
            ),
          ],
        ),
      ],
    );
  }
}
