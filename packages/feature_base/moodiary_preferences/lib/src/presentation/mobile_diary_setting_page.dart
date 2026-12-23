import 'package:gap/gap.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:mui/mui.dart';

import 'diary_preference_tiles.dart';

class MobileDiarySettingPage extends StatelessWidget {
  const MobileDiarySettingPage({super.key});

  @override
  Widget build(BuildContext context) {
    return MScaffold(
      appBar: MAppBar(title: Text(context.l10n.app.diarySettings)),
      body: Padding(
        padding: const .symmetric(horizontal: 8.0),
        child: CustomScrollView(
          slivers: [
            MSliverSettingGroup(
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
                MListTile(
                  title: context.l10n.editor.toolbar.settingsTitle,
                  trailing: Icon(
                    LucideIcons.chevronRight,
                    color: context.theme.colors.textMuted,
                  ),
                  onTap: () => const EditorToolbarSettingRoute().push(context),
                ),
              ],
            ),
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
            SliverGap(context.safeBottom),
          ],
        ),
      ),
    );
  }
}
