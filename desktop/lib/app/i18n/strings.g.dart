/// Generated file. Do not edit.
///
/// Source: lib/app/i18n
/// To regenerate, run: `dart run slang`

// coverage:ignore-file
// ignore_for_file: type=lint, unused_import
// dart format off

import 'package:intl/intl.dart';
import 'package:slang/generated.dart';
import 'package:slang/slang.dart';
export 'package:slang/slang.dart';

import 'strings_en.g.dart' as l_en;
part 'strings_zh.g.dart';

/// Supported locales.
///
/// Usage:
/// - LocaleSettings.setLocale(DesktopLocale.zh) // set locale
/// - Locale locale = DesktopLocale.zh.flutterLocale // get flutter locale from enum
/// - if (LocaleSettings.currentLocale == DesktopLocale.zh) // locale check
enum DesktopLocale with BaseAppLocale<DesktopLocale, DesktopTranslations> {
	zh(languageCode: 'zh'),
	en(languageCode: 'en');

	const DesktopLocale({
		required this.languageCode,
		this.scriptCode, // ignore: unused_element, unused_element_parameter
		this.countryCode, // ignore: unused_element, unused_element_parameter
	});

	@override final String languageCode;
	@override final String? scriptCode;
	@override final String? countryCode;

	@override
	Future<DesktopTranslations> build({
		Map<String, Node>? overrides,
		PluralResolver? cardinalResolver,
		PluralResolver? ordinalResolver,
	}) async {
		return buildSync(
			overrides: overrides,
			cardinalResolver: cardinalResolver,
			ordinalResolver: ordinalResolver,
		);
	}

	@override
	DesktopTranslations buildSync({
		Map<String, Node>? overrides,
		PluralResolver? cardinalResolver,
		PluralResolver? ordinalResolver,
	}) {
		switch (this) {
			case DesktopLocale.zh:
				return DesktopTranslationsZh(
					overrides: overrides,
					cardinalResolver: cardinalResolver,
					ordinalResolver: ordinalResolver,
				);
			case DesktopLocale.en:
				return l_en.DesktopTranslationsEn(
					overrides: overrides,
					cardinalResolver: cardinalResolver,
					ordinalResolver: ordinalResolver,
				);
		}
	}
}

/// Provides utility functions without any side effects.
class AppLocaleUtils extends BaseAppLocaleUtils<DesktopLocale, DesktopTranslations> {
	AppLocaleUtils._() : super(
		baseLocale: DesktopLocale.zh,
		locales: DesktopLocale.values,
	);

	static final instance = AppLocaleUtils._();

	// static aliases (checkout base methods for documentation)
	static DesktopLocale parse(String rawLocale) => instance.parse(rawLocale);
	static DesktopLocale parseLocaleParts({required String languageCode, String? scriptCode, String? countryCode}) => instance.parseLocaleParts(languageCode: languageCode, scriptCode: scriptCode, countryCode: countryCode);
	static List<String> get supportedLocalesRaw => instance.supportedLocalesRaw;
}
