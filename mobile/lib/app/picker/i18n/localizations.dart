import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter/widgets.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';

import 'strings.g.dart';

export 'strings.g.dart' show PickerTranslations;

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

final Map<PickerLocale, PickerTranslations> _cache = {
  for (final loc in PickerLocale.values)
    loc: loc.buildSync(
      cardinalResolver: loc == PickerLocale.zh ? _zhCardinal : null,
      ordinalResolver: loc == PickerLocale.zh ? _zhOrdinal : null,
    ),
};

PickerTranslations _currentPickerTranslations() =>
    _cache[AppLocaleController.currentLocale == AppLocale.zh
        ? PickerLocale.zh
        : PickerLocale.en]!;

class GlobalPickerLocalizations
    extends LocalizationsDelegate<PickerTranslations> {
  const GlobalPickerLocalizations();

  static const GlobalPickerLocalizations delegate = GlobalPickerLocalizations();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<PickerTranslations> load(Locale locale) => SynchronousFuture(
    _cache[locale.languageCode == 'zh' ? PickerLocale.zh : PickerLocale.en]!,
  );

  @override
  bool shouldReload(GlobalPickerLocalizations old) => false;
}

PickerTranslations get pickerL10n => _currentPickerTranslations();

extension PickerL10nContext on BuildContext {
  PickerTranslations get pickerL10n =>
      Localizations.of<PickerTranslations>(this, PickerTranslations) ??
      _currentPickerTranslations();
}
