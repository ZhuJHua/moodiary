import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:url_launcher/url_launcher.dart';

@visibleForTesting
String formatAboutVersion(PackageInfo package, BaseDeviceInfo deviceInfo) {
  final system = switch (deviceInfo) {
    MacOsDeviceInfo(:final majorVersion, :final minorVersion) =>
      'macOS $majorVersion.$minorVersion',
    WindowsDeviceInfo(:final buildNumber) =>
      'Windows ${buildNumber >= 22000 ? 11 : 10} ($buildNumber)',
    _ => '',
  };
  final version = '${package.version} (${package.buildNumber})';
  return system.isEmpty ? version : '$version · $system';
}

class DesktopAboutSettingsPage extends ConsumerStatefulWidget {
  const DesktopAboutSettingsPage({super.key});

  @override
  ConsumerState<DesktopAboutSettingsPage> createState() =>
      _DesktopAboutSettingsPageState();
}

class _DesktopAboutSettingsPageState
    extends ConsumerState<DesktopAboutSettingsPage> {
  late final _info = _load();
  Future<String> _load() async {
    final package = await AppInfo.getPackageInfo();
    return formatAboutVersion(package, await AppInfo.getInfo());
  }

  @override
  Widget build(BuildContext context) {
    final version = ref.watch(kvValueOrProvider(MoodiaryKVs.appVersion, ''));
    final type = context.theme.typography;
    return DesktopSettingsPage(
      title: context.l10n.app.about,
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              spacing: 14,
              children: [
                const MoodiaryLogo(size: 48),
                Expanded(
                  child: Column(
                    crossAxisAlignment: .start,
                    spacing: 2,
                    children: [
                      Text(
                        context.l10n.common.appName,
                        style: type.titleMedium.emphasized.text,
                      ),
                      FutureBuilder(
                        future: _info,
                        builder: (context, snapshot) => Text(
                          context.l10n.app.aboutVersion(
                            value: snapshot.data ?? version,
                          ),
                          style: type.bodySmall.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        MSliverSettingGroup(
          title: context.l10n.app.aboutLegal,
          children: [
            SettingsLink(
              title: context.l10n.app.aboutSource,
              external: true,
              onTap: () =>
                  launchUrl(Uri.parse('https://github.com/ZhuJHua/moodiary')),
            ),
            SettingsLink(
              title: context.l10n.app.aboutLicenses,
              onTap: () =>
                  LicensesRoute(version: version.split('+').first)
                      .push(context),
            ),
            SettingsLink(
              title: context.l10n.app.aboutPrivacy,
              external: true,
              onTap: () => launchUrl(
                Uri.parse(
                  Localizations.localeOf(context).languageCode == 'zh'
                      ? 'https://docs.moodiary.net/zh/privacy-policy.html'
                      : 'https://docs.moodiary.net/privacy-policy.html',
                ),
              ),
            ),
          ],
        ),
        SliverFillRemaining(
          hasScrollBody: false,
          child: Align(
            alignment: AlignmentDirectional.bottomStart,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 16, 8, 0),
              child: Text(
                '赣ICP备2022010939号-4A',
                style: type.bodySmall.textMuted,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
