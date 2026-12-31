import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter/widgets.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';

import 'strings.g.dart';

export 'strings.g.dart' show DesktopTranslations;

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

final Map<DesktopLocale, DesktopTranslations> _cache = {
  for (final loc in DesktopLocale.values)
    loc: loc.buildSync(
      cardinalResolver: loc == DesktopLocale.zh ? _zhCardinal : null,
      ordinalResolver: loc == DesktopLocale.zh ? _zhOrdinal : null,
    ),
};

DesktopTranslations _currentDesktopTranslations() =>
    _cache[AppLocaleController.currentLocale == AppLocale.zh
        ? DesktopLocale.zh
        : DesktopLocale.en]!;

class GlobalDesktopLocalizations
    extends LocalizationsDelegate<DesktopTranslations> {
  const GlobalDesktopLocalizations();

  static const GlobalDesktopLocalizations delegate =
      GlobalDesktopLocalizations();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<DesktopTranslations> load(Locale locale) => SynchronousFuture(
    _cache[locale.languageCode == 'zh' ? DesktopLocale.zh : DesktopLocale.en]!,
  );

  @override
  bool shouldReload(GlobalDesktopLocalizations old) => false;
}

DesktopTranslations get desktopL10n => _currentDesktopTranslations();

extension DesktopL10nContext on BuildContext {
  DesktopTranslations get desktopL10n =>
      Localizations.of<DesktopTranslations>(this, DesktopTranslations) ??
      _currentDesktopTranslations();
}
