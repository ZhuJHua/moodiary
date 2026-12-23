import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_startup/moodiary_startup.dart';

class DesktopLicenseListSettingsPage extends StatefulWidget {
  const DesktopLicenseListSettingsPage({super.key, required this.version});
  final String version;

  @override
  State<DesktopLicenseListSettingsPage> createState() =>
      _DesktopLicenseListSettingsPageState();
}

class _DesktopLicenseListSettingsPageState
    extends State<DesktopLicenseListSettingsPage> {
  late final _catalog = LicenseCatalog.load();
  String query = '';

  @override
  Widget build(BuildContext context) {
    final muted = context.theme.typography.bodySmall.textMuted;
    return FutureBuilder(
      future: _catalog,
      builder: (context, snapshot) {
        final data = snapshot.data;
        final packages =
            data?.packages
                .where((name) => name.toLowerCase().contains(query))
                .toList() ??
            [];
        return DesktopSettingsPage(
          title: context.l10n.app.aboutLicenses,
          parents: [context.l10n.app.about],
          slivers: [
            MSliverSettingGroup(
              first: true,
              title: '${context.l10n.common.appName} ${widget.version}',
              trailing: Text('GNU AGPLv3', style: muted),
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(context.l10n.app.licenseIntro, style: muted),
                ),
              ],
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 20,
                ),
                child: MField(
                  minHeight: 36,
                  leading: const Icon(LucideIcons.search, size: 16),
                  hintText: context.l10n.app.licenseSearchPackages(
                    count: data?.packages.length ?? 0,
                  ),
                  onChanged: (value) =>
                      setState(() => query = value.trim().toLowerCase()),
                ),
              ),
            ),
            if (snapshot.hasError || data?.failed == true)
              SliverToBoxAdapter(child: Text(context.l10n.common.loadFailed))
            else if (data == null)
              const SliverToBoxAdapter(child: Center(child: MSpinner()))
            else if (packages.isEmpty)
              SliverToBoxAdapter(child: Text(context.l10n.app.noLicenses)),
            if (data != null)
              MSliverSettingGroup.builder(
                itemCount: packages.length,
                itemBuilder: (context, i) {
                  final name = packages[i];
                  final entries = data.entries[name]!;
                  return MListTile(
                    title: name,
                    secondaryTrailing: Text(
                      context.l10n.app.licenseCount(count: entries.length),
                      style: muted,
                    ),
                    trailing: const Icon(LucideIcons.chevronRight),
                    onTap: () => Navigator.of(context).push(
                      MPageRoute<void>(
                        builder: (_) => DesktopLicenseDetailSettingsPage(
                          name: name,
                          entries: entries,
                        ),
                      ),
                    ),
                  );
                },
              ),
          ],
        );
      },
    );
  }
}
