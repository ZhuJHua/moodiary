import 'package:flutter/widgets.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';

enum Language {
  system('system'),
  chinese('zh'),
  english('en');

  final String languageCode;

  const Language(this.languageCode);

  static Language fromCode(String? code) =>
      values.firstWhere((e) => e.languageCode == code, orElse: () => system);

  /// Null follows the system.
  AppLocale? get locale => switch (this) {
    .system => null,
    .chinese => .zh,
    .english => .en,
  };
}

extension LanguageExtension on Language {
  String label(BuildContext context) {
    switch (this) {
      case .system:
        return context.l10n.app.languageSystem;
      case .chinese:
        return context.l10n.app.languageSimplifiedChinese;
      case .english:
        return context.l10n.app.languageEnglish;
    }
  }
}
