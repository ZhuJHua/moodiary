///
/// Generated file. Do not edit.
///
// coverage:ignore-file
// ignore_for_file: type=lint, unused_import
// dart format off

import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'package:slang/generated.dart';
import 'strings.g.dart';

// Path: <root>
class MuiLocalizationsDataEn extends MuiLocalizationsData with BaseTranslations<MuiLocale, MuiLocalizationsData> {
	/// You can call this constructor and build your own translation instance of this locale.
	/// Constructing via the enum [MuiLocale.build] is preferred.
	MuiLocalizationsDataEn({Map<String, Node>? overrides, PluralResolver? cardinalResolver, PluralResolver? ordinalResolver, TranslationMetadata<MuiLocale, MuiLocalizationsData>? meta})
		: assert(overrides == null, 'Set "translation_overrides: true" in order to enable this feature.'),
		  _meta = meta ?? TranslationMetadata(
		    locale: MuiLocale.en,
		    overrides: overrides ?? {},
		    cardinalResolver: cardinalResolver,
		    ordinalResolver: ordinalResolver,
		  ),
		  super(cardinalResolver: cardinalResolver, ordinalResolver: ordinalResolver);

	/// Metadata for the translations of <en>.
	final TranslationMetadata<MuiLocale, MuiLocalizationsData> _meta;
	@override TranslationMetadata<MuiLocale, MuiLocalizationsData> get $meta => _meta;

	late final MuiLocalizationsDataEn _root = this; // ignore: unused_field

	@override 
	MuiLocalizationsDataEn $copyWith({TranslationMetadata<MuiLocale, MuiLocalizationsData>? meta}) => MuiLocalizationsDataEn(meta: meta ?? this.$meta);

	// Translations
	@override String get ok => 'OK';
	@override String get cancel => 'Cancel';
	@override String get close => 'Close';
	@override String get remove => 'Delete';
	@override String get clearText => 'Clear text';
	@override String get showPassword => 'Show password';
	@override String get hidePassword => 'Hide password';
	@override String get back => 'Back';
	@override String get toastLoading => 'Loading';
	@override String get completed => 'Completed';
	@override String get toastSuccess => 'Success';
	@override String get toastError => 'Error';
	@override String get configured => 'Configured';
	@override String get notConfigured => 'Not configured';
	@override String get input => 'Enter';
	@override String get liveTextInput => 'Scan Text';
	@override String get translate => 'Translate';
	@override String get save => 'Save';
	@override String get moveUp => 'Move up';
	@override String get moveDown => 'Move down';
	@override String get refreshPull => 'Pull to refresh';
	@override String get refreshArmed => 'Release to refresh';
	@override String get refreshLoading => 'Refreshing';
	@override String get refreshComplete => 'Updated';
	@override String get date => 'Date';
	@override String get startDate => 'Start date';
	@override String get endDate => 'End date';
	@override String get selectDate => 'Select date';
	@override String get selectDateRange => 'Select date range';
	@override String get selectAnotherDate => 'Select another date';
	@override String selectedDays({required int count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: '1 day',
		other: '${count} days',
	);
	@override String get inRange => 'In range';
	@override String get today => 'Today';
	@override String get invalidDate => 'Enter a date within the allowed range';
	@override String get reversedRange => 'End precedes start';
	@override String get clearRange => 'Clear';
	@override String get previousMonth => 'Previous month';
	@override String get nextMonth => 'Next month';
	@override String get previousYear => 'Previous year';
	@override String get nextYear => 'Next year';
	@override String get calendar => 'Calendar';
	@override String get hour => 'Hour';
	@override String get minute => 'Minute';
	@override String get invalidHour => 'Use 00–23';
	@override String get invalidMinute => 'Use 00–59';
	@override String get nextPage => 'Next page';
	@override String get previousPage => 'Previous page';
	@override String get dialogLabel => 'Dialog';
	@override String get modalBarrierDismissLabel => 'Dismiss';
	@override String get bottomSheetLabel => 'Bottom sheet';
	@override String pinCode({required int count}) => '${count}-digit PIN';
	@override String get resizePane => 'Resize pane';
}
