library;

import 'package:flutter/foundation.dart'
    show SynchronousFuture, ValueListenable, ValueNotifier;
import 'package:flutter/widgets.dart';

import 'src/i18n/strings.g.dart';

export 'src/i18n/strings.g.dart' show AppLocale, Translations;

String _zhCardinal(
  num n, {
  String? zero,
  String? one,
  String? two,
  String? few,
  String? many,
  String? other,
}) => switch (n) {
  0 => zero ?? other ?? '$n',
  1 => one ?? other ?? '$n',
  _ => other ?? '$n',
};

String _zhOrdinal(
  num n, {
  String? zero,
  String? one,
  String? two,
  String? few,
  String? many,
  String? other,
}) => other ?? '$n';

abstract final class AppLocaleController {
  static const List<Locale> supportedLocales = [Locale('zh'), Locale('en')];

  static final Map<AppLocale, Translations> _cache = {
    for (final locale in AppLocale.values)
      locale: locale.buildSync(
        cardinalResolver: locale == AppLocale.zh ? _zhCardinal : null,
        ordinalResolver: locale == AppLocale.zh ? _zhOrdinal : null,
      ),
  };

  static final ValueNotifier<AppLocale> _notifier = ValueNotifier(AppLocale.zh);

  static ValueListenable<AppLocale> get listenable => _notifier;
  static AppLocale get currentLocale => _notifier.value;
  static Translations get currentTranslations => _cache[_notifier.value]!;

  static Translations translationsOf(AppLocale locale) => _cache[locale]!;

  static Translations forLocale(Locale locale) =>
      _cache[locale.languageCode == 'zh' ? AppLocale.zh : AppLocale.en]!;

  static AppLocale setLocale(AppLocale locale) {
    _notifier.value = locale;
    return locale;
  }
}

class GlobalAppLocalizations extends LocalizationsDelegate<Translations> {
  const GlobalAppLocalizations();

  static const GlobalAppLocalizations delegate = GlobalAppLocalizations();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<Translations> load(Locale locale) =>
      SynchronousFuture(AppLocaleController.forLocale(locale));

  @override
  bool shouldReload(GlobalAppLocalizations old) => false;
}

Translations get l10n => AppLocaleController.currentTranslations;

extension AppLocaleTranslations on AppLocale {
  Translations get translations => AppLocaleController.translationsOf(this);

  Locale get flutterLocale => Locale.fromSubtags(
    languageCode: languageCode,
    scriptCode: scriptCode,
    countryCode: countryCode,
  );
}

extension AppL10nContext on BuildContext {
  // Uses Localizations in apps; falls back to AppLocaleController in bare MuiTestApp widget tests.
  Translations get l10n =>
      Localizations.of<Translations>(this, Translations) ??
      AppLocaleController.currentTranslations;
}
