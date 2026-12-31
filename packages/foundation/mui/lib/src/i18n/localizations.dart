import 'dart:async' show unawaited;

import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter/widgets.dart';
import 'package:intl/date_symbol_data_local.dart' show initializeDateFormatting;
import 'package:intl/date_symbols.dart';
import 'package:intl/intl.dart';

import 'strings.g.dart';

export 'strings.g.dart' show MuiLocalizationsData;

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
    return SynchronousFuture(
      locale.languageCode == 'zh'
          ? MuiLocale.zh.buildSync(cardinalResolver: _zhCardinal)
          : MuiLocale.en.buildSync(),
    );
  }

  @override
  bool shouldReload(GlobalMuiLocalizations old) => false;
}

abstract final class MuiLocalizations {
  static MuiLocalizationsData of(BuildContext context) {
    final data = Localizations.of<MuiLocalizationsData>(
      context,
      MuiLocalizationsData,
    );
    assert(data != null, 'Missing GlobalMuiLocalizations.delegate');
    return data!;
  }
}

extension MuiL10nContext on BuildContext {
  MuiLocalizationsData get muiL10n => MuiLocalizations.of(this);

  DateSymbols get _symbols =>
      DateFormat.E(Localizations.localeOf(this).toString()).dateSymbols;

  // intl indexes week starts from Monday at 0, weekday names from Sunday at 0.
  int get firstWeekday => _symbols.FIRSTDAYOFWEEK + 1;

  int weekdayOffset(DateTime day) => (day.weekday - firstWeekday) % 7;

  List<String> weekdayLabels({bool narrow = false}) {
    final symbols = _symbols;
    final names = narrow ? symbols.NARROWWEEKDAYS : symbols.SHORTWEEKDAYS;
    final first = symbols.FIRSTDAYOFWEEK + 1;
    return List.generate(7, (i) => names[(first + i) % 7]);
  }
}
