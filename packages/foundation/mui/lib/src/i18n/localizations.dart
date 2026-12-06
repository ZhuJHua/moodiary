import 'dart:async' show unawaited;

import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter/widgets.dart';
import 'package:intl/date_symbol_data_local.dart'
    show initializeDateFormatting;

import 'strings.g.dart';

export 'strings.g.dart' show MuiLocalizationsData;

class GlobalMuiLocalizations
    extends LocalizationsDelegate<MuiLocalizationsData> {
  const GlobalMuiLocalizations();

  static const GlobalMuiLocalizations delegate = GlobalMuiLocalizations();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<MuiLocalizationsData> load(Locale locale) {
    // Fills the tables in place; the returned future carries nothing.
    unawaited(initializeDateFormatting());
    final match = AppLocaleUtils.parseLocaleParts(
      languageCode: locale.languageCode,
      scriptCode: locale.scriptCode,
      countryCode: locale.countryCode,
    );
    return SynchronousFuture(match.buildSync());
  }

  @override
  bool shouldReload(GlobalMuiLocalizations old) => false;
}

abstract final class MuiLocalizations {
  static MuiLocalizationsData of(
    BuildContext context, {
    bool allowFallback = false,
  }) {
    final data = Localizations.of<MuiLocalizationsData>(
      context,
      MuiLocalizationsData,
    );
    if (data != null) return data;
    assert(allowFallback, 'Missing GlobalMuiLocalizations.delegate');
    final locale = AppLocaleUtils.parseLocaleParts(
      languageCode: Localizations.maybeLocaleOf(context)?.languageCode ?? 'zh',
    );
    return _fallback.putIfAbsent(locale, locale.buildSync);
  }

  static final _fallback = <MuiLocale, MuiLocalizationsData>{};
}

extension MuiL10nContext on BuildContext {
  MuiLocalizationsData get muiL10n => MuiLocalizations.of(this);
}
