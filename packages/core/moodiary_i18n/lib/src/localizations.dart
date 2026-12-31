import 'package:flutter/foundation.dart'
    show SynchronousFuture, ValueListenable, ValueNotifier;
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart' show Intl;

import 'i18n/strings.g.dart';

/// The process-wide language, behind the top-level [l10n] and intl's default.
/// The app writes it from `appLocaleProvider` only.
abstract final class AppLocaleController {
  static final _locale = ValueNotifier(AppLocale.zh);

  static ValueListenable<AppLocale> get listenable => _locale;
  static AppLocale get currentLocale => _locale.value;

  static void setLocale(AppLocale locale) {
    Intl.defaultLocale = locale.languageCode;
    _locale.value = locale;
  }
}

class GlobalAppLocalizations extends LocalizationsDelegate<Translations> {
  const GlobalAppLocalizations();

  static const delegate = GlobalAppLocalizations();

  /// The first entry is the fallback for unsupported system languages.
  static const supportedLocales = [Locale('en'), Locale('zh')];

  static AppLocale resolve(List<Locale> preferred) =>
      _parse(basicLocaleListResolution(preferred, supportedLocales));

  static AppLocale _parse(Locale locale) =>
      AppLocaleUtils.instance.parse(locale.toLanguageTag());

  @override
  bool isSupported(Locale locale) =>
      supportedLocales.any((e) => e.languageCode == locale.languageCode);

  @override
  Future<Translations> load(Locale locale) =>
      SynchronousFuture(_parse(locale).translations);

  @override
  bool shouldReload(GlobalAppLocalizations old) => false;
}

/// For services and callbacks; widgets read `context.l10n`.
Translations get l10n => AppLocaleController.currentLocale.translations;

extension AppLocaleTranslations on AppLocale {
  static final _translations = {
    for (final locale in AppLocale.values)
      locale: locale.buildSync(
        cardinalResolver: locale == .zh ? _zhCardinal : null,
      ),
  };

  Translations get translations => _translations[this]!;

  Locale get flutterLocale => Locale.fromSubtags(
    languageCode: languageCode,
    scriptCode: scriptCode,
    countryCode: countryCode,
  );
}

extension AppL10nContext on BuildContext {
  // Widget tests may mount a bare MuiTestApp without the app's delegate.
  Translations get l10n =>
      Localizations.of<Translations>(this, Translations) ??
      AppLocaleController.currentLocale.translations;
}

// slang ships no Chinese resolver; CLDR gives Chinese only `other`.
String _zhCardinal(
  num n, {
  String? zero,
  String? one,
  String? two,
  String? few,
  String? many,
  String? other,
}) => other!;
