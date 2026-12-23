import 'package:flutter/foundation.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_router/moodiary_router.dart';

import 'license_catalog.dart';

class MobileLicenseListPage extends StatefulWidget {
  const MobileLicenseListPage({super.key, required this.version});

  factory MobileLicenseListPage.fromRoute(GoRouterState state) =>
      MobileLicenseListPage(
        version: state.params['version'] as String? ?? '...',
      );

  final String version;

  @override
  State<MobileLicenseListPage> createState() => _MobileLicenseListPageState();
}

class _MobileLicenseListPageState extends State<MobileLicenseListPage> {
  late final _licenses = LicenseCatalog.load();

  void _open(String package, List<LicenseEntry> entries) =>
      Navigator.of(context).push(
        MPageRoute<void>(builder: (_) => _LicenseDetailPage(package, entries)),
      );

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _licenses,
    builder: (context, snapshot) {
      final data = snapshot.data;
      return MScaffold(
        appBar: MAppBar(title: Text(context.l10n.app.aboutLicenses)),
        body: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  spacing: 8,
                  children: [
                    const MoodiaryLogo(size: 64),
                    Text(context.l10n.common.appName),
                    Text(widget.version),
                    Text(context.l10n.app.licenseIntro),
                  ],
                ),
              ),
            ),
            if (snapshot.hasError || data?.failed == true)
              SliverToBoxAdapter(
                child: Center(child: Text(context.l10n.common.loadFailed)),
              )
            else if (data == null)
              const SliverToBoxAdapter(child: Center(child: MSpinner()))
            else if (data.packages.isEmpty)
              SliverToBoxAdapter(
                child: Center(child: Text(context.l10n.app.noLicenses)),
              ),
            if (data != null)
              SliverList.builder(
                itemCount: data.packages.length,
                itemBuilder: (context, index) {
                  final name = data.packages[index];
                  return MListTile(
                    title: name,
                    trailing: const Icon(LucideIcons.chevronRight),
                    onTap: () => _open(name, data.entries[name]!),
                  );
                },
              ),
            SliverPadding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.paddingOf(context).bottom,
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _LicenseDetailPage extends StatelessWidget {
  const _LicenseDetailPage(this.package, this.entries);

  final String package;
  final List<LicenseEntry> entries;

  @override
  Widget build(BuildContext context) => MScaffold(
    appBar: MAppBar(title: Text(package)),
    body: _LicenseText(entries: entries),
  );
}

class _LicenseText extends StatefulWidget {
  const _LicenseText({required this.entries});
  final List<LicenseEntry> entries;

  @override
  State<_LicenseText> createState() => _LicenseTextState();
}

class _LicenseTextState extends State<_LicenseText> {
  late final _content = licenseParagraphs(widget.entries);
  final _scroll = ScrollController();
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.requestFocus();
  }

  @override
  void dispose() {
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _content,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return Center(child: Text(context.l10n.common.loadFailed));
      }
      final paragraphs = snapshot.data;
      if (paragraphs == null) return const Center(child: MSpinner());
      return PrimaryScrollController(
        controller: _scroll,
        child: Focus(
          focusNode: _focus,
          child: ListView.builder(
            primary: true,
            padding: EdgeInsets.fromLTRB(
              16,
              16,
              16,
              16 + MediaQuery.paddingOf(context).bottom,
            ),
            itemCount: paragraphs.length,
            itemBuilder: (context, index) {
              final paragraph = paragraphs[index];
              final centered =
                  paragraph.indent == LicenseParagraph.centeredIndent;
              return Padding(
                padding: EdgeInsets.only(
                  left: centered ? 0 : paragraph.indent * 16.0,
                  bottom: 12,
                ),
                child: Text(
                  paragraph.text,
                  textAlign: centered ? TextAlign.center : TextAlign.start,
                ),
              );
            },
          ),
        ),
      );
    },
  );
}
