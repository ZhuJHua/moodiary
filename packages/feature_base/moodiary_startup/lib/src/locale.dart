import 'dart:io' show Platform;
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'locale.g.dart';

@visibleForTesting
Language resolveSystemLanguage({
  String? platformLanguageCode,
  String? systemLocaleTag,
}) {
  for (final raw in [platformLanguageCode, systemLocaleTag]) {
    if (raw == null || raw.isEmpty) continue;
    final primary = raw.split(RegExp('[._-]')).first.toLowerCase();
    if (primary.isEmpty ||
        primary == 'und' ||
        primary == 'c' ||
        primary == 'posix') {
      continue;
    }
    return primary == 'zh' ? Language.chinese : Language.english;
  }
  return Language.english;
}

void applyStoredLanguage({Locale? platformLocale}) {
  final stored = MoodiaryKVs.language.get() ?? Language.system.languageCode;
  var language = Language.values.firstWhere(
    (e) => e.languageCode == stored,
    orElse: () => Language.system,
  );
  if (language == .system) {
    final locale = platformLocale ?? PlatformDispatcher.instance.locale;
    language = resolveSystemLanguage(
      platformLanguageCode: locale.languageCode,
      systemLocaleTag: Platform.localeName,
    );
  }
  Intl.systemLocale = Intl.canonicalizedLocale(Platform.localeName);
  Intl.defaultLocale = language.languageCode;
  AppLocaleController.setLocale(
    language == Language.chinese ? AppLocale.zh : AppLocale.en,
  );
}

@Riverpod(keepAlive: true)
AppLocale appLocale(Ref ref) {
  if (KVStore.isInstalled) {
    final notifier = MoodiaryKVs.language.getNotifier();
    void onLanguageChanged() => applyStoredLanguage(
      platformLocale: WidgetsBinding.instance.platformDispatcher.locale,
    );
    notifier.addListener(onLanguageChanged);
    ref.onDispose(() => notifier.removeListener(onLanguageChanged));
  }
  final observer = _SystemLocaleBindingObserver();
  WidgetsBinding.instance.addObserver(observer);
  ref.onDispose(() => WidgetsBinding.instance.removeObserver(observer));
  return watchListenable(ref, AppLocaleController.listenable);
}

class _SystemLocaleBindingObserver with WidgetsBindingObserver {
  @override
  void didChangeLocales(List<Locale>? locales) {
    if (!KVStore.isInstalled) return;
    final stored = MoodiaryKVs.language.get();
    if (stored == null || stored == Language.system.languageCode) {
      applyStoredLanguage(
        platformLocale: WidgetsBinding.instance.platformDispatcher.locale,
      );
    }
  }
}
