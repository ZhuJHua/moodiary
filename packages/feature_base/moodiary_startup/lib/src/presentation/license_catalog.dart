import 'package:flutter/foundation.dart';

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
