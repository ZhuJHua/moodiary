import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_startup/moodiary_startup.dart';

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
    return FutureBuilder(
      future: _texts,
      builder: (context, snapshot) {
        final texts = snapshot.data;
        return DesktopSettingsPage(
          title: widget.name,
          parents: [context.l10n.app.about, context.l10n.app.aboutLicenses],
          action: MButton(
            variant: .neutral,
            label: context.l10n.app.licenseCopyAll,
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
              SliverToBoxAdapter(child: Text(context.l10n.common.loadFailed))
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
    final count = context.l10n.app.licenseIndex(index: index + 1, total: total);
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
              child: Text(paragraph.text, style: type.bodySmall.mono.text),
            );
          },
        ),
      ],
    );
  }
}
