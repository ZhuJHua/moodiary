///
/// Generated file. Do not edit.
///
// coverage:ignore-file
// ignore_for_file: type=lint, unused_import
// dart format off

import 'package:intl/intl.dart';
import 'package:slang/generated.dart';
import 'strings.g.dart';

// Path: <root>
class PickerTranslationsEn extends PickerTranslations with BaseTranslations<PickerLocale, PickerTranslations> {
	/// You can call this constructor and build your own translation instance of this locale.
	/// Constructing via the enum [PickerLocale.build] is preferred.
	PickerTranslationsEn({Map<String, Node>? overrides, PluralResolver? cardinalResolver, PluralResolver? ordinalResolver, TranslationMetadata<PickerLocale, PickerTranslations>? meta})
		: assert(overrides == null, 'Set "translation_overrides: true" in order to enable this feature.'),
		  _meta = meta ?? TranslationMetadata(
		    locale: PickerLocale.en,
		    overrides: overrides ?? {},
		    cardinalResolver: cardinalResolver,
		    ordinalResolver: ordinalResolver,
		  ),
		  super(cardinalResolver: cardinalResolver, ordinalResolver: ordinalResolver);

	/// Metadata for the translations of <en>.
	final TranslationMetadata<PickerLocale, PickerTranslations> _meta;
	@override TranslationMetadata<PickerLocale, PickerTranslations> get $meta => _meta;

	late final PickerTranslationsEn _root = this; // ignore: unused_field

	@override 
	PickerTranslationsEn $copyWith({TranslationMetadata<PickerLocale, PickerTranslations>? meta}) => PickerTranslationsEn(meta: meta ?? this.$meta);

	// Translations
	@override String get recentAlbum => 'Recent';
	@override String get done => 'Done';
	@override String doneCount({required Object count, required Object max}) => 'Done ${count}/${max}';
	@override String get limitedTip => 'The app can only access selected photos and videos';
	@override String get limitedManage => 'Manage';
	@override String get limitedEmptyImages => 'No accessible photos. Tap Manage to select photos to allow access to.';
	@override String get limitedEmptyVideos => 'No accessible videos. Tap Manage to select videos to allow access to.';
	@override String get permissionDenied => 'Grant photo library access in Settings';
	@override String get a11ySelect => 'Select';
	@override String get a11yUnselect => 'Deselect';
	@override String get capture => 'Camera';
	@override String get record => 'Record video';
	@override String get captureFailed => 'Capture failed';
}
