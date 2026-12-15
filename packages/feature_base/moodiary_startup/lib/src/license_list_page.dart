import 'package:flutter/foundation.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_router/moodiary_router.dart';

const _legalese =
    'Moodiary is free software licensed under the GNU Affero General Public '
    'License v3.0. The licenses below cover the Dart, Rust and JavaScript '
    'packages it is built on.';

class LicenseListPage extends StatefulWidget {
  const LicenseListPage({super.key, required this.version});

  factory LicenseListPage.fromRoute(GoRouterState state) =>
      LicenseListPage(version: state.params['version'] as String? ?? '...');

  final String version;

  @override
  State<LicenseListPage> createState() => _LicenseListPageState();
}

class LicenseCatalog {
  final entries = <String, List<LicenseEntry>>{};
  late final packages = entries.keys.toList()
    ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  bool failed = false;

  static Future<LicenseCatalog> load() async {
    final catalog = LicenseCatalog();
    final stream = LicenseRegistry.licenses.handleError((Object error) {
      catalog.failed = true;
    });
    await for (final entry in stream) {
      for (final package in entry.packages.toSet()) {
        (catalog.entries[package] ??= []).add(entry);
      }
    }
    return catalog;
  }
}

class _LicenseListPageState extends State<LicenseListPage> {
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
                    const Text(_legalese),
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

List<List<LicenseParagraph>> _parseTexts(List<String> texts) => [
  for (final text in texts)
    LicenseEntryWithLineBreaks(const [], text).paragraphs.toList(),
];

Future<List<LicenseParagraph>> licenseParagraphs(
  List<LicenseEntry> entries,
) async {
  bool raw(LicenseEntry entry) =>
      entry.runtimeType == LicenseEntryWithLineBreaks;
  final texts = [
    for (final entry in entries)
      if (raw(entry)) (entry as LicenseEntryWithLineBreaks).text,
  ];
  final parsed =
      (texts.isEmpty
              ? const <List<LicenseParagraph>>[]
              : await compute(_parseTexts, texts))
          .iterator;
  return [
    for (final entry in entries)
      ...raw(entry) && parsed.moveNext() ? parsed.current : entry.paragraphs,
  ];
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
