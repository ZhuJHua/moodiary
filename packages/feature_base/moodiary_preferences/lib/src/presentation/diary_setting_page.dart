import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:mui/mui.dart';

class DiarySettingPage extends StatelessWidget {
  const DiarySettingPage({super.key});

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

class DiaryPreferenceTile extends ConsumerWidget {
  final MoodiaryKVs<bool> kv;
  final String title;
  final String? subtitle;

  const DiaryPreferenceTile({
    super.key,
    required this.kv,
    required this.title,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(kvValueProvider(kv));
    return MListTile.switchTile(
      title: title,
      subtitle: subtitle,
      value: value,
      onChanged: (v) => kv.set(v),
    );
  }
}

class WeatherPreferenceTile extends ConsumerWidget {
  final MoodiaryKVs<bool> kv;
  final String title;
  final String subtitle;

  const WeatherPreferenceTile({
    super.key,
    required this.kv,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = ref
        .watch(secretKvProvider(MoodiarySecureKVs.qweatherKey))
        .value;
    final host = ref.watch(kvValueOrProvider(MoodiaryKVs.qweatherApiHost, ''));
    final ready = host.isNotEmpty && (key?.isNotEmpty ?? false);
    if (ready) {
      return DiaryPreferenceTile(kv: kv, title: title, subtitle: subtitle);
    }
    return MListTile(
      title: title,
      subtitle: context.l10n.app.qweatherRequired,
      trailing: Row(
        mainAxisSize: .min,
        spacing: 6,
        children: [
          MSwitch(semanticLabel: title, value: false, onChanged: null),
          Icon(
            LucideIcons.chevronRight,
            size: 16,
            color: context.theme.colors.textMuted,
          ),
        ],
      ),
      onTap: () => const ServicesRoute().push(context),
    );
  }
}
