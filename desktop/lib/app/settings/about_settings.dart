import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_startup/moodiary_startup.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:url_launcher/url_launcher.dart';

import 'settings_page.dart';

class DesktopAboutSettingsPage extends StatefulWidget {
  const DesktopAboutSettingsPage({super.key});

  @override
  State<DesktopAboutSettingsPage> createState() =>
      _DesktopAboutSettingsPageState();
}

class _DesktopAboutSettingsPageState extends State<DesktopAboutSettingsPage> {
  late final _info = _load();
  Future<String> _load() async {
    final package = await AppInfo.getPackageInfo();
    final system = switch (await AppInfo.getInfo()) {
      MacOsDeviceInfo(:final majorVersion, :final minorVersion) =>
        'macOS $majorVersion.$minorVersion',
      WindowsDeviceInfo(:final productName) => productName,
      _ => '',
    };
    return '${package.version} (${package.buildNumber}) · $system';
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final version = MoodiaryKVs.appVersion.get() ?? '';
    final type = context.theme.typography;
    return DesktopSettingsPage(
      title: t.app.about,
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
                        t.common.appName,
                        style: type.titleMedium.emphasized.text,
                      ),
                      FutureBuilder(
                        future: _info,
                        builder: (context, snapshot) => Text(
                          t.desktop.version(value: snapshot.data ?? version),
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
          title: t.desktop.legal,
          children: [
            SettingsLink(
              title: t.app.aboutSource,
              external: true,
              onTap: () =>
                  launchUrl(Uri.parse('https://github.com/ZhuJHua/moodiary')),
            ),
            SettingsLink(
              title: t.app.aboutLicenses,
              onTap: () =>
                  LicensesRoute(version: version.split('+').first)
                      .push(context),
            ),
            SettingsLink(
              title: t.app.aboutPrivacy,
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
            alignment: .bottomCenter,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 16, 8, 0),
              child: Row(
                spacing: 8,
                children: [
                  Expanded(
                    child: Text(
                      t.desktop.localOnly,
                      style: type.bodySmall.textMuted,
                    ),
                  ),
                  Text(t.desktop.filing, style: type.bodySmall.textMuted),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class DesktopLicensesSettingsPage extends StatefulWidget {
  const DesktopLicensesSettingsPage({super.key, required this.version});
  final String version;

  @override
  State<DesktopLicensesSettingsPage> createState() =>
      _DesktopLicensesSettingsPageState();
}

class _DesktopLicensesSettingsPageState
    extends State<DesktopLicensesSettingsPage> {
  late final _catalog = LicenseCatalog.load();
  String query = '';

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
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
          title: t.app.aboutLicenses,
          parents: [t.app.about],
          slivers: [
            MSliverSettingGroup(
              first: true,
              title: '${t.common.appName} ${widget.version}',
              trailing: Text('GNU AGPLv3', style: muted),
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(t.desktop.licenseIntro, style: muted),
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
                  hintText: t.desktop.searchPackages(
                    count: data?.packages.length ?? 0,
                  ),
                  onChanged: (value) =>
                      setState(() => query = value.trim().toLowerCase()),
                ),
              ),
            ),
            if (snapshot.hasError || data?.failed == true)
              SliverToBoxAdapter(child: Text(t.common.loadFailed))
            else if (data == null)
              const SliverToBoxAdapter(child: Center(child: MSpinner()))
            else if (packages.isEmpty)
              SliverToBoxAdapter(child: Text(t.app.noLicenses)),
            if (data != null)
              MSliverSettingGroup(
                children: [
                  for (final name in packages)
                    SizedBox(
                      height: 44,
                      child: MListTile(
                        title: name,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 8,
                        ),
                        trailing: Row(
                          mainAxisSize: .min,
                          spacing: 12,
                          children: [
                            Text(
                              t.desktop.licenseCount(
                                count: data.entries[name]!.length,
                              ),
                              style: muted,
                            ),
                            Icon(
                              LucideIcons.chevronRight,
                              size: 16,
                              color: context.theme.colors.textMuted,
                            ),
                          ],
                        ),
                        onTap: () => Navigator.of(context).push(
                          MPageRoute<void>(
                            builder: (_) => DesktopLicenseDetailSettingsPage(
                              name: name,
                              entries: data.entries[name]!,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
          ],
        );
      },
    );
  }
}

class DesktopLicenseDetailSettingsPage extends StatefulWidget {
  const DesktopLicenseDetailSettingsPage({
    super.key,
    required this.name,
    required this.entries,
  });
  final String name;
  final List<LicenseEntry> entries;

  @override
  State<DesktopLicenseDetailSettingsPage> createState() =>
      _DesktopLicenseDetailSettingsPageState();
}

class _DesktopLicenseDetailSettingsPageState
    extends State<DesktopLicenseDetailSettingsPage> {
  late final _texts = Future.wait([
    for (final entry in widget.entries) licenseParagraphs([entry]),
  ]);

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    return FutureBuilder(
      future: _texts,
      builder: (context, snapshot) {
        final texts = snapshot.data;
        return DesktopSettingsPage(
          title: widget.name,
          parents: [t.app.about, t.app.aboutLicenses],
          action: MButton(
            variant: .neutral,
            label: t.desktop.copyAll,
            icon: const Icon(LucideIcons.copy, size: 16),
            onPressed: texts == null
                ? null
                : () async {
                    await Clipboard.setData(
                      ClipboardData(
                        text: [
                          for (final entry in widget.entries)
                            entry is LicenseEntryWithLineBreaks
                                ? entry.text
                                : entry.paragraphs
                                      .map((p) => p.text)
                                      .join('\n\n'),
                        ].join('\n\n'),
                      ),
                    );
                    toast.success(message: l10n.common.copied);
                  },
          ),
          slivers: [
            if (snapshot.hasError)
              SliverToBoxAdapter(child: Text(t.common.loadFailed))
            else if (texts == null)
              const SliverToBoxAdapter(child: Center(child: MSpinner()))
            else
              for (final (index, paragraphs) in texts.indexed)
                _LicenseSection(
                  index: index,
                  total: texts.length,
                  paragraphs: paragraphs,
                ),
          ],
        );
      },
    );
  }
}

class _LicenseSection extends StatelessWidget {
  const _LicenseSection({
    required this.index,
    required this.total,
    required this.paragraphs,
  });
  final int index, total;
  final List<LicenseParagraph> paragraphs;

  @override
  Widget build(BuildContext context) {
    final type = context.theme.typography;
    final first = paragraphs.firstOrNull?.text;
    final heading =
        first != null &&
            first.length < 72 &&
            first.toLowerCase().contains('license')
        ? first
        : null;
    final count = context.l10n.desktop.licenseIndex(
      index: index + 1,
      total: total,
    );
    final start = heading == null ? 0 : 1;
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(8, index == 0 ? 0 : 20, 8, 10),
            child: Row(
              spacing: 8,
              children: [
                Expanded(
                  child: Text(
                    heading ?? count,
                    style: type.titleMedium.emphasized.text,
                  ),
                ),
                if (heading != null)
                  Text(count, style: type.bodySmall.textMuted),
              ],
            ),
          ),
        ),
        SliverList.builder(
          itemCount: paragraphs.length - start,
          itemBuilder: (context, i) {
            final paragraph = paragraphs[i + start];
            return Padding(
              padding: EdgeInsets.fromLTRB(
                8 + paragraph.indent.clamp(0, 8) * 12.0,
                0,
                8,
                12,
              ),
              child: Text(
                paragraph.text,
                style: type.bodySmall.text.copyWith(fontFamily: 'monospace'),
              ),
            );
          },
        ),
      ],
    );
  }
}
