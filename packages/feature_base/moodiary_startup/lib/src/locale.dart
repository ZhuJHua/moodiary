import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:intl/find_locale.dart';
import 'package:intl/intl.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_storage/moodiary_storage.dart';

@visibleForTesting
Language resolveSystemLanguage({
  String? platformLanguageCode,
  String? systemLocaleTag,
}) {
  for (final raw in [platformLanguageCode, systemLocaleTag]) {
    if (raw == null || raw.isEmpty) continue;
    final primary = raw.split(RegExp('[_-]')).first.toLowerCase();
    if (primary.isEmpty || primary == 'und' || primary == 'c') continue;
    for (final candidate in Language.values) {
      if (candidate != .system && candidate.languageCode == primary) {
        return candidate;
      }
    }
  }
  return Language.english;
}

Future<void> applyStoredLanguage() async {
  final stored = MoodiaryKVs.language.get() ?? Language.system.languageCode;
  var language = Language.values.firstWhere(
    (e) => e.languageCode == stored,
    orElse: () => Language.system,
  );
  if (language == .system) {
    final dispatcherCode = PlatformDispatcher.instance.locale.languageCode;
    final systemLocale = await findSystemLocale();
    language = resolveSystemLanguage(
      platformLanguageCode: dispatcherCode,
      systemLocaleTag: systemLocale,
    );
  }
  Intl.defaultLocale = language.languageCode;
  await LocaleSettings.setLocale(switch (language) {
    .chinese => AppLocale.zh,
    .english || .system => AppLocale.en,
  });
}
