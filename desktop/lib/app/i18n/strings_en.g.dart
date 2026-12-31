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
class DesktopTranslationsEn extends DesktopTranslations with BaseTranslations<DesktopLocale, DesktopTranslations> {
	/// You can call this constructor and build your own translation instance of this locale.
	/// Constructing via the enum [DesktopLocale.build] is preferred.
	DesktopTranslationsEn({Map<String, Node>? overrides, PluralResolver? cardinalResolver, PluralResolver? ordinalResolver, TranslationMetadata<DesktopLocale, DesktopTranslations>? meta})
		: assert(overrides == null, 'Set "translation_overrides: true" in order to enable this feature.'),
		  _meta = meta ?? TranslationMetadata(
		    locale: DesktopLocale.en,
		    overrides: overrides ?? {},
		    cardinalResolver: cardinalResolver,
		    ordinalResolver: ordinalResolver,
		  ),
		  super(cardinalResolver: cardinalResolver, ordinalResolver: ordinalResolver);

	/// Metadata for the translations of <en>.
	final TranslationMetadata<DesktopLocale, DesktopTranslations> _meta;
	@override TranslationMetadata<DesktopLocale, DesktopTranslations> get $meta => _meta;

	late final DesktopTranslationsEn _root = this; // ignore: unused_field

	@override 
	DesktopTranslationsEn $copyWith({TranslationMetadata<DesktopLocale, DesktopTranslations>? meta}) => DesktopTranslationsEn(meta: meta ?? this.$meta);

	// Translations
	@override String get shortcuts => 'Keyboard shortcuts';
	@override String get openShortcuts => 'Open keyboard shortcuts';
	@override String get undoRecycle => 'Undo moving to recycle bin';
	@override String get generalWindow => 'General and window';
	@override String get navigationLayout => 'Navigation and layout';
	@override String get diaryList => 'Diary and list';
	@override String get editingFormat => 'Editing and formatting';
	@override String get previousNext => 'Previous / next entry';
	@override String get lockNow => 'Lock now';
	@override String get closeWindow => 'Close window';
	@override String get findPage => 'Find on page';
	@override String get findReplace => 'Find and replace';
	@override String get pastePlain => 'Paste as plain text';
	@override String get searchDiaries => 'Search entries';
	@override String get viewMenu => 'View';
	@override String get exportCurrent => 'Export current entry…';
	@override String get insertImage => 'Insert image…';
	@override String get recordAudio => 'Record audio…';
	@override String get insertLink => 'Insert link…';
	@override String get addTag => 'Add tag…';
	@override String get copyDiaryText => 'Copy entry text';
	@override String get moodWeather => 'Set mood and weather';
	@override String get documentation => 'Documentation';
	@override String get showDataFinder => 'Show data folder in Finder';
	@override String get showDataExplorer => 'Show data folder in File Explorer';
	@override String get repository => 'Source repository';
	@override String get feedback => 'Report an issue…';
	@override String get quitAnyway => 'Quit anyway';
	@override String get unsavedEdits => 'Some diary changes could not be saved. Quitting now will discard them.';
	@override String get organize => 'Organize';
	@override String get sidebar => 'Toggle sidebar';
	@override String get toggleList => 'Toggle list';
	@override String get toggleMetadata => 'Toggle details';
	@override String get window => 'Window';
	@override String get closeBehaviorTitle => 'When closing window';
	@override String get closeBehaviorQuit => 'Quit application';
	@override String get closeBehaviorTray => 'Minimize to system tray';
	@override String get trayShowWindow => 'Show Moodiary';
	@override String get trayQuit => 'Quit Moodiary';
	@override String get appMenuTooltip => 'Menu';
	@override String get toggleFullScreen => 'Toggle full screen';
	@override String get help => 'Help';
	@override String get cut => 'Cut';
	@override String get paste => 'Paste';
	@override String get settingsMenu => 'Settings…';
	@override String get savingChanges => 'Saving changes…';
	@override String get exitTasks => 'Tasks still in progress';
	@override String get exitMessage => 'Quitting now could lose unsaved changes or interrupt ongoing tasks.';
	@override String get exitBlocked => 'Moodiary is working on your data';
	@override String get exitBlockedMessage => 'Interrupting now could damage it. Quit again once it finishes.';
	@override String get stay => 'Stay here';
	@override String get pendingChanges => 'Unsaved edits';
	@override String get exitSync => 'Syncing to the cloud';
	@override String get exitSyncMessage => 'Quitting stops this sync. Remaining changes will sync next time you open Moodiary.';
	@override String get wait => 'Wait for completion';
	@override String get stopQuit => 'Stop and quit';
	@override String get exitExport => 'Exporting backup';
	@override String get exportRunning => 'Exporting files';
	@override String get exitExportMessage => 'Quitting cancels the export. The file will not be saved.';
	@override String get continueExport => 'Continue export';
	@override String get cancelQuit => 'Cancel and quit';
	@override String get exitRestore => 'Restoring backup';
	@override String get exitRestoreMessage => 'Quitting interrupts the restore. Some data may not be imported.';
	@override String get exitLan => 'Local transfer in progress';
	@override String get exitLanMessage => 'Quitting disconnects the devices. You’ll need to restart the transfer.';
	@override String get interruptQuit => 'Disconnect and quit';
	@override String get fileMenu => 'File';
	@override String get editMenu => 'Edit';
}
