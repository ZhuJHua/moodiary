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
class TranslationsEn extends Translations with BaseTranslations<AppLocale, Translations> {
	/// You can call this constructor and build your own translation instance of this locale.
	/// Constructing via the enum [AppLocale.build] is preferred.
	TranslationsEn({Map<String, Node>? overrides, PluralResolver? cardinalResolver, PluralResolver? ordinalResolver, TranslationMetadata<AppLocale, Translations>? meta})
		: assert(overrides == null, 'Set "translation_overrides: true" in order to enable this feature.'),
		  _meta = meta ?? TranslationMetadata(
		    locale: AppLocale.en,
		    overrides: overrides ?? {},
		    cardinalResolver: cardinalResolver,
		    ordinalResolver: ordinalResolver,
		  ),
		  super(cardinalResolver: cardinalResolver, ordinalResolver: ordinalResolver);

	/// Metadata for the translations of <en>.
	final TranslationMetadata<AppLocale, Translations> _meta;
	@override TranslationMetadata<AppLocale, Translations> get $meta => _meta;

	late final TranslationsEn _root = this; // ignore: unused_field

	@override 
	TranslationsEn $copyWith({TranslationMetadata<AppLocale, Translations>? meta}) => TranslationsEn(meta: meta ?? this.$meta);

	// Translations
	@override late final _Translations$app$en app = _Translations$app$en._(_root);
	@override late final _Translations$assistant$en assistant = _Translations$assistant$en._(_root);
	@override late final _Translations$common$en common = _Translations$common$en._(_root);
	@override late final _Translations$desktop$en desktop = _Translations$desktop$en._(_root);
	@override late final _Translations$diary$en diary = _Translations$diary$en._(_root);
	@override late final _Translations$editor$en editor = _Translations$editor$en._(_root);
	@override late final _Translations$export$en export = _Translations$export$en._(_root);
	@override late final _Translations$insights$en insights = _Translations$insights$en._(_root);
	@override late final _Translations$lock$en lock = _Translations$lock$en._(_root);
	@override late final _Translations$mcp$en mcp = _Translations$mcp$en._(_root);
	@override late final _Translations$media$en media = _Translations$media$en._(_root);
	@override late final _Translations$migration$en migration = _Translations$migration$en._(_root);
	@override late final _Translations$picker$en picker = _Translations$picker$en._(_root);
	@override late final _Translations$reminder$en reminder = _Translations$reminder$en._(_root);
	@override late final _Translations$share$en share = _Translations$share$en._(_root);
	@override late final _Translations$storage$en storage = _Translations$storage$en._(_root);
	@override late final _Translations$sync$en sync = _Translations$sync$en._(_root);
	@override late final _Translations$ui$en ui = _Translations$ui$en._(_root);
}

// Path: app
class _Translations$app$en extends Translations$app$zh {
	_Translations$app$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get moodColors => 'Mood colors';
	@override String get moodPaletteClassic => 'Classic';
	@override String get moodPaletteDefault => 'Default';
	@override String get moodPaletteBlueOrange => 'Blue–orange';
	@override String get moodPaletteColorblind => 'Colorblind friendly';
	@override String get accentTitle => 'Accent color';
	@override String get accentTomato => 'Tomato';
	@override String get accentRed => 'Red';
	@override String get accentRuby => 'Ruby';
	@override String get accentCrimson => 'Crimson';
	@override String get accentPink => 'Pink';
	@override String get accentPlum => 'Plum';
	@override String get accentPurple => 'Purple';
	@override String get accentViolet => 'Violet';
	@override String get accentIris => 'Iris';
	@override String get accentIndigo => 'Indigo';
	@override String get accentBlue => 'Blue';
	@override String get accentCyan => 'Cyan';
	@override String get accentTeal => 'Teal';
	@override String get accentJade => 'Jade';
	@override String get accentGreen => 'Green';
	@override String get accentGrass => 'Grass';
	@override String get accentOrange => 'Orange';
	@override String get accentGray => 'Gray';
	@override String get accentPreviewLight => 'Light preview';
	@override String get accentPreviewDark => 'Dark preview';
	@override String get accentPreviewAction => 'New entry';
	@override String get accentPreviewTag => 'Daily';
	@override String get accentPreviewTagMuted => 'Notes';
	@override String get accentPreviewProgress => 'Monthly entries';
	@override String get language => 'Language';
	@override String get homeNavigatorDiary => 'Diary';
	@override String get homeNavigatorAssistant => 'Assistant';
	@override String get homePageAddDiaryButton => 'Create an entry';
	@override String get categoryDeletedReset => 'Category deleted, showing all entries';
	@override String get tagFilterReset => 'Tag renamed or deleted, showing all entries';
	@override String get languageSystem => 'Follow system';
	@override String get languageSimplifiedChinese => '简体中文';
	@override String get languageEnglish => 'English';
	@override String get settingsTitle => 'Settings';
	@override String get sectionData => 'Data';
	@override String get recycle => 'Recycle bin';
	@override String get syncBackup => 'Sync and backup';
	@override String get categoryManager => 'Categories';
	@override String get placeManager => 'Places';
	@override String get mapTitle => 'Footprints';
	@override String get sectionDisplay => 'Display';
	@override String get diarySettings => 'Entry preferences';
	@override String get themeMode => 'Theme';
	@override String get fontStyle => 'Font';
	@override String get hapticsTitle => 'Haptic feedback';
	@override String get hapticsSubtitle => 'Tactile feedback for controls and status changes';
	@override String get sectionPrivacy => 'Privacy';
	@override String get backgroundPrivacy => 'Hide content in the app switcher';
	@override String get backgroundPrivacySubtitle => 'Blur the screen when the app goes to the background';
	@override String get sectionMore => _root.common.more;
	@override String get about => 'About';
	@override String get services => 'Third-party services';
	@override String get themeModeSystem => 'Follow system';
	@override String get themeModeLight => 'Light';
	@override String get themeModeDark => 'Dark';
	@override String homeSelected({required Object count}) => '${count} selected';
	@override String get homeNothingToDelete => 'Nothing to delete';
	@override String homeMovedToRecycle({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: 'Moved 1 entry to the recycle bin',
		other: 'Moved ${count} entries to the recycle bin',
	);
	@override String get aboutCheckUpdate => 'Check for updates';
	@override String get aboutUpToDate => 'You are on the latest version';
	@override String aboutUpdateAvailable({required Object version}) => 'Version ${version} is available';
	@override String get aboutUpdateDownload => 'Download';
	@override String get aboutUpdateFailed => 'Could not check for updates, try again later';
	@override String get aboutSource => 'Source code';
	@override String get noLicenses => 'No licenses available';
	@override String get aboutLicenses => 'Open source licenses';
	@override String get aboutPrivacy => 'Privacy policy';
	@override String get fontTitle => 'Fonts';
	@override String get fontImportSubtitle => 'Import a ttf / otf font; long-press to remove one';
	@override String get fontPreview => 'Preview';
	@override String get fontPreviewSubtitle => 'Text size follows your system setting — the app no longer has its own';
	@override String get fontSystem => 'System';
	@override String get fontDeleteTitle => 'Remove this font';
	@override String fontDeleteMessage({required Object name}) => 'Remove the font “${name}”?';
	@override String get fontVariable => 'Variable';
	@override String get fontAdd => 'Add';
	@override String get fontPreviewTitle => 'Pangrams';
	@override String get fontPreviewText => 'The quick brown fox jumps over the lazy dog.\nPack my box with five dozen liquor jugs.\nHow vexingly quick daft zebras jump!\nSphinx of black quartz, judge my vow.\nWaltz, bad nymph, for quick jigs vex.\nThe five boxing wizards jump quickly.';
	@override String get diaryPrefsEditor => 'Editor';
	@override String get firstLineIndent => 'Indent the first line';
	@override String get showWritingTime => 'Show writing time';
	@override String get showWordCount => 'Show word count';
	@override String get diaryPrefsWeather => 'Weather & location';
	@override String get autoWeather => 'Record the weather';
	@override String get autoWeatherSubtitle => 'Fetched from QWeather when you start an entry';
	@override String get autoPosition => 'Record the location';
	@override String get autoPositionSubtitle => 'City looked up via QWeather when you start an entry';
	@override String get autoNearestPlace => 'Match saved places';
	@override String get autoNearestPlaceSubtitle => 'When you start an entry near a saved place, use it instead of the city';
	@override String get qweatherRequired => 'Set up QWeather first';
	@override String get qweatherSetup => 'Set up';
	@override String get servicesAssistant => 'AI assistant';
	@override String get servicesQweather => 'QWeather';
	@override String get servicesQweatherHostHint => 'devapi.qweather.com, or your own';
	@override String get servicesMap => 'Map';
	@override String get servicesSaved => _root.common.saved;
	@override String get servicesSaveFailed => 'Could not save, please try again';
	@override String get dashJournalDays => 'Days journaling';
	@override String get dashWordCount => 'Words';
	@override String get dashCategoryCount => 'Categories';
	@override String get dashTagCount => 'Tags';
	@override String get homeNavigatorMe => 'Me';
	@override String get meTitle => 'Me';
	@override String get meYearLabel => 'Past year';
	@override String meThisMonth({required Object count}) => '${count} this month';
	@override String meStreak({required Object count}) => '${count}-day streak';
	@override String get meHeatmapHint => 'Tap a square to see that day';
	@override String get meHeatmapEmpty => 'Write your first entry to light up a square';
	@override String get meHeatmapSemantics => 'Writing heatmap';
	@override String get meDayNothing => 'Nothing written';
	@override String get meLegendLess => 'Less';
	@override String get meLegendMore => 'More';
	@override String get meSectionRecall => 'Revisit';
	@override String get meSectionManage => 'Manage';
	@override String get meCalendar => 'Calendar';
	@override String get sectionFeature => 'Features';
	@override String get assistantEntry => 'AI assistant';
	@override String get assistantStatusOff => 'Off';
	@override String get stressTitle => 'Stress-test data (debug)';
	@override String get stressSubtitle => 'Generate or remove randomly linked entries for graph performance tests';
	@override String get stressDialogTitle => 'Stress-test data';
	@override String stressDialogMessage({required Object min, required Object max, required Object prefix}) => 'For pushing the knowledge graph and friends to their limits. Each entry links to ${min}–${max} random others and starts with “${prefix}”, so they can all be removed in one go.';
	@override String get stressClear => 'Remove';
	@override String get stressGenerate => 'Generate';
	@override String get stressCountTitle => 'How many';
	@override String stressCountRange({required Object min, required Object max}) => 'Pick a number between ${min} and ${max}';
	@override String get stressGenerating => 'Generating';
	@override String get stressGenerateFailed => 'Could not generate them';
	@override String stressGenerated({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: 'Generated 1 linked entry',
		other: 'Generated ${count} linked entries',
	);
	@override String get stressEmpty => 'No stress-test entries';
	@override String get stressClearing => 'Removing';
	@override String get stressClearFailed => 'Could not remove them';
	@override String stressCleared({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: 'Removed 1 stress-test entry',
		other: 'Removed ${count} stress-test entries',
	);
	@override String get repairTitle => 'Repair data';
	@override String get repairSubtitle => 'Check and repair derived entry data';
	@override String get repairMessage => 'Scans every entry to regenerate card previews and media references, clear dangling categories and rebuild the search index. Your text is never modified.';
	@override String get repairStart => 'Start';
	@override String get repairRunning => 'Repairing…';
	@override String get repairFailed => 'The repair failed';
	@override String repairScanned({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: 'Scanned 1 entry.',
		other: 'Scanned ${count} entries.',
	);
	@override String get repairAllGood => 'Everything checks out — nothing to repair.';
	@override String repairFixed({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: 'Repaired 1 entry:',
		other: 'Repaired ${count} entries:',
	);
	@override String repairFixedPreview({required Object count}) => '· card preview: ${count}';
	@override String repairFixedMedia({required Object count}) => '· media references: ${count}';
	@override String repairReindexed({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: 'Search index rebuilt (1 entry).',
		other: 'Search index rebuilt (${count} entries).',
	);
	@override String get repairDoneTitle => 'Repair finished';
	@override String get repairOk => 'Got it';
	@override String get imageOptimizeTitle => 'Optimize images';
	@override String get imageOptimizeSubtitle => 'Convert legacy HEIC photos and build missing thumbnails';
	@override String get imageOptimizeMessage => 'HEIC photos in your entries will be converted to JPG (the original file is removed and references updated), then thumbnails are built for every image. This can take a few minutes with a large library; please keep the app open.';
	@override String get imageOptimizeStart => 'Start';
	@override String get imageOptimizeRunning => 'Processing images';
	@override String get imageOptimizeDoneTitle => 'Done';
	@override String imageOptimizeScanned({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: 'Checked 1 image.',
		other: 'Checked ${count} images.',
	);
	@override String imageOptimizeConverted({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: 'Converted 1 HEIC photo to JPG.',
		other: 'Converted ${count} HEIC photos to JPG.',
	);
	@override String imageOptimizeConvertFailed({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: '1 could not be converted (damaged or unreadable) and was left as is.',
		other: '${count} could not be converted (damaged or unreadable) and were left as is.',
	);
	@override String get imageOptimizeThumbs => 'Thumbnails are ready.';
	@override String get imageOptimizeFailed => 'Image optimization failed';
	@override String get imageOptimizeOk => 'OK';
	@override String get fontNameFailed => 'Could not read the font name';
	@override String get fontExists => 'That font is already installed';
	@override String get routeErrorTitle => 'Page not found';
	@override String get routeErrorBackHome => 'Back to home';
	@override String get sectionPreferences => 'Preferences';
	@override String get sectionSmartServices => 'AI and services';
	@override String get settingsGeneral => 'General';
	@override String get settingsAppearance => 'Appearance';
	@override String get settingsDiaryAndEditor => 'Diary & editor';
	@override String get settingsPrivacyAndLock => 'Privacy & lock';
	@override String get settingsSyncAndBackup => 'Sync & backup';
	@override String get appLanguage => 'App language';
	@override String get fontSystemDefault => 'System default';
	@override String get fontSample => 'White ducks swim in a yellow pond.\nGreen sorghum rises overhead.\nWhere can I put this restless heart?\nA narrow path through the fields, this August sorrow.\nThe sky was washed by last night\'s rain; the ridge\nCatches the sun and leaves a patch of shade.';
	@override String get accentPresets => 'Preset colors';
	@override String get aboutLegal => 'Project and legal information';
	@override String aboutVersion({required Object value}) => 'Version ${value}';
	@override String licenseSearchPackages({required Object count}) => 'Search packages (${count})';
	@override String licenseCount({required Object count}) => 'Licenses · ${count}';
	@override String licenseIndex({required Object index, required Object total}) => 'License ${index} of ${total}';
	@override String get licenseCopyAll => 'Copy full text';
	@override String get licenseIntro => 'Moodiary is free software licensed under the GNU Affero General Public License v3.0. Below are the open-source Dart, Rust, and JavaScript packages included in this build.';
	@override String get servicesQweatherKeyTitle => 'QWeather API key';
	@override String get servicesQweatherKeyHint => 'Used to record the weather in entries. The key stays in secure storage on this device.';
	@override String get servicesApiHost => 'API host';
	@override String get sectionGeneral => 'General';
}

// Path: assistant
class _Translations$assistant$en extends Translations$assistant$zh {
	_Translations$assistant$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get chats => 'Chats';
	@override String get toggleChats => 'Toggle chat list';
	@override String get renameChat => 'Rename chat';
	@override String get deleteChat => 'Delete chat';
	@override String get pendingApproval => 'Pending';
	@override String get connectHint => 'Connect a model to search, organize and review your diary.';
	@override String get keyPrivacy => 'Your API key stays in secure storage on this device and is never uploaded to Moodiary servers.';
	@override String get stopAndSwitch => 'Stop generating and switch chats?';
	@override String get partialReply => 'The reply so far will be saved.';
	@override String get discardDraft => 'Discard this draft?';
	@override String get discardHint => 'Switching chats clears unsent content.';
	@override String get settingFunctionAIAssistant => 'AI assistant';
	@override String get diaryEdit => _root.common.edit;
	@override String get inputHint => 'Say something…';
	@override String get scrollToBottom => 'Scroll to bottom';
	@override String get send => 'Send';
	@override String get notConfiguredBanner => 'No model provider configured yet. Tap to set up.';
	@override String get needProvider => 'Please add and select an available provider in Model Providers first.';
	@override String get needApiKey => 'Please set the API key in Model providers first.';
	@override String get settingTitle => 'AI assistant settings';
	@override String modelSwitched({required Object model}) => 'Switched to ${model}';
	@override String get providerEntryLoading => 'Loading…';
	@override String get providerEntryEmpty => 'No provider yet, tap to add one';
	@override String get providerEntryDefaultGone => 'The default provider is gone, tap to choose another';
	@override String get copied => 'Copied';
	@override String get copyTooltip => _root.common.copy;
	@override String get newChat => 'New chat';
	@override String get menuCompactNow => 'Compact history';
	@override String get menuSettings => 'Assistant settings';
	@override String get compactedNow => 'Earlier messages compacted';
	@override String get compactNothing => 'Nothing to compact';
	@override String get compactFailed => 'Compaction failed, try again later';
	@override String providerKeyMissingBanner({required Object name}) => '“${name}” has no API key. Tap to add one';
	@override String providerMissingBanner({required Object name}) => 'The original provider was deleted; answering with “${name}”. Tap to pick another';
	@override String get modelSwitchTitle => 'Switch model';
	@override String modelSwitchNoImages({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: 'This model cannot read images; 1 image in the history will be skipped.',
		other: 'This model cannot read images; ${count} images in the history will be skipped.',
	);
	@override String get modelSwitchDropPending => 'The selected image will be removed.';
	@override String get modelSwitchSmallerContext => 'This model has a smaller context; the history will be compacted before sending.';
	@override String get modelSwitchConfirm => 'Switch anyway';
	@override String get enableAssistant => 'Enable assistant';
	@override String get entryPointsHidden => 'Entry points hidden';
	@override String get noModelConnected => 'No model connected';
	@override String get connectModel => 'Connect a model';
	@override String get hideAssistant => 'Hide assistant';
	@override String get assistantHidden => 'Assistant hidden';
	@override String get historyEmpty => 'No chats yet';
	@override String get historyToday => _root.common.today;
	@override String get historyLast7 => 'Last 7 days';
	@override String get historyEarlier => 'Earlier';
	@override String get historyModelUnset => 'Not set';
	@override String get stop => 'Stop generating';
	@override String get regenerate => 'Regenerate';
	@override String get thinking => 'Thinking…';
	@override String get protocolTitle => 'Protocol';
	@override String get protocolSwitchTitle => 'Switch protocol?';
	@override String get protocolSwitchMessage => 'Switching protocols will clear the configured models.';
	@override String get protocolOpenAiCompletions => 'OpenAI /chat/completions';
	@override String get protocolOpenAiResponses => 'OpenAI /responses';
	@override String get protocolAnthropicMessages => 'Anthropic /messages';
	@override String get modelListFetch => 'Fetch models from endpoint';
	@override String get modelListNeedKey => 'Enter an API key first';
	@override String get modelListManualHint => 'You can enter a model id by hand';
	@override String modelListFetched({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: 'Found 1 model',
		other: 'Found ${count} models',
	);
	@override String get netTimeout => 'Connection timed out';
	@override String get netUnreachable => 'Network unavailable — check your connection';
	@override String netStatus({required Object code}) => 'Server returned ${code}';
	@override String get netDecode => 'Couldn\'t read the response';
	@override String get netUnknown => 'Request failed';
	@override String get reasoningOff => 'No thinking';
	@override String get reasoningLevelMinimal => 'Minimal';
	@override String get reasoningLevelLow => 'Low';
	@override String get reasoningLevelMedium => 'Medium';
	@override String get reasoningLevelHigh => 'High';
	@override String get reasoningLevelMax => 'Max';
	@override String thoughtFor({required Object duration}) => 'Thought for ${duration}s';
	@override String get tool => 'Tools';
	@override String get toolSectionNote => 'Tools follow the permission mode: reads run at once, writes ask according to the mode. Note what deletion does: an entry goes to the recycle bin, a saved fact is gone for good.';
	@override String get personalSectionTitle => 'Personalization';
	@override String get notesTitle => 'Notes for the assistant';
	@override String get notesEmpty => 'Not set';
	@override String get notesLede => 'Notes the assistant reads in every conversation: how to address you, preferences, things to avoid.';
	@override String get notesFieldLabel => 'Notes';
	@override String get notesSaved => _root.common.saved;
	@override String get memoryTitle => 'Assistant memory';
	@override String get savedMemories => 'Saved memories';
	@override String memoryCount({required Object count}) => '${count}';
	@override String get memoryTileSubtitle => 'When on, the assistant keeps what you tell it, on this device only';
	@override String get memoryLede => 'What the assistant saved about you. It lives only on this device, and never leaves in a sync or an export.';
	@override String get memorySearchHint => 'Search memories';
	@override String memoryMeta({required Object date, required Object source}) => '${date} · ${source}';
	@override String get memorySourceSaid => 'you said it';
	@override String get memorySourceAsked => 'you asked me to';
	@override String get memoryKindPreference => 'Preference';
	@override String get memoryKindTheme => 'Theme';
	@override String get memoryKindGoal => 'Goal';
	@override String get memoryKindFact => 'Fact';
	@override String get memoryDeleteTitle => 'Delete this memory?';
	@override String memoryDeleteMessage({required Object text}) => '“${text}” is deleted for good and the assistant will not recall it again.';
	@override String get memoryClearTitle => 'Clear every memory?';
	@override String get memoryClearMessage => 'Everything the assistant saved is deleted for good. This cannot be undone.';
	@override String get memoryClearConfirm => 'Clear all';
	@override String get memoryEdit => _root.common.edit;
	@override String get memoryEditTitle => 'Edit memory';
	@override String get memoryFieldText => 'Text';
	@override String get memoryFieldKind => 'Kind';
	@override String get memoryEmpty => 'Nothing saved yet';
	@override String get memoryEmptyDes => 'Say “remember that…” in a chat, or tell the assistant about a habit, and it saves it.';
	@override String get memoryNoMatch => 'No memory matches';
	@override String get toolSearchTitle => 'Search entries';
	@override String get toolSearchDes => 'Find your local entries by keyword or browse them by date and category.';
	@override String get toolGetTitle => 'Read full entry';
	@override String get toolGetDes => 'Read the full text of entries by ID, several at a time.';
	@override String get toolOverviewTitle => 'Diary overview';
	@override String get toolOverviewDes => 'Counts your entries in total and per category, and their date span.';
	@override String get toolCreateTitle => 'Create entry';
	@override String get toolCreateDes => 'Saves content as a new local entry when you ask.';
	@override String get toolUpdateTitle => 'Edit entry';
	@override String get toolUpdateDes => 'Change the body, mood or category of entries, several at a time.';
	@override String get toolDeleteTitle => 'Delete entry';
	@override String get toolDeleteDes => 'Move entries to the recycle bin, where you can restore them.';
	@override String get toolListCategoriesTitle => 'View categories';
	@override String get toolListCategoriesDes => 'Lists all of your diary categories.';
	@override String get toolCreateCategoryTitle => 'Create category';
	@override String get toolCreateCategoryDes => 'Add diary categories.';
	@override String get toolUpdateCategoryTitle => 'Rename category';
	@override String get toolUpdateCategoryDes => 'Rename categories.';
	@override String get toolDeleteCategoryTitle => 'Delete category';
	@override String get toolDeleteCategoryDes => 'Delete categories, only while they hold no entries.';
	@override String get toolRecallMemoryTitle => 'Recall memory';
	@override String get toolRecallMemoryDes => 'Look up saved long-term facts about you when they are needed.';
	@override String get toolRememberTitle => 'Remember a fact';
	@override String get toolRememberDes => 'Save durable facts about you — lasting preferences, recurring themes, ongoing goals — so they can be recalled in later chats.';
	@override String get toolForgetTitle => 'Forget a memory';
	@override String get toolForgetDes => 'Delete saved memories.';
	@override String get compactionNotice => 'Earlier messages summarized to save context';
	@override String get compactionSheetTitle => 'Context summary';
	@override String get compactionSheetNote => 'To save context, earlier messages are folded into the summary below before being sent to the model. The full messages are kept in this conversation and you can still scroll back to them.';
	@override String get compactionRestore => 'Send full history again';
	@override String get disclaimerTitle => 'Before you start';
	@override String get disclaimerContent => 'The Moodiary assistant is powered by third-party large language models. Please be aware:\n\n• AI-generated content may be inaccurate, incomplete, or even misleading. Do not rely on it as professional (medical, psychological, legal, or financial) advice, or as the basis for any important decision.\n\n• When you send a message, your input is sent to the model provider you configured. When the assistant uses the diary tools, relevant local diary excerpts are sent as well in order to generate a reply. It is up to you to decide whether to trust that provider.\n\n• Your API key is stored only in local secure storage and is never uploaded to Moodiary\'s servers.\n\nBy continuing, you acknowledge and accept the risks above.';
	@override String get disclaimerLocalContent => 'The Moodiary local assistant runs offline on this device. Please be aware:\n\n• AI-generated content may be inaccurate, incomplete, or even misleading. Do not rely on it as professional (medical, psychological, legal, or financial) advice, or as the basis for any important decision.\n\n• All inference runs locally on this device. Your messages and diary entries are never uploaded to third-party providers or Moodiary\'s servers.\n\nBy continuing, you acknowledge and accept the above.';
	@override String get disclaimerAgree => 'Agree & continue';
	@override String get disclaimerDecline => 'Not now';
	@override String get disclaimerGateTitle => 'Accept the disclaimer to use the assistant';
	@override String get disclaimerGateAction => 'View disclaimer';
	@override String get imageMessageLabel => '[Image]';
	@override String get citationRead => 'View entries';
	@override String get citationCreated => 'Create entry';
	@override String get citationUpdated => 'Edit entry';
	@override String get citationDeleted => 'Delete entry';
	@override String citationCount({required Object count}) => '${count}';
	@override String get emptyGreetingMorning => 'Good morning';
	@override String get emptyGreetingAfternoon => 'Good afternoon';
	@override String get emptyGreetingEvening => 'Good evening';
	@override String get emptySubtitle => 'What do you want to write down?';
	@override String get localModels => 'Local models';
	@override String get localNoChatModel => 'No chat model downloaded';
	@override String get localStart => 'Use a local model';
	@override String get localCloud => 'Use a cloud model';
	@override String get localKey => 'Requires an API key';
	@override String get localConnect => 'Connect';
	@override String get localOthers => 'Other local models';
	@override String localRequired({required Object gb}) => 'Requires ${gb} GB RAM or more';
	@override String localRequiredDiscrete({required Object vram, required Object ram}) => 'Requires ${vram} GB VRAM and ${ram} GB RAM';
	@override String localRequiredDiscreteTotal({required Object vram, required Object ram, required Object total}) => 'Requires ${vram} GB VRAM and ${ram} GB RAM (${total} GB combined)';
	@override String localContext({required Object k}) => '${k}K context';
	@override String get localChat => 'Chat models';
	@override String get localRecommended => 'Recommended';
	@override String get localThinking => 'Thinking';
	@override String localPreparing({required Object percent}) => 'Preparing ${percent}%';
	@override String localLoading({required Object percent}) => 'Loading model ${percent}%';
	@override String get localUnavailable => 'The original provider is unavailable on this device.';
	@override String get localHardwareUnsupported => 'Requires an Apple Silicon Mac with at least 16 GB of memory.';
	@override String get localHardwareUnsupportedWindows => 'Requires a Vulkan 1.2 GPU with at least 6 GB VRAM and 16 GB RAM.';
	@override String get localModelMissing => 'The previous local model was removed. Tap to switch to another downloaded local model.';
	@override String get localSkipped => 'I skipped that action. What would you like to do instead?';
	@override String get localContextFull => 'This conversation is too long. Shorten your question or start a new chat.';
	@override String get localCallTooLong => 'The action was too long to finish and did not run. Try splitting it into smaller parts.';
	@override String get localNoAnswer => 'I don’t have enough information to answer.';
	@override String get localOOM => 'Not enough memory. Close other apps or try a smaller model.';
	@override String get localOnly => 'This chat uses local models only. Start a new chat to use a cloud model.';
	@override String localMemory({required Object gb}) => 'Installed memory ${gb} GB';
	@override String localMemoryDiscrete({required Object vram, required Object ram}) => 'VRAM ${vram} GB · RAM ${ram} GB';
	@override String get localSearch => 'Search models';
	@override String get localSearchPurpose => 'For search and the assistant';
	@override String get localOther => _root.common.other;
	@override String get localSource => 'Model source';
	@override String get localSourceLocked => 'Pause downloads to switch';
	@override String localDelete({required Object name}) => 'Delete the ${name} model?';
	@override String get localDeleteHint => 'This also removes partial downloads. Your entries are kept.';
	@override String get localImport => 'Import model';
	@override String localImportDone({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: 'Imported 1 model file',
		other: 'Imported ${count} model files',
	);
	@override String get localImportExisting => 'Selected model files are already installed';
	@override String get localImportNoMatch => 'No matching model files found';
	@override String get modelProviderTitle => 'Model providers';
	@override String get modelProviderAdd => 'Add';
	@override String get modelProviderNoKey => 'No key';
	@override String get modelProviderEmptyTitle => 'No model providers yet';
	@override String get modelProviderEmptyHint => 'Tap Add at the bottom right to create one';
	@override String get modelProviderDeleteTitle => 'Delete provider';
	@override String modelProviderDeleteContent({required Object name}) => 'Delete “${name}”? Its API key will be removed too.';
	@override String modelProviderDeleteAffects({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: '1 conversation uses it; it will answer with the default provider afterwards.',
		other: '${count} conversations use it; they will answer with the default provider afterwards.',
	);
	@override String get modelProviderDeleted => _root.common.deleted;
	@override String get modelProviderEditNew => 'Add provider';
	@override String get modelProviderEditEdit => 'Edit provider';
	@override String get modelProviderNameHint => 'e.g. DeepSeek / local Ollama';
	@override String get modelProviderBaseUrl => 'Base URL';
	@override String get modelProviderBaseUrlHint => 'Leave empty to use the official endpoint';
	@override String get modelProviderApiKey => 'API key';
	@override String get modelProviderApiKeyHintSet => 'Configured, leave empty to keep unchanged';
	@override String get modelProviderApiKeyHintUnset => 'Paste API key';
	@override String get modelProviderNeedName => 'Please enter a name';
	@override String get modelProviderNeedModel => 'Please enter a model';
	@override String get modelProviderSaved => _root.common.saved;
	@override String get modelProviderGetApiKey => 'Get API key';
	@override String get llmPickerTitle => 'Choose provider';
	@override String get llmPickerCustomDes => 'Configure a provider manually';
	@override String get llmPickerRefresh => 'Refresh';
	@override String get llmPickerRefreshed => 'Updated';
	@override String get llmPickerLoadFailed => 'Failed to load';
	@override String llmPickerModelCount({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: '1 model',
		other: '${count} models',
	);
	@override String llmPickerUpdatedAt({required Object time}) => 'Updated ${time}';
	@override String get llmPickerEmpty => 'No preset providers available';
	@override String get llmPickerDataSource => 'Data from models.dev';
	@override String get llmPickerSearchHint => 'Search providers';
	@override String get modelProviderPickModel => 'Choose a model';
	@override String get modelProviderBadgeReasoning => 'Reasoning';
	@override String get modelProviderBadgeVision => 'Vision';
	@override String get modelProviderSearchModelHint => 'Search models';
	@override String get modelProviderNoModelMatch => 'No matching models';
	@override String get modelProviderFillKey => 'Add key';
	@override String get modelProviderManage => 'Manage providers';
	@override String get modelCatalogMissing => 'No model catalog yet';
	@override String get modelCatalogDownload => 'Download model catalog';
	@override String modelCatalogUpdatedAt({required Object time}) => 'Catalog updated ${time}';
	@override String get modelNotInCatalog => 'Not in catalog';
	@override String get summaryLoading => 'Loading…';
	@override String get summaryNoProvider => 'No model provider configured';
	@override String get summaryKeySet => 'Key set';
	@override String get summaryKeyUnset => 'No key';
	@override String get summaryTitle => 'AI assistant setup';
	@override String streamError({required Object error}) => '\n(error: ${error})';
	@override String requestFailed({required Object error}) => '(request failed: ${error})';
	@override String get modelProviderDefault => 'Default';
	@override String get modelProviderDefaultModel => 'Default model';
	@override String modelListCount({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: '1 model',
		other: '${count} models',
	);
	@override String get modelListUpdate => 'Update list';
	@override String get modelListEmpty => 'No models available yet';
	@override String get modelDeprecated => 'Retired';
	@override String get composerFullscreen => 'Full-screen editor';
	@override String get toolArgs => 'Arguments';
	@override String get toolResult => 'Result';
	@override String get permissionTitle => 'Permissions';
	@override String get permissionConfirm => 'Ask before changes';
	@override String get permissionConfirmDes => 'Asks before creating, editing or deleting';
	@override String get permissionAuto => 'Auto edit';
	@override String get permissionAutoDes => 'Asks only before overwriting text or deleting for good';
	@override String get permissionFull => 'Full access';
	@override String get permissionFullDes => 'Runs everything without asking';
	@override String get permissionSessionOnly => 'Only for this conversation';
	@override String get approvalSkip => 'Skip';
	@override String get approvalOrReply => 'or just reply';
	@override String get approvalConfirmCreate => 'Create';
	@override String get approvalConfirmUpdate => 'Apply';
	@override String approvalConfirmUpdateCount({required Object count}) => 'Apply to ${count}';
	@override String get approvalOverwrite => 'Overwrite text';
	@override String get approvalConfirmTrash => 'Move to recycle bin';
	@override String get approvalConfirmDelete => _root.common.delete;
	@override String get approvalConfirmRemember => 'Remember';
	@override String get approvalFieldCategory => _root.common.category;
	@override String get approvalFieldContent => 'Text';
	@override String get approvalFieldAppend => 'Append';
	@override String get approvalFieldPrepend => 'Prepend';
	@override String get approvalFieldName => _root.common.name;
	@override String get approvalNoCategory => 'Uncategorized';
	@override String approvalContentNew({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: 'about 1 character',
		other: 'about ${count} characters',
	);
	@override String approvalContentRewrite({required Object from, required Object to}) => 'Full rewrite, about ${from} → ${to} characters';
	@override String get approvalOverwriteWarning => 'Overwrites the current text; there is no version history to go back to';
	@override String get approvalIrreversible => 'Cannot be undone';
	@override String approvalDiaryCount({required num count}) => _root.common.entryCount(count: count);
	@override String approvalItemCount({required num count}) => _root.common.itemCount(count: count);
	@override String approvalCategoryTo({required Object name}) => 'category → ${name}';
	@override String approvalMore({required Object count}) => '${count} more';
	@override String get toolAwaitingConfirm => 'Waiting for you';
	@override String get toolSkipped => 'Skipped';
	@override String get truncatedNotice => 'Reply was cut short';
	@override String get continueTurn => 'Continue';
	@override String get errorMaxTurns => 'Ran out of tool turns — try a narrower question';
	@override String get errorUnknownTool => 'The model called a tool that does not exist';
	@override String get errorCancelled => 'Stopped';
	@override String get toolDone => 'Done';
	@override String get toolFailed => 'Failed';
	@override String get toolNoMatch => 'No matches';
	@override String toolMatched({required num count}) => _root.common.entryCount(count: count);
	@override String toolRead({required Object count}) => '${count} in full';
	@override String toolListed({required num count}) => _root.common.itemCount(count: count);
	@override String get toolUpdated => 'Updated';
	@override String get toolTrashed => 'Moved to recycle bin';
	@override String toolTrashedCount({required Object count}) => '${count} moved to recycle bin';
	@override String toolBatchDiaries({required num count}) => _root.common.entryCount(count: count);
	@override String toolBatchItems({required num count}) => _root.common.itemCount(count: count);
	@override String get toolDeleted => _root.common.deleted;
	@override String get toolLinksTitle => 'Entry links';
	@override String get toolLinksDes => 'Read linked entries and backlinks';
	@override String get toolTagsTitle => 'Tags';
	@override String get toolTagsDes => 'List tags and entry counts';
	@override String toolBatchOutcome({required Object succeeded, required Object failed}) => '${succeeded} succeeded · ${failed} failed';
	@override String get approvalFieldMood => 'Mood';
	@override String get approvalFieldTags => 'Tags';
	@override String get approvalFieldTime => 'Date and time';
	@override String get approvalFieldColor => 'Color';
	@override String get approvalCleared => 'Cleared';
	@override String get builtInTools => 'Built-in tools';
	@override String availableToolsCount({required Object count}) => '${count} available';
	@override String get defaultProvider => 'Default provider';
	@override String get providers => 'Providers';
	@override String providerCount({required Object count}) => 'Configured (${count})';
	@override String searchMemoryCount({required Object count}) => 'Search memories (${count})';
	@override String get providerKeysHint => 'API keys stay in secure storage on this device and are excluded from sync and exports.';
	@override String get makeDefault => 'Set as default';
	@override String get presetCatalog => 'Presets';
	@override String get notesPrivacy => 'Notes are stored locally and sent to the selected provider as system instructions when you start a conversation.';
	@override String saveChangesKey({required Object key}) => 'Edited · Press ${key} to save';
	@override String availableModelsCount({required Object count}) => 'Available models (${count})';
	@override String get customModelAdd => 'Add model';
	@override String get customModelEdit => 'Edit model';
	@override String get customModelId => 'Model ID';
	@override String get customModelDisplayName => 'Display name';
	@override String get customModelDisplayNameHint => 'Optional';
	@override String get customModelContextLimit => 'Context window';
	@override String get customModelOutputLimit => 'Max output';
	@override String get customModelLimitInvalid => 'Enter a positive integer';
	@override String get customModelOutputExceedsContext => 'Cannot exceed context window';
	@override String get contextWindowTitle => 'Context window';
	@override String get contextCompact => 'Compact';
	@override String get contextRestore => 'Restore';
	@override String contextUsedPercent({required Object percent}) => '${percent}% used';
	@override String contextUsedTokens({required Object used, required Object limit}) => '${used} / ${limit} tokens';
	@override String get contextSystemTools => 'Instructions & tools';
	@override String get contextConversation => 'Conversation';
	@override String get contextAvailable => 'Available';
	@override String get addContextTitle => 'Add context';
	@override String get addContextFile => _root.common.file;
	@override String get addContextImage => _root.common.image;
	@override String get fileTooLarge => 'File is too large (max 512 KB)';
	@override String get fileUnsupportedText => 'Unsupported file (plain text only)';
	@override String fileLimitReached({required num max}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(max,
		one: 'At most 1 file can be attached',
		other: 'At most ${max} files can be attached',
	);
}

// Path: common
class _Translations$common$en extends Translations$common$zh {
	_Translations$common$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get ok => 'OK';
	@override String get openFailed => 'No app can open this file';
	@override String get weatherSunny => 'Sunny';
	@override String get weatherCloudy => 'Cloudy';
	@override String get weatherOvercast => 'Overcast';
	@override String get weatherShowerRain => 'Showers';
	@override String get weatherLightRain => 'Light rain';
	@override String get weatherModerateRain => 'Moderate rain';
	@override String get weatherHeavyRain => 'Heavy rain';
	@override String get weatherStorm => 'Storm';
	@override String get weatherThundershower => 'Thundershower';
	@override String get weatherLightSnow => 'Light snow';
	@override String get weatherHeavySnow => 'Heavy snow';
	@override String get weatherSleet => 'Sleet';
	@override String get weatherFoggy => 'Fog';
	@override String get weatherHaze => 'Haze';
	@override String get weatherHot => 'Hot';
	@override String get weatherCold => 'Cold';
	@override String get cancel => 'Cancel';
	@override String get undo => 'Undo';
	@override String get more => 'More';
	@override String get custom => 'Custom';
	@override String get save => 'Save';
	@override String get media => 'Media';
	@override String get audio => 'Audio';
	@override String get video => 'Video';
	@override String get category => 'Category';
	@override String get name => 'Name';
	@override String get delete => 'Delete';
	@override String get loadFailed => 'Something went wrong';
	@override String get untitled => 'Untitled';
	@override String get retry => 'Retry';
	@override String categoryCount({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: '1 category',
		other: '${count} categories',
	);
	@override String get fileName => 'File name';
	@override String get close => 'Close';
	@override String get appName => 'Moodiary';
	@override String get configured => 'Configured';
	@override String get notConfigured => 'Not configured';
	@override String get copied => 'Copied to clipboard';
	@override String get legacySceneStudy => 'Studying';
	@override String get legacySceneWork => 'Working';
	@override String get legacySceneTravel => 'Traveling';
	@override String get legacySceneSports => 'Workout';
	@override String get legacySceneFood => 'Yummy';
	@override String get legacySceneSlacking => 'Slacking';
	@override String get moodAwful => 'Awful';
	@override String get moodBad => 'Bad';
	@override String get moodOkay => 'Okay';
	@override String get moodGood => 'Good';
	@override String get moodGreat => 'Great';
	@override String get moodUnset => 'Not recorded';
	@override String get details => 'Details';
	@override String get detailsPane => 'Details pane';
	@override String get date => 'Date';
	@override String get selectAll => 'Select all';
	@override String get done => 'Done';
	@override String get clear => 'Clear';
	@override String get reset => 'Reset';
	@override String dropMore({required Object count}) => '+${count} more';
	@override String get saved => 'Saved';
	@override String get deleted => 'Deleted';
	@override String get copy => 'Copy';
	@override String get edit => 'Edit';
	@override String get rename => 'Rename';
	@override String get today => 'Today';
	@override String get other => 'Other';
	@override String get image => 'Image';
	@override String get file => 'File';
	@override String get listSep => ', ';
	@override String entryCount({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: '1 entry',
		other: '${count} entries',
	);
	@override String itemCount({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: '1 item',
		other: '${count} items',
	);
}

// Path: desktop
class _Translations$desktop$en extends Translations$desktop$zh {
	_Translations$desktop$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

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
	@override String get fileMenu => _root.common.file;
	@override String get editMenu => _root.common.edit;
}

// Path: diary
class _Translations$diary$en extends Translations$diary$zh {
	_Translations$diary$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get graphGlobal => 'All entries';
	@override String get graphEgo => 'Current entry';
	@override String get graphPreview => 'Node preview';
	@override String get graphBack => 'Back to diaries';
	@override String get graphFit => 'Fit';
	@override String get tabViewEmpty => 'Nothing here yet';
	@override String get pageViewModeButton => 'View mode';
	@override String get categoryNoCategory => 'No category';
	@override String get allCategories => 'All categories';
	@override String get allTags => 'All tags';
	@override String get categoryAll => 'All';
	@override String get categoryColorLabel => 'Color';
	@override String get search => 'Search';
	@override String searchResult({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: 'Total 1 entry',
		other: 'Total ${count} entries',
	);
	@override String searchTime({required Object ms}) => '${ms}ms';
	@override String get rangeAll => 'All time';
	@override String get rangeLast30 => 'Last 30 days';
	@override String get rangeThisYear => 'This year';
	@override String get semanticSearch => 'Semantic search';
	@override String get semanticNeedsModel => 'Needs a model';
	@override String get showSemantic => 'Show related entries';
	@override String get showSemanticHint => 'List entries with a similar meaning below keyword matches';
	@override String get keywordMatches => 'Keyword matches';
	@override String get semanticMatches => 'Related by meaning';
	@override String indexing({required Object percent}) => 'Indexing ${percent}%';
	@override String get modelWaiting => 'Waiting';
	@override String get modelDownloading => 'Downloading';
	@override String get modelPaused => 'Paused';
	@override String get modelVerifying => 'Verifying';
	@override String get modelDeleting => 'Deleting';
	@override String get modelNetwork => 'Network interrupted';
	@override String get modelDamaged => 'Damaged file. Download again.';
	@override String modelDisk({required Object size}) => 'Free up another ${size}';
	@override String get modelFileError => 'Could not read or write file';
	@override String get modelPause => 'Pause';
	@override String get modelResume => 'Resume download';
	@override String get modelDownload => 'Download';
	@override String modelSpeed({required Object speed}) => '${speed} MB/s';
	@override String get searchSortRelevance => 'Relevance';
	@override String get searchSortNewest => 'Newest';
	@override String get searchSortOldest => 'Oldest';
	@override String get searchNoResult => 'No matching entries';
	@override String get searchHistory => 'Search history';
	@override String get searchHistoryClear => 'Clear';
	@override String get searchHistoryEmpty => 'No search history yet';
	@override String get viewModeTitle => 'View';
	@override String get viewModeTimeline => 'Timeline';
	@override String get viewModeFeed => 'Feed';
	@override String get linkNotFound => 'Entry not found or deleted';
	@override String get knowledgeGraph => 'Knowledge graph';
	@override String graphNodesCount({required num nodes}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(nodes,
		one: '1 note',
		other: '${nodes} notes',
	);
	@override String graphEdgesCount({required num edges}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(edges,
		one: '1 link',
		other: '${edges} links',
	);
	@override String graphCount({required num nodes, required num edges}) => '${_root.diary.graphNodesCount(nodes: nodes)} · ${_root.diary.graphEdgesCount(edges: edges)}';
	@override String get graphTimeLast365 => 'Last 12 months';
	@override String get graphOpenDiary => 'Open entry';
	@override String get graphStyle => 'Layout style';
	@override String get graphStyleSparse => 'Sparse';
	@override String get graphStyleNormal => 'Standard';
	@override String get graphStyleDense => 'Dense';
	@override String get graphView => 'View';
	@override String get graphColorBy => 'Color by';
	@override String get time => 'Time';
	@override String get graphColorByPlain => 'Plain';
	@override String get graphShowLabels => 'Show entry previews';
	@override String get graphResetCamera => 'Fit to view';
	@override String get graphEmptyTitle => 'No links yet';
	@override String get graphEmptyDesc => 'Type [[ in an entry to reference another one, and they\'ll show up here';
	@override String get graphEmptyAction => 'Write an entry';
	@override String get graphFilterEmpty => 'No links match these filters';
	@override String get graphClearFilter => 'Clear filters';
	@override String get graphOutgoing => 'Outgoing';
	@override String get graphIncoming => 'Incoming';
	@override String graphOutgoingCount({required Object count}) => '${count} outgoing';
	@override String graphIncomingCount({required Object count}) => '${count} incoming';
	@override String get graphSetAsCenter => 'Center on this';
	@override String get graphBackToCenter => 'Recenter';
	@override String get graphLinks => 'Links';
	@override String get graphNoLocalLinks => 'This entry has no links yet';
	@override String get categorySearchHint => 'Search categories';
	@override String get drawerSearchHint => 'Search categories and tags';
	@override String get drawerNoMatch => 'No matching categories or tags';
	@override String get drawerNoCategories => 'No categories yet. Tap the icon on the right to add one.';
	@override String get drawerNoTags => 'No tags yet. Tap the icon on the right to add one.';
	@override String get categoryAllDiary => 'All entries';
	@override String get tags => 'Tags';
	@override String get tagManagerTitle => 'Tags';
	@override String get tagSearchHint => 'Search tags';
	@override String get tagEmpty => 'No tags yet';
	@override String get tagEmptyBody => 'Enter a name above to create a tag. It will appear here for you to use again.';
	@override String tagRemove({required Object name}) => 'Remove ${name}';
	@override String tagShowAll({required Object count}) => 'Show all ${count}';
	@override String get tagNew => 'New tag';
	@override String get tagNoMatch => 'No matching tags';
	@override String tagUsage({required num count, required Object date}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: '1 entry · Last used ${date}',
		other: '${count} entries · Last used ${date}',
	);
	@override String get tagExists => 'Tag already exists';
	@override String get tagMergeTitle => 'Merge tags';
	@override String tagMergeMessage({required num count, required Object target, required Object source}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: '#${target} already exists. The entry tagged #${source} will now show #${target}.',
		other: '#${target} already exists. The ${count} entries tagged #${source} will now show #${target}.',
	);
	@override String get tagDeleteTitle => 'Delete tag?';
	@override String tagDeleteMessage({required num count, required Object name}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: '1 entry will no longer show #${name}, nor will entries in the recycle bin.',
		other: '${count} entries will no longer show #${name}, nor will entries in the recycle bin.',
	);
	@override String get tagDeleteUnused => 'This tag cannot be recovered after deletion.';
	@override String get tagNameHint => 'Tag name';
	@override String get tagNameEmpty => 'The name cannot be empty';
	@override String get categoryNoMatch => 'No matching categories';
	@override String get categorySyncingPlaceholder => 'Syncing category…';
	@override String get categoryManageEntry => 'Manage categories';
	@override String get tagManageEntry => 'Manage tags';
	@override String drawerMoreTags({required Object count}) => '${count} more';
	@override String get sortTitle => 'Sort';
	@override String get sortNewestFirst => 'Newest first';
	@override String get sortOldestFirst => 'Oldest first';
	@override String get sortModifiedFirst => 'Recently edited first';
	@override String timelineMonthCount({required num count}) => _root.common.entryCount(count: count);
	@override String get rangeLast7 => 'Last 7 days';
	@override String get categoryManagerTitle => 'Categories';
	@override String categoryCreated({required Object name}) => 'Created “${name}”';
	@override String get categoryCreateFailed => 'Could not create it';
	@override String categoryRenamed({required Object name}) => 'Renamed to “${name}”';
	@override String get categoryRenameFailed => 'Could not rename it';
	@override String get categoryDeleteTitle => 'Delete this category?';
	@override String categoryDeleteMessage({required num count, required Object name}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: '“${name}” will be removed. 1 entry becomes uncategorized.',
		other: '“${name}” will be removed. ${count} entries become uncategorized.',
	);
	@override String get categoryDeleted => _root.common.deleted;
	@override String get categoryEmpty => 'No categories yet';
	@override String get categoryNew => 'New category';
	@override String categoryDiaryCount({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: '1 entry',
		other: '${count} entries',
	);
	@override String get categoryNoDiary => 'No entries';
	@override String get rename => _root.common.rename;
	@override String get categoryNameHint => 'Category name';
	@override String get categoryNameEmpty => 'The name cannot be empty';
	@override String get recycleTitle => 'Recycle bin';
	@override String get recycleClear => 'Empty the bin';
	@override String get recycleRestored => 'Restored';
	@override String recycleRestorePartial({required Object restored, required Object failed}) => 'Restored ${restored}, ${failed} failed';
	@override String get recycleRestoreFailed => 'Could not restore it';
	@override String get recyclePurgeTitle => 'Delete for good?';
	@override String get recyclePurgeMessage => 'This cannot be undone — the entry is gone for good.';
	@override String get recyclePurgeConfirm => 'Delete for good';
	@override String get recyclePurged => 'Deleted for good';
	@override String get recyclePurgeFailed => 'Could not delete it';
	@override String get recycleClearTitle => 'Empty the recycle bin?';
	@override String recycleClearMessage({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: '1 entry will be deleted for good. This cannot be undone.',
		other: '${count} entries will be deleted for good. This cannot be undone.',
	);
	@override String get recycleClearConfirm => 'Empty';
	@override String recycleCleared({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: 'Deleted 1 entry',
		other: 'Deleted ${count} entries',
	);
	@override String get recycleEmpty => 'The recycle bin is empty';
	@override String get recycleRestore => 'Restore';
	@override String get managerTitle => 'Manage entries';
	@override String managerSelected({required Object count}) => '${count} selected';
	@override String get managerBatchRecycle => 'Move to the recycle bin';
	@override String get managerEmpty => 'No entries match this filter';
	@override String get movedToRecycle => 'Moved to the recycle bin';
	@override String managerRecycled({required Object done, required Object total}) => 'Moved ${done} / ${total} to the recycle bin';
	@override String get managerAll => 'All';
	@override String get mapTitle => 'Footprints';
	@override String get mapPlaces => 'Places';
	@override String get mapEmpty => 'No footprints yet';
	@override String get mapExpand => 'Full screen';
	@override String get mapFitAll => 'Show all';
	@override String get mapSource => 'Map source';
	@override String get mapChooseSource => 'Choose a map source';
	@override String get mapSourceTianditu => 'Tianditu';
	@override String get mapTiandituKey => 'Tianditu key';
	@override String get mapTiandituNoKey => 'Tianditu needs a key';
	@override String get mapLoadFailed => 'Map failed to load';
	@override String get weatherFailed => 'Could not fetch the weather — try again later';
	@override String weatherFetched({required Object weather}) => 'Weather: ${weather}';
	@override String get weatherAuto => 'Fetch automatically';
	@override String get weatherClear => 'Clear weather';
	@override String get positionFailed => 'Could not fetch the location — try again later';
	@override String get qweatherNotConfigured => 'QWeather is not set up yet — add your key under Settings › Third-party services';
	@override String get positionPermissionDenied => 'Location permission was not granted';
	@override String get positionPermissionForever => 'Location permission is denied — enable it in system settings';
	@override String get positionServiceOff => 'Location services are turned off';
	@override String get positionLocating => 'Locating';
	@override String get positionAuto => 'Fetch automatically';
	@override String get positionNewPlace => 'New place';
	@override String get positionManagePlaces => 'Manage places';
	@override String get positionClear => 'Clear location';
	@override String get placeManagerTitle => 'Places';
	@override String get placeSearchHint => 'Search places';
	@override String get placeNoMatch => 'No matching place';
	@override String get placeEmpty => 'No places yet';
	@override String get placeNew => 'New place';
	@override String get placeCreateTitle => 'New place';
	@override String get placeEditTitle => 'Edit place';
	@override String get placeNameLabel => _root.common.name;
	@override String get placeNameEmpty => 'Name cannot be empty';
	@override String get placeRelocate => 'Update to current location';
	@override String get placeIconLabel => 'Icon';
	@override String placeDistanceMeters({required Object meters}) => '${meters} m';
	@override String placeDistanceKilometers({required Object km}) => '${km} km';
	@override String placeDiaryCount({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: '1 entry',
		other: '${count} entries',
	);
	@override String get placeNoDiary => 'No entries';
	@override String placeDeleteTitle({required Object name}) => 'Delete “${name}”?';
	@override String placeDeleteMessage({required Object name}) => '“${name}” can’t be deleted while entries (even in the recycle bin) use it. Entries are kept.';
	@override String get placeDeleteBlocked => 'Still used by entries (check the recycle bin)';
	@override String placeCreated({required Object name}) => 'Added “${name}”';
	@override String get placeSaved => _root.common.saved;
	@override String get placeDeleted => _root.common.deleted;
	@override String get placeSaveFailed => 'Could not save';
	@override String placeDistanceAway({required Object distance}) => '${distance} away';
	@override String get placeMerge => 'Merge';
	@override String placeSelectedTitle({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: '1 place selected',
		other: '${count} places selected',
	);
	@override String get placeMergeSheetTitle => 'Merge places';
	@override String placeMergeSheetSubtitle({required Object count}) => 'Keep one and merge the other ${count} into it';
	@override String get placeMergeKeepLabel => 'Keep which one';
	@override String get placeMergeNameLabel => 'Merged name';
	@override String get placeMergeConfirmTitle => 'Merge these places?';
	@override String placeMergePlacesCount({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: '1 place',
		other: '${count} places',
	);
	@override String placeMergeDiariesCount({required num diaries}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(diaries,
		one: '1 entry',
		other: '${diaries} entries',
	);
	@override String placeMergeConfirmMessage({required Object name, required num count, required num diaries}) => '“${name}” will merge ${_root.diary.placeMergePlacesCount(count: count)}. ${_root.diary.placeMergeDiariesCount(diaries: diaries)} will point to it, and the original places will be deleted.';
	@override String placeMerged({required Object name}) => 'Merged into “${name}”';
	@override String get placeUndo => _root.common.undo;
	@override String get placeUndone => 'Merge undone';
	@override String get placeUndoFailed => 'Could not undo';
	@override String get home => 'Home';
	@override String get goBack => 'Back';
	@override String get goForward => 'Forward';
	@override String get edit => _root.common.edit;
	@override String get share => 'Share';
	@override String get askAssistant => 'Ask the assistant';
	@override String get citationRecycled => 'In the recycle bin';
	@override String get outline => 'Outline';
	@override String wordCount({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: '1 character',
		other: '${count} characters',
	);
	@override String get saving => 'Saving';
	@override String get saved => _root.common.saved;
	@override String get unsaved => 'Unsaved';
	@override String get saveFailed => 'Could not save';
	@override String get searchReindexHint => 'Rebuild the index after upgrading so older entries become searchable';
	@override String get searchReindex => 'Rebuild';
	@override String get autoSaved => 'Autosaved';
	@override String get calendarBackToToday => 'Today';
	@override String get calendarEmptyDay => 'Nothing written that day';
	@override String get calendarYearView => 'Year view';
	@override String get calendarMonthView => 'Month view';
	@override String get diaries => 'Diaries';
	@override String get moveBatch => 'Move to category…';
	@override String get batchTags => 'Add tags…';
	@override String exportBatch({required Object count}) => 'Export ${count}…';
	@override String get showInDiaries => 'Show in Diaries';
	@override String get newItem => 'New';
	@override String get writeDiary => 'Write entry';
	@override String get otherGroup => _root.common.other;
	@override String get uncategorized => 'Uncategorized';
	@override String get editCategory => 'Edit category';
	@override String get editColor => 'Edit color…';
	@override String get deleteCategory => 'Delete category';
	@override String get tagUnused => 'Unused';
	@override String get tagOrderByUsage => 'Usage';
	@override String get tagOrderByLastUsed => 'Last used';
	@override String get tagOrderByName => 'Name A–Z';
	@override String tagRecentDate({required Object date}) => 'Last used ${date}';
	@override String emptyPlaceHint({required Object distance}) => 'Locations within ${distance} match automatically.';
	@override String get emptyCategoryHint => 'Assign entries to this category in Details.';
	@override String emptyGroup({required Object name}) => 'No entries in “${name}” yet';
	@override String get emptyPlace => 'No entries at this place yet';
	@override String get editPlace => 'Edit place';
	@override String get placeMergeUndoHint => 'You can undo the merge immediately from the notification.';
	@override String get placeCoordinates => 'Coordinates';
	@override String get placeEnterCoordinates => 'Enter coordinates…';
	@override String get placeCoordinateHint => 'Latitude, longitude';
	@override String get placeInvalidCoordinates => 'Enter a valid latitude and longitude separated by a comma.';
	@override String placeMatchRadius({required Object distance}) => '${distance} match radius';
	@override String get irreversible => 'Cannot be undone';
	@override String get mergeInto => 'Merge into…';
	@override String get recycleDiary => 'Move to recycle bin';
	@override String get showList => 'Show diary list';
	@override String get hideList => 'Hide diary list';
	@override String get searchPlaceholder => 'Search entries, tags and places';
	@override String get sortAndFilter => 'Sort and filter';
	@override String get copyText => 'Copy text';
	@override String get exportDiary => 'Export and share…';
	@override String updatedAt({required Object time}) => 'Updated ${time}';
	@override String get noDiaryToday => 'No entry written today';
	@override String writtenTodayCount({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: '1 entry written today',
		other: '${count} entries written today',
	);
	@override String monthWrittenCount({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: '${count} this month',
		other: '${count} this month',
	);
	@override String streakDaysCount({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: '${count}-day streak',
		other: '${count}-day streak',
	);
	@override String get welcomeTitle => 'Welcome to Moodiary';
	@override String get welcomeSubtitle => 'Entries stay on this computer by default. Turn on sync or app lock anytime.';
	@override String get welcomeAlreadyHaveDiaries => 'Already have entries?';
	@override String get welcomeSyncCloud => 'Sync from cloud';
	@override String get welcomeSyncCloudSubtitle => 'Connect WebDAV or S3 to sync with Moodiary on your phone';
	@override String get welcomeLanReceive => 'Receive from phone';
	@override String get welcomeLanReceiveSubtitle => 'Transfer directly over your local network without a server';
	@override String get welcomeRestoreBackup => 'Restore from backup';
	@override String get welcomeRestoreBackupSubtitle => 'Choose a previously exported .zip backup file';
	@override String get welcomeImportMarkdown => 'Import Markdown';
	@override String get welcomeImportMarkdownSubtitle => 'Import .md files exported from other note apps';
	@override String get listView => 'View';
	@override String get compactList => 'Compact list';
	@override String get photoCards => 'Photo cards';
	@override String get grouping => 'Grouping';
	@override String get groupByMonth => 'Group by month';
	@override String get ungroup => 'No grouping';
	@override String get multiSelect => 'Select multiple';
	@override String filterEmpty({required Object name}) => 'There are no entries in “${name}”. Clear the filter or create an entry.';
	@override String get copyLink => 'Copy entry link';
	@override String get moveCategory => 'Move to category';
	@override String get draftTitle => 'New entry';
	@override String get draftWaiting => 'Waiting for content…';
	@override String get pickWeather => 'Choose weather';
	@override String get addPlace => 'Add a place';
	@override String get clearMood => 'Clear mood';
	@override String get relatedDiaries => 'Related entries';
	@override String get writeOnDay => 'Write on this day';
	@override String get recentSearches => 'Recent searches';
	@override String get browseByDate => 'Browse by date';
	@override String get frequentTagsPlaces => 'Frequent tags and places';
	@override String get tagsAndPlaces => 'Tags and places';
	@override String get viewAllResults => 'View all results';
	@override String resultCount({required Object count}) => 'Results (${count})';
	@override String get allPlaces => 'All places';
	@override String get openInDiaries => 'Open in Diaries';
	@override String get searchAllTime => 'Search all time';
	@override String get recycleEmptyHint => 'Deleted entries stay here until restored or permanently deleted.';
	@override String get readOnlyPreview => 'Read-only preview';
	@override String get recycleRestoreHint => 'Restoring includes all tags, places and attachments';
	@override String selectedCount({required Object count}) => 'Selected (${count})';
	@override String selectedEntries({required Object count}) => 'Selected entries (${count})';
	@override String get recycleBatchHint => 'Restored entries return to their original dates. Permanent deletion cannot be undone.';
	@override String recycleRestoreCount({required Object count}) => 'Restore (${count})';
	@override String recyclePurgeCount({required Object count}) => 'Delete permanently (${count})';
	@override String recyclePurgeMany({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: 'Permanently delete 1 entry? This cannot be undone.',
		other: 'Permanently delete ${count} entries? This cannot be undone.',
	);
	@override String recyclePurgeAttachment({required Object photos}) => 'Includes ${photos}';
	@override String get writeFirstDiary => 'Write your first entry';
}

// Path: editor
class _Translations$editor$en extends Translations$editor$zh {
	_Translations$editor$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get audioFileError => 'Audio file error';
	@override String get pickCategory => 'Pick a category';
	@override String get noCategory => 'No category';
	@override String get categoryPickerSubtitle => 'Tap a category to save';
	@override String get pickTags => 'Tags';
	@override String tagPickerSubtitle({required Object count}) => 'Select multiple · ${count} selected';
	@override String get tagSearchHint => 'Search or create a tag';
	@override String get tagRecent => 'Recently used';
	@override String pickerMatches({required Object count}) => 'Matches · ${count}';
	@override String createTag({required Object name}) => 'Create “${name}”';
	@override late final _Translations$editor$toolbar$en toolbar = _Translations$editor$toolbar$en._(_root);
	@override late final _Translations$editor$content$en content = _Translations$editor$content$en._(_root);
	@override late final _Translations$editor$meta$en meta = _Translations$editor$meta$en._(_root);
	@override String get heading1 => 'Heading 1';
	@override String get heading2 => 'Heading 2';
	@override String get heading3 => 'Heading 3';
	@override String get customizeToolbar => 'Customize toolbar…';
	@override String get toolbarCurrentLayout => 'Current toolbar layout';
	@override String get toolbarDragHint => 'Drag to reorder · Click × to remove';
	@override String get toolbarGroupText => 'Text formatting';
	@override String get toolbarGroupBlocks => 'Paragraphs & lists';
	@override String get toolbarGroupInsert => 'Quick insert';
	@override String savedAt({required Object time}) => 'Saved ${time}';
	@override String enabledToolCount({required Object count}) => 'Enabled tools · ${count}';
	@override String get draftHint => 'Start writing…';
	@override String get paragraphStyle => 'Paragraph and headings';
	@override String dropInsert({required Object count}) => 'Drop to insert files here (${count})';
	@override String get dropInsertHint => 'Images are embedded. Audio, video and files appear as blocks.';
	@override String get dropCancel => 'Drop images, audio, videos or attachments. Press Esc to cancel.';
	@override String get recordResume => 'Resume';
}

// Path: export
class _Translations$export$en extends Translations$export$zh {
	_Translations$export$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get pageTitle => 'Import & export';
	@override String get sectionExport => 'Export';
	@override String get sectionImport => 'Import';
	@override String get sectionBackup => 'Backup';
	@override String get formatDocx => 'DOCX';
	@override String get backupExport => 'Export backup';
	@override String get backupExportSubtitle => 'Packs all entries and media';
	@override String get restoreFromBackup => 'Restore from backup';
	@override String get backupRestoreSubtitle => 'Merged by modification time';
	@override String get restoreConfirmMessage => 'The backup and your local data are merged by last modified time; newer entries win.';
	@override String get restoreConfirmLabel => 'Restore';
	@override String get restoring => 'Restoring…';
	@override String restoreDone({required Object summary}) => 'Restored: ${summary}';
	@override String restoreSummaryDiaries({required num diary}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(diary,
		one: '1 entry',
		other: '${diary} entries',
	);
	@override String restoreSummaryCategories({required num category}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(category,
		one: '1 category',
		other: '${category} categories',
	);
	@override String restoreSummaryTags({required num tag}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(tag,
		one: '1 tag',
		other: '${tag} tags',
	);
	@override String restoreSummaryMedia({required num media}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(media,
		one: '1 media file',
		other: '${media} media files',
	);
	@override String restoreSummary({required num diary, required num category, required num tag, required num media}) => '${_root.export.restoreSummaryDiaries(diary: diary)} / ${_root.export.restoreSummaryCategories(category: category)} / ${_root.export.restoreSummaryTags(tag: tag)} / ${_root.export.restoreSummaryMedia(media: media)}';
	@override String restoreSummarySkipped({required Object base, required Object skipped}) => '${base}, ${skipped} skipped (this device has newer content)';
	@override String restoreSummaryFailed({required Object base, required Object failed}) => '${base}, ${failed} failed';
	@override String restorePartial({required Object summary}) => 'Restore did not fully succeed: ${summary}. Check storage space and connection, then retry — don\'t delete the old device\'s data yet';
	@override String restoreStopped({required Object summary}) => 'Restore stopped (incomplete): ${summary}';
	@override String restoreFailed({required Object error}) => 'Restore failed: ${error}';
	@override String get packingBackup => 'Packing backup…';
	@override String get backupReady => 'Backup created';
	@override String failed({required Object error}) => 'Export failed: ${error}';
	@override String get artifactMissing => 'The exported file is gone. Please try again.';
	@override String get generated => 'Exported';
	@override String get titleMarkdown => 'Export to Markdown';
	@override String get titleDocx => 'Export to DOCX';
	@override String get titlePdf => 'Export to PDF';
	@override String get sectionScope => 'Scope';
	@override String get selectDiaries => 'Select entries';
	@override String get counting => 'Counting…';
	@override String entryCount({required num count}) => _root.common.entryCount(count: count);
	@override String get mergeIntoOneFile => 'Merge into one file';
	@override String get mergeSubtitle => 'When off, one file per entry';
	@override String get fileNameTemplate => 'File name template';
	@override String fileNameTemplateHint({required Object date, required Object title, required Object id}) => 'Available placeholders: ${date} date, ${title} content snippet, ${id} entry id';
	@override String get templateEmpty => 'Template can\'t be empty';
	@override String get sectionContent => 'Content';
	@override String get includeMeta => 'Date and weather';
	@override String get mediaEmbed => 'Embed images';
	@override String get mediaPlaceholder => 'Placeholder text only';
	@override String get mediaNone => 'No media';
	@override String get sectionLayout => 'Layout';
	@override String get font => 'Font';
	@override String get eastAsiaFont => 'Chinese font';
	@override String get asciiFont => 'Latin font';
	@override String get noFontSelected => 'No font selected yet';
	@override String get fontSize => 'Font size';
	@override String fontSizeValue({required Object size}) => '${size} pt';
	@override String get lineSpacing => 'Line spacing';
	@override String lineSpacingValue({required Object value}) => '${value}×';
	@override String get firstLineIndent => 'Indent first line by two characters';
	@override String get paper => 'Paper size';
	@override String get fontNameHint => 'Enter a font name, e.g. “SimSun” or “Georgia”.';
	@override String get fontNameEmpty => 'Font name can\'t be empty';
	@override String get scopeEmpty => 'No entries in this scope';
	@override String get cancelled => 'Export canceled';
	@override String exported({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: 'Exported ${count} file',
		other: 'Exported ${count} files',
	);
	@override String get pickFontFirst => 'Pick a font first';
	@override String runButton({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: 'Export 1 entry',
		other: 'Export ${count} entries',
	);
	@override String get partialTitle => 'Exported, but a few things were left out';
	@override String partialEntries({required num actual, required Object requested}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(actual,
		one: 'Only 1 of ${requested} selected entries was available.',
		other: 'Only ${actual} of ${requested} selected entries were available.',
	);
	@override String skippedMedia({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: '1 media file was missing and was skipped',
		other: '${count} media files were missing and were skipped',
	);
	@override String unsupportedNodes({required num count, required Object types}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: '1 kind of content can\'t be exported in this version yet: ${types}',
		other: '${count} kinds of content can\'t be exported in this version yet: ${types}',
	);
	@override String get scopeAll => 'All entries';
	@override String get scopeByCategory => 'By category';
	@override String get scopeByDate => 'By date';
	@override String get scopePicked => 'Pick manually';
	@override String scopePickedLabel({required Object count}) => '${count} selected';
	@override String get dateRange => 'Date range';
	@override String get tapToPick => 'Tap to choose';
	@override String dateRangeValue({required Object from, required Object to}) => '${from} – ${to}';
	@override String get selectAll => _root.common.selectAll;
	@override String get nothingSelected => 'Nothing selected';
	@override String get uncategorized => 'Uncategorized';
	@override String get deletedCategory => 'Deleted category';
	@override String get pdfFontPageTitle => 'PDF font';
	@override String get importedFonts => 'Imported fonts';
	@override String get importFont => 'Import font';
	@override String get importingFont => 'Importing…';
	@override String importFailed({required Object error}) => 'Import failed: ${error}';
	@override String get fontNameUnreadable => 'Can\'t read the font name; the file may be damaged';
	@override String get noPdfFontTitle => 'No fonts available for PDF yet';
	@override String get noPdfFontMessage => 'Import a .ttf font to pick it here.';
	@override String progressConverting({required Object done, required Object total}) => 'Converting ${done}/${total}';
	@override String get progressWriting => 'Laying out…';
	@override String progressWritingCount({required Object done, required Object total}) => 'Laying out ${done}/${total}';
	@override String get progressSerializing => 'Writing file…';
	@override String get mediaVideo => _root.common.video;
	@override String get mediaAudio => _root.common.audio;
	@override String get mediaAttachment => 'Attachment';
	@override String get formatImage => _root.common.image;
	@override String get titleImage => 'Export as image';
	@override String get sectionImage => _root.common.image;
	@override String get includePosition => 'Include location';
	@override String get imageBrightnessSystem => 'Follow app';
	@override String get imageBrightnessLight => 'Light';
	@override String get imageBrightnessDark => 'Dark';
	@override String get imageSize => 'Size and sharpness';
	@override String imageSizeValue({required Object width, required Object scale}) => '${width} dp · ${scale}×';
	@override String imagePixelWidth({required Object pixels}) => '${pixels} px wide';
	@override String get imageWatermark => 'Show Moodiary mark';
	@override String get imageMerge => 'Merge into one long image';
	@override String get imageMergeSubtitle => 'Off means one image per entry; over 9 are zipped';
	@override String get previewSample => 'Preview sample';
	@override String get importMarkdown => 'Import from Markdown';
	@override String get importMarkdownSubtitle => 'A zip package or a single .md file';
	@override String get importTitle => 'Import from Markdown';
	@override String get importSectionFile => _root.common.file;
	@override String get importPickFile => 'Choose file';
	@override String get importNoFile => 'Nothing chosen yet';
	@override String get importScanning => 'Reading…';
	@override String importDetected({required num count}) => _root.common.entryCount(count: count);
	@override String get importSpec => 'Format';
	@override String get importSpecEntries => 'Every .md file at the top level of the zip is one entry; a single .md file also works.';
	@override String get importSpecAssets => 'Put images, videos and audio under assets/ (subfolders allowed) and reference them with relative paths.';
	@override String get importSpecFrontMatter => 'An optional front matter at the top may set title, time, mood, category, tags, weather and position. A legacy title becomes a level-1 heading. A date at the start of the file name supplies a missing time.';
	@override String get importSpecRoundTrip => 'Markdown exported by this app without merging can be imported back directly; merged single-file exports are not supported.';
	@override String get importSpecExample => 'diaries.zip\n├── 2026-09-06-sunny.md\n├── 2026-09-07-walk.md\n└── assets/\n    ├── image/a.jpg\n    └── video/b.mp4\n\n2026-09-06-sunny.md\n---\ntitle: "Sunny"\ntime: 2026-09-06T10:30:00+08:00\nmood: good\ncategory: "Life"\ntags: ["weekend"]\n---\n\nWent out for a walk today.\n![](assets/image/a.jpg)';
	@override String importRunButton({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: 'Import 1 entry',
		other: 'Import ${count} entries',
	);
	@override String importProgress({required Object done, required Object total}) => 'Importing ${done}/${total}';
	@override String importSummaryDiaries({required num diary}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(diary,
		one: '1 entry',
		other: '${diary} entries',
	);
	@override String importSummaryCategories({required num category}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(category,
		one: '1 new category',
		other: '${category} new categories',
	);
	@override String importSummaryPlaces({required num place}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(place,
		one: '1 new place',
		other: '${place} new places',
	);
	@override String importSummary({required num diary, required num category, required num place}) => '${_root.export.importSummaryDiaries(diary: diary)} / ${_root.export.importSummaryCategories(category: category)} / ${_root.export.importSummaryPlaces(place: place)}';
	@override String importSummarySkipped({required Object base, required Object skipped}) => '${base}, ${skipped} skipped (already exist)';
	@override String importSummaryFailed({required Object base, required Object failed}) => '${base}, ${failed} failed';
	@override String importDone({required Object summary}) => 'Imported: ${summary}';
	@override String importPartial({required Object summary}) => 'Import did not fully succeed: ${summary}';
	@override String importStopped({required Object summary}) => 'Import stopped (incomplete): ${summary}';
	@override String importRunFailed({required Object error}) => 'Import failed: ${error}';
	@override String get importEmpty => 'No .md files found in the package';
	@override String importMissingMedia({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: '1 media file could not be imported (missing or unreadable) and was kept as a plain link',
		other: '${count} media files could not be imported (missing or unreadable) and were kept as plain links',
	);
	@override String get scopeTitle => 'Export scope';
	@override String get chooseCategories => 'Choose categories';
	@override String get fontManagement => 'Manage or remove these shared fonts in Appearance.';
	@override String get fontSupport => 'Supports .ttf';
	@override String get layoutOptions => 'Size and spacing';
	@override String get dropMarkdown => 'Drop a .zip or .md file here or click to choose one';
	@override String get importChange => 'Change file';
	@override String get importPreview => 'Import preview';
	@override String get importing => 'Importing…';
	@override String get frontMatter => 'Front matter';
	@override String get importProcessed => 'Processed';
	@override String get importDateFromFile => 'Date from file name';
	@override String get importExampleCompact => 'diaries.zip\n├── 2026-12-13-beach.md\n└── assets/image/beach.jpg\n\n---\ntitle: Beach\ntime: 2026-12-13T15:20:00+08:00\nmood: great\ncategory: Travel\n---';
	@override String get importSkipped => 'Skipped duplicates';
	@override String get importErrors => 'Failed';
	@override String get importMore => 'Import more';
	@override String get importFinished => 'Import complete';
	@override String get importDiaries => 'New entries';
	@override String get importCategories => 'New categories';
	@override String get importPlaces => 'New places';
	@override String importMediaCount({required Object count}) => 'Media files · ${count}';
	@override String get plainMarkdown => 'Plain Markdown';
	@override String get imageOptions => 'Image options';
	@override String get pngHint => 'Long image · Copy directly';
	@override String get includeLocationWeather => 'Include location and weather';
	@override String get saveFile => 'Save file…';
	@override String get contentPreview => 'Content preview';
	@override String get batchPreview => 'Preview of the first entry';
	@override String get importSelectedFile => 'Selected file';
	@override String importPreviewHint({required Object count}) => 'Entries (${count}) · Duplicates are skipped';
	@override String importReady({required Object count}) => 'Entries (${count}) · Missing categories and places will be created';
	@override String get importStatus => 'Import progress';
	@override String importSuccess({required Object count}) => 'Entries imported (${count})';
	@override String get dropToEditor => 'Move the files into an entry editor to insert them.';
	@override String get dropRestore => 'Drop to restore a backup';
	@override String get dropRestoreHint => 'Review the backup before merging entries, categories, tags and media.';
	@override String get dropConfirm => 'You’ll be asked to confirm before anything is imported.';
	@override String dropMarkdownCount({required Object count}) => 'Drop to import Markdown files (${count})';
	@override String get dropMarkdownHint => 'Preview one entry per file with its detected title and date.';
	@override String get dropHint => 'Drop a .zip backup or .md file here';
	@override String mediaTitled({required Object label, required Object name}) => '${label}: ${name}';
}

// Path: insights
class _Translations$insights$en extends Translations$insights$zh {
	_Translations$insights$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get monthDiaries => 'This month';
	@override String get yearDiaries => 'This year';
	@override String get filterHint => 'Select a mood to filter entries';
	@override String get clearFilter => 'Clear filter Esc';
	@override String all({required Object count}) => 'All ${count}';
	@override String get daily => 'Daily mood';
	@override String get dayHint => 'Select a day to see entries';
	@override String get yearHint => 'Select a day or open a month';
	@override String get inCalendar => 'View in calendar';
	@override String get last90 => 'Last 90 days';
	@override String extremes({required Object low, required Object high}) => 'Low ${low} · High ${high}';
	@override String previous({required Object score}) => 'Previous period ${score}';
	@override String match({required Object mood}) => 'Days with “${mood}” highlighted';
	@override String emptyPeriod({required Object period}) => 'No moods recorded for ${period}. Choose another period.';
	@override String get title => 'Mood insights';
	@override String get week => 'Week';
	@override String get month => 'Month';
	@override String get year => 'Year';
	@override String get selectMonth => 'Choose month';
	@override String get selectYear => 'Choose year';
	@override String get selectWeek => 'Choose week';
	@override String pickerYear({required Object year}) => '${year}';
	@override String yearTitle({required Object year}) => '${year}';
	@override String weekTitle({required Object start, required Object end}) => '${start} – ${end}';
	@override String get recordedDays => 'Days recorded';
	@override String get entries => 'Entries';
	@override String get bestDay => 'Best day';
	@override String get empty => 'No moods yet';
	@override String get calendar => 'Calendar';
	@override String get trend => 'Trend';
	@override String get distribution => 'Distribution';
	@override String get weekdayPattern => 'By weekday';
	@override String get view => 'View';
	@override String get unrecorded => _root.common.moodUnset;
	@override String get today => _root.common.today;
	@override String get weekDiaries => 'This week’s entries';
	@override String get yearPixels => 'Full year';
	@override String get monthlyTrend => 'By month';
	@override String monthMood({required Object level}) => 'This month’s mood · ${level}';
	@override String get noticeTitle => 'Mood tracking has changed';
	@override String noticeSubtitle({required Object version}) => 'New in ${version}';
	@override String get noticeCaption => 'Mood captures how you feel today. You can also leave it blank.';
	@override String get noticeTagsTitle => 'Scenes are now tags';
	@override String get noticeTagsBody => 'Previous choices like Study and Travel have been added as tags to their diary entries.';
	@override String get noticeLevelsTitle => 'Past moods have been converted';
	@override String get noticeLevelsBody => 'Moods like Happy and Fulfilled now use similar levels. Entries without a choice stay unrecorded.';
	@override String get noticeInsightsTitle => 'Introducing mood insights';
	@override String get noticeInsightsBody => 'Find your mood calendar and trends in Me.';
	@override String get noticeExplore => 'Take a look';
	@override String get noticeDone => 'Got it';
	@override String get loadError => 'Couldn’t load';
	@override String get retry => _root.common.retry;
	@override String get previousPeriod => 'Previous period';
	@override String get nextPeriod => 'Next period';
	@override String countPercent({required Object count, required Object percent}) => '${count} · ${percent}%';
	@override String signedDelta({required Object sign, required Object value}) => '${sign}${value}';
	@override String dayHeader({required Object date, required Object weekday}) => '${date} · ${weekday}';
	@override String recordedWeek({required Object count}) => '${count} / 7';
	@override String get streak => 'Good-mood streak';
	@override String streakDays({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: '1 day',
		other: '${count} days',
	);
	@override String dayDetail({required Object date, required Object level}) => '${date} · ${level}';
	@override String yearRange({required Object start, required Object end}) => '${start} – ${end}';
	@override String weekDays({required Object start, required Object end}) => '${start} – ${end}';
}

// Path: lock
class _Translations$lock$en extends Translations$lock$zh {
	_Translations$lock$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get title => 'Passcode';
	@override String get subtitle => 'Verify on launch and sensitive actions';
	@override String get changePassword => 'Change passcode';
	@override String get lockNow => 'Lock on leave';
	@override String get lockNowSubtitle => 'Verify again when you return';
	@override String get biometric => 'Biometrics';
	@override String get biometricSubtitle => 'Use instead of the passcode';
	@override String get turnedOn => 'Passcode on';
	@override String get turnedOff => 'Passcode off';
	@override String get passwordChanged => 'Passcode changed';
	@override String get setPassword => 'Set passcode';
	@override String get confirmPassword => 'Enter again';
	@override String get mismatch => 'Didn\'t match, try again';
	@override String get saveFailed => 'Could not save, try again';
	@override String get enterNew => 'Enter new passcode';
	@override String get confirmNew => 'Enter again';
	@override String get prompt => 'Enter passcode';
	@override String attemptsLeft({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: 'Wrong passcode, 1 try left',
		other: 'Wrong passcode, ${count} tries left',
	);
	@override String cooldown({required Object seconds}) => 'Too many tries, retry in ${seconds}s';
	@override String get biometricTitle => 'Verify your identity';
	@override String get biometricReason => 'Use biometrics to continue';
	@override String get biometricUsePasscode => 'Use passcode';
	@override String get authSubtitle => 'Verification required';
	@override String get actionSyncKeyChange => 'Change encryption password';
	@override String get actionSyncKeyDisable => 'Turn off encryption';
	@override String get actionSyncCloudReset => 'Reset cloud';
	@override String get actionPasscodeDisable => 'Turn off passcode';
	@override String get actionPasscodeChange => 'Change passcode';
	@override String get actionDataExport => 'Export data';
	@override String get actionBiometricEnable => 'Turn on biometrics';
	@override String get actionLanSend => 'LAN send';
	@override String get actionSyncConfig => 'Edit sync settings';
	@override String get idleLock => 'Lock after inactivity';
	@override String idleMinutes({required Object count}) => '${count} min';
	@override String get sectionAppLock => 'App lock';
	@override String get enableTitle => 'Enable app lock';
	@override String get changePasscodeShort => 'Change passcode';
	@override String get pinSubtitle => '4-digit numeric passcode';
	@override String get touchIdTitle => 'Unlock with Touch ID';
	@override String get windowsHelloTitle => 'Unlock with Windows Hello';
	@override String get onSleepTitle => 'Lock on system sleep or screen lock';
	@override String get lockedTitle => 'Moodiary is locked';
	@override String reasonIdle({required Object minutes}) => 'Locked after ${minutes} min of inactivity. Enter passcode to continue.';
	@override String get reasonLaunch => 'Enter passcode to continue';
	@override String get setupAction => 'Set up app lock';
}

// Path: mcp
class _Translations$mcp$en extends Translations$mcp$zh {
	_Translations$mcp$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get pageTitle => 'MCP server';
	@override String get statusStopped => 'Off';
	@override String get statusStarting => 'Starting…';
	@override String get statusRunning => 'Running';
	@override String get endpointCopied => 'Address copied';
	@override String get tokenTitle => 'Token';
	@override String get copy => _root.common.copy;
	@override String get tokenCopied => 'Token copied';
	@override String get tokenRegenerate => 'Regenerate token';
	@override String get tokenRegenerateTitle => 'Regenerate the access token?';
	@override String get tokenRegenerateMessage => 'The old token stops working at once. Connected clients need the new one.';
	@override String get tokenRegenerateConfirm => 'Regenerate';
	@override String get tokenRegenerated => 'New token generated';
	@override String get securityHint => 'Anyone with the token can read and edit your entries';
	@override String get lanTitle => 'LAN access';
	@override String get lanConfirmTitle => 'Turn on LAN access?';
	@override String get lanConfirmMessage => 'Others on the same network may see the traffic, including the token and your entries. Only turn this on for trusted networks.';
	@override String get lanConfirm => 'Turn on';
	@override String get portTitle => 'Port';
	@override String portInUse({required Object port}) => 'Port ${port} is already in use';
	@override String get portInvalid => 'Enter a number between 1024 and 65535';
	@override String get keepAliveNotificationText => 'MCP server running';
	@override String get keepAliveStop => 'Stop';
	@override String get keepAliveChannelName => 'MCP server';
	@override String get keepAlivePermissionTitle => 'Background running';
	@override String keepAlivePermissionSummary({required Object granted, required Object total}) => '${granted}/${total}';
	@override String get keepAlivePermissionReady => 'Ready';
	@override String get keepAliveBatteryTitle => 'Battery optimization';
	@override String get keepAliveNotificationPermissionTitle => 'Notifications';
	@override String get keepAliveOpenSettings => 'App settings';
	@override String get keepAliveDone => _root.common.done;
	@override String get keepAliveRequestFailed => 'Couldn\'t open system settings — allow it in app info';
	@override String get statusFailedTitle => 'Couldn\'t start';
	@override String get microLocal => 'This device only';
	@override String microPort({required Object port}) => 'Port ${port}';
	@override String get addressLocal => 'This device';
	@override String get addressLan => 'LAN';
	@override String get lanOff => 'Off';
	@override String get noWifi => 'No Wi-Fi';
	@override String get copyAddress => 'Copy address';
	@override String get copyConfig => 'Copy client config';
	@override String get configCopied => 'Config copied';
	@override String get groupSettings => 'Settings';
	@override String get keepAliveBatteryOff => 'Off';
	@override String get keepAliveBatteryTurnOff => 'Turn off';
	@override String get keepAliveNotificationsOn => 'On';
	@override String get keepAliveNotificationsTurnOn => 'Turn on';
	@override String get service => 'Service';
	@override String get enable => 'Enable MCP server';
	@override String get localAddress => 'Local address';
	@override String get lanAddress => 'LAN address';
	@override String get clientConfig => 'Client configuration';
	@override String get configHint => 'Includes the URL and bearer token for Claude Desktop or Cursor';
	@override String get offHint => 'Enable the server to connect Claude Desktop or Cursor to local entries';
	@override String get copyConfigShort => 'Copy config';
	@override String get lanHint => 'Only enable on trusted networks';
	@override String portConflict({required Object port}) => '${port} (in use)';
	@override String portHint({required Object port}) => 'Port ${port} is in use. Choose another port below and try again.';
	@override String get tokenHint => 'Use this token in the Authorization: Bearer HTTP header. Regenerating it immediately invalidates the old token.';
}

// Path: media
class _Translations$media$en extends Translations$media$zh {
	_Translations$media$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get title => 'Library';
	@override String get typeImage => _root.common.image;
	@override String get typeFile => _root.common.file;
	@override String get emptyImage => 'No photos yet';
	@override String get emptyVideo => 'No videos yet';
	@override String get emptyAudio => 'No audio yet';
	@override String get emptyFile => 'No files yet';
	@override String get openWith => 'Open with…';
	@override String get waitingSync => 'Waiting for sync';
	@override String get shareFailed => 'Could not share this file';
	@override String get rename => _root.common.rename;
	@override String imageCount({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: '1 photo',
		other: '${count} photos',
	);
	@override String audioCount({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: '1 audio clip',
		other: '${count} audio clips',
	);
	@override String videoCount({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: '1 video',
		other: '${count} videos',
	);
	@override String fileCount({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: '1 file',
		other: '${count} files',
	);
	@override String get images => 'Images';
	@override String get videos => 'Videos';
	@override String get files => 'Files';
	@override String get detailsHint => 'Select an item to see its details';
	@override String get emptyHint => 'Media added to diary entries will appear here by date.';
	@override String get linkMissing => 'This attachment is no longer in the library.';
	@override String get loadError => 'Couldn’t read the media library. Please try again.';
	@override String get select => 'Select';
	@override String selected({required String items}) => 'Selected ${items}';
	@override String get selectDay => 'Select day';
	@override String get clearDay => 'Deselect day';
	@override String get clearAll => 'Deselect all';
	@override String get gridSize => 'Grid size';
	@override String get compact => 'Compact';
	@override String get normal => 'Default';
	@override String get large => 'Spacious';
	@override String get maintenance => 'Maintenance';
	@override String get refresh => 'Refresh';
	@override String get optimize => 'Optimize image cache…';
	@override String get view => 'View image';
	@override String get playVideo => 'Play video';
	@override String get copyImage => 'Copy image';
	@override String get copyFailed => 'Couldn’t copy the image';
	@override String get source => 'Source entry';
	@override String get videoInfo => 'Video details';
	@override String get audioInfo => 'Audio details';
	@override String get fileInfo => 'File details';
	@override String get storedName => 'Stored as';
	@override String get duration => 'Duration';
	@override String get status => 'Status';
	@override String get waitingHint => 'This file hasn’t synced to this device yet. Once it syncs, you can open or download it.';
	@override String get checkAgain => 'Check again';
	@override String get renameHint => 'All entries that reference this file will show its new name.';
	@override String get invalidName => 'Enter a valid file name without \\ / : * ? " < > |.';
	@override String get renameFailed => 'Couldn’t rename this attachment';
	@override String get download => 'Download';
	@override String get downloadToFolder => 'Download to folder';
	@override String get downloading => 'Downloading…';
	@override String downloaded({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: 'Downloaded ${count} file',
		other: 'Downloaded ${count} files',
	);
	@override String skipped({required Object count}) => 'Skipped ${count} waiting for sync';
	@override String failed({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: 'Failed to download ${count} file',
		other: 'Failed to download ${count} files',
	);
	@override String get previous => 'Previous';
	@override String get next => 'Next';
	@override String get zoomIn => 'Zoom in';
	@override String get zoomOut => 'Zoom out';
	@override String get fit => 'Fit';
	@override String get fullscreen => 'Full screen';
	@override String get exitFullscreen => 'Exit full screen';
	@override String back({required num seconds}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(seconds,
		one: 'Back 1 second',
		other: 'Back ${seconds} seconds',
	);
	@override String forward({required num seconds}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(seconds,
		one: 'Forward 1 second',
		other: 'Forward ${seconds} seconds',
	);
	@override String get speed => 'Playback speed';
	@override String get mute => 'Mute';
	@override String get unmute => 'Unmute';
	@override String imagesSkipped({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: 'Selection limit reached. Skipped ${count} image.',
		other: 'Selection limit reached. Skipped ${count} images.',
	);
}

// Path: migration
class _Translations$migration$en extends Translations$migration$zh {
	_Translations$migration$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get title => 'Upgrade data migration';
	@override String get legacyTitle => 'Old diary data found';
	@override String legacyIntro({required Object version}) => 'This device contains data from v${version}. Version 2.10.0 can no longer convert the old database. Your original data is intact on this device.';
	@override String get legacyIntroUnknown => 'This device contains data from an earlier version. Version 2.10.0 can no longer convert the old database. Your original data is intact on this device.';
	@override String get legacyDatabaseSize => 'Database size';
	@override String get legacyMedia => 'Media and fonts';
	@override String legacyMediaSummary({required num count, required Object size}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: '1 file · ${size}',
		other: '${count} files · ${size}',
	);
	@override String get legacyExport => 'Export data';
	@override String get legacyAbandon => 'Continue without my old data';
	@override String get legacyExporting => 'Exporting backup';
	@override String legacyProgress({required num total, required Object done}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(total,
		one: '${done} / 1 file processed',
		other: '${done} / ${total} files processed',
	);
	@override String get legacyKeepOpen => 'Keep the app open. Cancellation takes effect after the current file finishes.';
	@override String get legacyGenerated => 'Backup generated';
	@override String get legacyGeneratedNote => 'The backup is still inside the app. Save a copy outside the app to keep it after uninstalling.';
	@override String get legacyShare => 'Share backup';
	@override String get legacyShareConfirmed => 'I’ve saved it';
	@override String get legacySaved => 'Backup saved';
	@override String legacySharedVerified({required Object name}) => 'You shared ${name}. Before uninstalling, check that the file is saved outside the app.';
	@override String get legacyRecoverOne => '1. Uninstall Moodiary 2.10.0. Keep the backup file.';
	@override String get legacyRecoverTwo => '2. Install version 2.7.3 and import the backup ZIP.';
	@override String get legacyRecoverThree => '3. Update to 2.9.2 without uninstalling. Open the app and finish the migration.';
	@override String get legacyRecoverFour => '4. Update to 2.10.0 without uninstalling.';
	@override String get legacyOpenReleases => 'Open version downloads';
	@override String get legacyFinishExit => 'Finish and exit app';
	@override String get legacyExportFailed => 'Couldn’t export the backup';
	@override String get legacySpaceError => 'There isn’t enough free space to create the backup. Free up space and try again.';
	@override String legacyLargeFile({required Object name}) => '“${name}” is too large for this backup format (4 GiB limit). Save that file separately.';
	@override String get legacyExportError => 'The app couldn’t read the source files or write the backup. Check the device storage and try again.';
	@override String get legacyShareFailed => 'Couldn’t share the backup. Please try again.';
	@override String get legacyOpenFailed => 'Couldn’t open the releases page.';
	@override String get legacyProbeFailed => 'Couldn’t finish checking local data';
	@override String get legacyProbeNote => 'Retry to check your data and resume startup.';
	@override String get legacyAbandonConfirm => 'Confirm and give up old data';
	@override String get legacyAbandonWarning => 'No backup has been confirmed outside the app. If you continue, you won’t be able to recover your old entries through this app.';
	@override String get legacyAbandonSaved => 'Your backup has been saved. Continue using the app without your old entries?';
	@override String get legacyUnderstand => 'I understand';
	@override String get stepEditor => 'Entry format conversion';
	@override String get stepEditorDesc => 'Converts old-format content to the new editor format; originals are backed up first';
	@override String get contentIntro => 'The new editor needs your entries upgraded to a new format before you can continue.';
	@override String get stepContent => 'Entry format upgrade';
	@override String get stepContentDesc => 'Upgrades to the new editor format; all entries are backed up first';
	@override String get contentDoneSubtitle => 'All entries now use the new format';
	@override String get start => 'Start migration';
	@override String get exit => 'Exit app';
	@override String get landingNote => 'Do not exit the app during migration. No old data is deleted until migration succeeds.';
	@override String get runningTitle => 'Migrating data';
	@override String get runningSubtitle => 'Keep the app in the foreground and do not close it';
	@override String get stageDone => _root.common.done;
	@override String get stagePending => 'Not started';
	@override String get stageFailed => 'Failed';
	@override String stageFailedCount({required Object count}) => '${count} failed';
	@override String get dataSafeNote => 'No old data is deleted until migration succeeds';
	@override String get failedTitle => 'Some entries failed to migrate';
	@override String failedSubtitle({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: '1 entry failed to migrate; the rest are done. Originals are backed up — retrying loses nothing.',
		other: '${count} entries failed to migrate; the rest are done. Originals are backed up — retrying loses nothing.',
	);
	@override String get errorTitle => 'Migration hit an error';
	@override String get errorSubtitle => 'An error occurred during migration. Originals are backed up — retrying loses nothing.';
	@override String get retry => _root.common.retry;
	@override String get shareLog => 'Share failure log';
	@override String get failedNote => 'The log contains only error details, never entry content. No old data is deleted until migration succeeds.';
	@override String get doneTitle => 'Migration complete';
	@override String get summaryDiaries => 'Entries';
	@override String summaryDiariesCount({required Object count}) => '${count}';
	@override String get summaryCategories => 'Categories';
	@override String summaryCategoriesCount({required Object count}) => '${count}';
	@override String get enter => 'Get started';
	@override String get desktopIntro => 'Upgrading entries to the new editor format. Keep the app open until migration finishes.';
	@override String get converted => 'Originals backed up and all legacy entries converted';
	@override String get upgrading => 'Updating rich text and search indexes…';
	@override String get verify => 'Verify data and start';
	@override String get verifyDetail => 'Check entry counts and restore the main window';
	@override String get waiting => 'Waiting';
	@override String get desktopNote => 'Original data is kept until migration succeeds. If interrupted, migration can continue next time you open Moodiary.';
}

// Path: picker
class _Translations$picker$en extends Translations$picker$zh {
	_Translations$picker$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get recentAlbum => 'Recent';
	@override String get done => _root.common.done;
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

// Path: reminder
class _Translations$reminder$en extends Translations$reminder$zh {
	_Translations$reminder$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get title => 'Diary reminders';
	@override String get channelName => 'Diary reminders';
	@override late final _Translations$reminder$copy$en copy = _Translations$reminder$copy$en._(_root);
	@override String get notificationsOff => 'Notifications are off';
	@override String get notificationsOffHint => 'Turn on notifications to get diary reminders.';
	@override String get enableNotifications => 'Turn on';
	@override String get enable => 'Remind me to write';
	@override String get off => 'Off';
	@override String get noEnabledTimes => 'No times enabled';
	@override String get addFirst => 'Add a reminder time';
	@override String next({required Object day, required Object time}) => 'Next: ${day} at ${time}';
	@override String get today => _root.common.today;
	@override String get tomorrow => 'Tomorrow';
	@override String get times => 'Reminder times';
	@override String get add => 'Add a time';
	@override String get everyDay => 'Every day';
	@override String get workdays => 'Weekdays';
	@override String get weekend => 'Weekends';
	@override List<String> get weekdays => [
		'Monday',
		'Tuesday',
		'Wednesday',
		'Thursday',
		'Friday',
		'Saturday',
		'Sunday',
	];
	@override List<String> get weekdayShort => [
		'Mo',
		'Tu',
		'We',
		'Th',
		'Fr',
		'Sa',
		'Su',
	];
	@override String get daySeparator => _root.common.listSep;
	@override String get notifications => 'Notifications';
	@override String get tapAction => 'When tapped';
	@override String get openApp => 'Open the app';
	@override String get newDiary => 'New entry';
	@override String get test => 'Send test notification';
	@override String get testSent => 'Test notification sent';
	@override String get notificationSettings => 'Notification settings';
	@override String get autostartHint => 'On some Android phones, allow auto-start in system settings to get reminders on time.';
	@override String get windowsRunningHint => 'On Windows, reminders only arrive while Moodiary is running or in the system tray.';
	@override String get create => 'New reminder';
	@override String get edit => 'Edit reminder';
	@override String get delete => 'Delete reminder';
	@override String get deleteMessage => 'Delete this reminder?';
	@override String get repeat => 'Repeat';
	@override String get primerTitle => 'Turn on notifications';
	@override String get primerMessage => 'Get a reminder to write at the times you choose.';
	@override String get notNow => 'Not now';
	@override String get continueAction => 'Continue';
	@override String get settingsMessage => 'Turn on notifications in system settings.';
	@override String get openSettings => 'Open settings';
	@override String get failed => 'Something went wrong. Try again.';
	@override String get sectionTitle => 'Reminders';
	@override String enabledTimes({required Object count}) => 'Active reminders · ${count}';
	@override String get noTimes => 'No reminder times set';
	@override String get testNow => 'Send';
	@override String get timeLabel => 'Time';
}

// Path: share
class _Translations$share$en extends Translations$share$zh {
	_Translations$share$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get sheetTitle => 'Share this entry';
	@override String get optionImageSubtitle => 'Long image · can be saved to Photos';
	@override String get optionMarkdownSubtitle => 'Plain text + assets';
	@override String get optionDocxSubtitle => 'Keep editing in Word';
	@override String get optionPdfSubtitle => 'Fixed layout';
	@override String get optionPdfNeedFont => 'Fixed layout · pick a font first';
	@override String get previewTitle => 'Image preview';
	@override String get previewSampleTitle => 'Sample · first entry';
	@override String get rendering => 'Rendering…';
	@override String renderFailed({required Object error}) => 'Rendering failed: ${error}';
	@override String get empty => 'Nothing to share';
	@override String get saveToAlbum => 'Save to Photos';
	@override String get share => 'Share';
	@override String get savedToAlbum => 'Saved to Photos';
	@override String savedToAlbumCount({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: 'Saved 1 image to Photos',
		other: 'Saved ${count} images to Photos',
	);
	@override String get saveToAlbumFailed => 'Could not save — check Photos permission';
	@override String get subject => 'Shared from Moodiary';
	@override String generating({required Object format}) => 'Generating ${format}…';
}

// Path: storage
class _Translations$storage$en extends Translations$storage$zh {
	_Translations$storage$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get title => 'Storage';
	@override String get used => 'Used';
	@override String get reclaimable => 'Can free';
	@override String get media => _root.common.media;
	@override String get cache => 'Cache';
	@override String get database => 'Diary data';
	@override String get model => 'Local models';
	@override String get other => _root.common.other;
	@override String get font => 'Fonts';
	@override String get file => 'Files';
	@override String get recommended => 'Recommended';
	@override String get careful => 'Review first';
	@override String get unusedMedia => 'Unused media';
	@override String get legacy => 'Old database backup';
	@override String get irreversible => 'Can\'t be undone';
	@override String get counting => 'Counting';
	@override String scanning({required Object area}) => 'Counting · ${area}';
	@override String fileCount({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: '1 file',
		other: '${count} files',
	);
	@override String get complete => 'Counted';
	@override String cleanable({required Object size}) => 'Can clean ${size}';
	@override String clean({required Object size}) => 'Free ${size}';
	@override String get nothingSelected => 'Nothing selected';
	@override String get allClean => 'All clean';
	@override String freed({required Object size}) => 'Freed ${size}';
	@override String confirmTitle({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: 'Clean 1 item?',
		other: 'Clean ${count} items?',
	);
	@override String get total => 'Total';
	@override String warning({required Object names}) => '${names} will be permanently deleted';
	@override String get cancel => _root.common.cancel;
	@override String get confirm => 'Clean';
	@override String get syncing => 'Syncing';
	@override String get failed => 'Could not count storage';
	@override String get retry => _root.common.retry;
	@override String get cleanFailed => 'Could not clean. Try again.';
	@override String get listSeparator => _root.common.listSep;
	@override String get showInFinder => 'Show in Finder';
	@override String get showInExplorer => 'Show in File Explorer';
	@override String dataDirectory({required Object path}) => 'Data folder: ${path}';
	@override String scanFiles({required Object count}) => 'Files scanned · ${count}';
	@override String get scanPending => 'Scanning local data. Choose items to clean when the scan finishes.';
	@override String get checkMedia => 'Checking media references…';
	@override String selectedSummary({required Object count, required Object size}) => '${count} selected · Estimated savings ${size}';
}

// Path: sync
class _Translations$sync$en extends Translations$sync$zh {
	_Translations$sync$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get cloudUpdate => 'Update the app to use this cloud.';
	@override String get cloudRecovery => 'This cloud requires a recovery key. Update the app to continue.';
	@override String get cloudLegacy => 'Cloud encryption needs an upgrade';
	@override String get cloudUpgrade => 'Another device may be upgrading the cloud. Continue the upgrade when it stops.';
	@override String cloudWipe({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: 'Cloud reset incomplete. 1 file remaining.',
		other: 'Cloud reset incomplete. ${count} files remaining.',
	);
	@override String get cloudMissing => 'Cloud index missing. Reset to upload the local copy again.';
	@override String get cloudInvalid => 'Could not verify cloud state';
	@override String get cloudAmbiguous => 'Encryption change incomplete';
	@override String get cloudEnable => 'Finish enabling encryption';
	@override String get cloudDisable => 'Finish disabling encryption';
	@override String get cloudConflictMessage => 'The cloud uses a different key. Sync is paused.';
	@override String get cloudMissingKeyMessage => 'The cloud key file is missing. Reset the cloud to upload data again from this device.';
	@override String get cloudDowngradeMessage => 'Encryption is on for this device, but the cloud data is unencrypted.';
	@override String get cloudAmbiguousTitle => 'Encryption status unknown';
	@override String get cloudAmbiguousMessage => 'The last attempt to turn encryption on or off didn’t finish.';
	@override String get cloudEnableTitle => 'Encryption incomplete';
	@override String get cloudEnableMessage => 'Some files are still unencrypted. Sync is paused.';
	@override String get cloudDisableTitle => 'Decryption incomplete';
	@override String get cloudDisableMessage => 'Some files are still encrypted. Sync is paused.';
	@override String get cloudUnlockFirst => 'Enter the encryption password to unlock the cloud first.';
	@override String get cloudLegacyMessage => 'Upgrade to continue syncing.';
	@override String get cloudLegacyUnlock => 'Enter the encryption password to unlock the cloud for the upgrade.';
	@override String get cloudUploadAgain => 'Reset the cloud to upload data again from this device.';
	@override String get cloudUpgradeTitle => 'Upgrade incomplete';
	@override String get cloudWipeTitle => 'Cloud reset incomplete';
	@override String cloudWipeRemaining({required Object count}) => 'Files left to delete: ${count}.';
	@override String get cloudMissingTitle => 'Cloud index missing';
	@override String get cloudCorruptTitle => 'Cloud manifest damaged';
	@override String get cloudCorruptMessage => 'Sync stopped to prevent data loss. Reset the cloud to upload data again from this device.';
	@override String get cloudUpdateTitle => 'App update required';
	@override String get cloudUpdateMessage => 'A newer app version wrote this cloud data. Update the app before syncing.';
	@override String get cloudRecoveryMessage => 'This cloud requires a recovery key. Update the app to continue.';
	@override String get cloudWrapMessage => 'Other devices need this password to unlock the cloud.';
	@override String get cloudResolve => 'Resolve';
	@override String get cloudFinishDisable => 'Finish turning off';
	@override String get cloudResumeEnable => 'Continue turning on';
	@override String get cloudReset => _root.common.reset;
	@override String get cloudSet => 'Set';
	@override String get cloudUpgradeAction => 'Upgrade';
	@override String get cloudUpgradeIntro => 'Upgrade cloud encryption';
	@override String cloudPartial({required Object failed}) => 'Sync paused. Files that couldn’t be processed: ${failed}.';
	@override String get cloudBusy => 'Processing…';
	@override String get cloudNeedsAction => 'Action required';
	@override String get cloudResetHint => 'Clear and upload again from this device; can replace the key';
	@override String get cloudLocalHint => 'Keep the same password and key';
	@override String get cloudRotateHint => 'Set a new password. The old password and key will stop working.';
	@override String get cloudResetPlainHint => 'Remove the local key and sync without encryption';
	@override String get keySetTitle => 'Set encryption password';
	@override String get keySetSubtitle => 'Enter this password on other devices to unlock the cloud';
	@override String get keyChangeTitle => 'Change encryption password';
	@override String get keyChangeSubtitle => 'Enter the new password on other devices the next time they sync';
	@override String get keyConfirm => 'Confirm password';
	@override String get keyMismatch => 'Passwords don’t match';
	@override String get cloudCleanup => 'Could not verify cleanup. Some plaintext files may remain.';
	@override String get cloudOptions => 'Check the settings for all cloud destinations first.';
	@override String cloudDeferred({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: '1 change deferred until entries close',
		other: '${count} changes deferred until entries close',
	);
	@override String get cloudResend => 'Close the entries and send again.';
	@override String get cloudPassword => 'Changing the password only rewraps the key. If you suspect your password was exposed, choose “Reset cloud” and then “Replace key”.';
	@override String get keySaved => 'Encryption password set';
	@override String get cloudResetPlain => 'Turn off encryption';
	@override String get keyLocalOffMessage => 'This device will remove its key. Cloud data will stay unencrypted.';
	@override String get cloudLocal => 'Keep local key';
	@override String get cloudOther => 'Update the app on your other devices to keep syncing.';
	@override String cloudGuide({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: 'The upgrade binds each file to its path to prevent substitution. It will download and re-encrypt 1 file. Use Wi-Fi, connect to power and keep the app in the foreground.',
		other: 'The upgrade binds each file to its path to prevent substitution. It will download and re-encrypt ${count} files. Use Wi-Fi, connect to power and keep the app in the foreground.',
	);
	@override String get cloudStart => 'Start upgrade';
	@override String get cloudLater => 'Later';
	@override String get cloudPause => 'Pause';
	@override String get cloudDone => 'Upgrade complete';
	@override String cloudRejected({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: '1 cloud file failed encryption checks',
		other: '${count} cloud files failed encryption checks',
	);
	@override String get cloudSource => 'Save the files again on the original device or reset the cloud.';
	@override String get cloudUnknown => 'Cloud encryption status unknown';
	@override String get cloudAdopt => 'Unlock and use the cloud key';
	@override String get cloudWrap => 'Set a password for this device’s key';
	@override String get cloudRotate => 'Replace key';
	@override String get cloudChanged => 'Cloud data changed. Check its status and try again.';
	@override String get cloudRotateWarning => 'Replacing the key will cause a key conflict on your other cloud destinations.';
	@override String get backupSyncWebdav => 'WebDAV';
	@override String get backupSyncWebdavNoOption => _root.common.notConfigured;
	@override String get backupSyncWebdavOption => _root.common.configured;
	@override String get webdavOptionServer => 'Server address';
	@override String get webdavOptionUsername => 'Username';
	@override String get webdavOptionPassword => 'Password';
	@override String get backupSyncS3 => 'S3 / MinIO';
	@override String get s3OptionEndpoint => 'Endpoint';
	@override String get s3OptionRegion => 'Region';
	@override String get s3OptionBucket => 'Bucket';
	@override String get s3OptionAccessKey => 'Access key';
	@override String get s3OptionSecretKey => 'Secret key';
	@override String get s3OptionUseSsl => 'Use HTTPS';
	@override String get sectionConnection => 'Connection';
	@override String get sectionCredentials => 'Credentials';
	@override String get sectionOptions => 'Options';
	@override String get configClear => 'Clear settings';
	@override String get configClearConfirmTitle => 'Clear settings?';
	@override String get configClearConfirmMessage => 'Syncing with this backend stops. Entries on this device are untouched.';
	@override String get configCleared => 'Settings cleared';
	@override String fieldRequired({required String field}) => '${field} is required';
	@override String get fieldOptional => 'Optional';
	@override String get fieldInvalidUrl => 'That address doesn\'t look right';
	@override String get pageTitle => 'Backup and sync';
	@override String get cloudSection => 'Cloud sync';
	@override String get method => 'Backend';
	@override String methodConfig({required Object name}) => '${name} settings';
	@override String get notConfiguredTap => 'Not configured — tap to set up';
	@override String get testConnection => 'Test the connection';
	@override String get test => 'Test';
	@override String get connectOk => 'Connected';
	@override String connectFailed({required Object error}) => 'Could not connect: ${error}';
	@override String doneToast({required Object message}) => 'Done: ${message}';
	@override String failedToast({required Object message}) => 'Failed: ${message}';
	@override String get stopping => 'Stopping…';
	@override String get stop => 'Stop syncing';
	@override String get stoppingSubtitle => 'Finishing the current item first';
	@override String get stopSubtitle => 'Syncing in the background — tap to stop';
	@override String get willStop => 'Will stop once the current item finishes';
	@override String get syncNow => 'Sync now';
	@override String lastSync({required Object time}) => 'Last synced: ${time}';
	@override String get neverSynced => 'Never synced';
	@override String get logEntry => 'Sync log';
	@override String get logEntrySubtitle => 'Browse sync events by date';
	@override String get lanSection => 'Local network';
	@override String get lanSend => 'Send';
	@override String get lanSendSubtitle => 'Send entries to a device on the same Wi-Fi';
	@override String get lanReceive => 'Receive';
	@override String get lanReceiveSubtitle => 'Wait for another device to send to this one';
	@override String get encryptionSection => 'Encryption';
	@override String get autoSection => 'Automatic sync';
	@override String get autoSync => 'Sync automatically';
	@override String get autoSyncSubtitle => 'Upload changes automatically and periodically check for changes from other devices';
	@override String get pollInterval => 'Check interval';
	@override String get pollIntervalSubtitle => 'How often to pull other devices\' changes in the background';
	@override String get pollIntervalNote => 'How often a full two-way sync runs in the background. A shorter interval picks up other devices\' changes sooner, but every poll takes the remote lock, reads the manifest and makes network requests — too short and you pay for it in traffic and battery, and may hit WebDAV / S3 rate limits or a temporary ban. 30 seconds is a sensible floor.';
	@override String get networkSection => 'Network';
	@override String get concurrency => 'Concurrent requests';
	@override String requestCount({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: '${count} request',
		other: '${count} requests',
	);
	@override String get concurrencySubtitle => 'Upper bound on parallel network requests while syncing; lower it on a weak connection or against a rate-limited server';
	@override String get concurrencyNote => '8 by default. Higher is faster, but may trip WebDAV / S3 rate limits or get connections refused.';
	@override String seconds({required Object count}) => '${count}s';
	@override String minutes({required Object count}) => '${count} min';
	@override String minutesSeconds({required Object minutes, required Object seconds}) => '${minutes} min ${seconds}s';
	@override String get logToday => _root.common.today;
	@override String get logTodaySuffix => ' (today)';
	@override String get logClear => 'Clear the log';
	@override String get logClearMessage => 'This deletes the in-memory event stream and every daily jsonl file. It cannot be undone.';
	@override String logEventCount({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: '1 event',
		other: '${count} events',
	);
	@override String get logEmpty => 'No sync events on this date';
	@override String logGroupCount({required Object kind, required Object count}) => '${kind} · ${count}';
	@override String get logDetail => 'Event details';
	@override String get logCopy => _root.common.copy;
	@override String get kindSyncStart => 'Sync started';
	@override String get kindSyncEnd => 'Sync finished';
	@override String get kindManifestRead => 'Manifest read';
	@override String get kindManifestWrite => 'Manifest written';
	@override String get kindDiaryUpload => 'Entry uploaded';
	@override String get kindDiaryDownload => 'Entry downloaded';
	@override String get kindDiarySkip => 'Entry skipped';
	@override String get kindDiaryTombstonePush => 'Entry deletion pushed';
	@override String get kindDiaryTombstonePull => 'Entry deletion pulled';
	@override String get kindCategoryUpload => 'Category uploaded';
	@override String get kindTagUpload => 'Tag uploaded';
	@override String get kindCategoryDownload => 'Category downloaded';
	@override String get kindTagDownload => 'Tag downloaded';
	@override String get kindCategorySkip => 'Category skipped';
	@override String get kindTagSkip => 'Tag skipped';
	@override String get kindCategoryTombstonePush => 'Category deletion pushed';
	@override String get kindCategoryTombstonePull => 'Category deletion pulled';
	@override String get kindPlaceUpload => 'Place uploaded';
	@override String get kindPlaceDownload => 'Place downloaded';
	@override String get kindPlaceSkip => 'Place skipped';
	@override String get kindPlaceTombstonePush => 'Place deletion pushed';
	@override String get kindPlaceTombstonePull => 'Place deletion pulled';
	@override String get kindMediaUpload => 'Media uploaded';
	@override String get kindMediaDownload => 'Media downloaded';
	@override String get kindMediaSkip => 'Media skipped';
	@override String get kindMediaDelete => 'Media deleted';
	@override String get kindLockAcquire => 'Lock acquired';
	@override String get kindLockRelease => 'Lock released';
	@override String get kindKeyfileUpload => 'Keyfile upload';
	@override String get kindKeyConflict => 'Cloud key conflict';
	@override String get kindReCipher => 'Re-encryption';
	@override String get kindError => 'Error';
	@override String get directionPull => 'Pull';
	@override String get directionPush => 'Push';
	@override String get directionRestore => 'Restore';
	@override String get directionReCipher => 'Re-encryption';
	@override String get reasonUpToDate => 'Already up to date';
	@override String get reasonRemoteNewer => 'Remote has newer edits';
	@override String get reasonLocalNewer => 'Local has newer edits';
	@override String get reasonOpenDiary => 'Entry is open';
	@override String get reasonLocalMissing => 'Local file missing';
	@override String get reasonProbeFailed => 'Remote state unknown';
	@override String get reasonRemoteExists => 'Already on remote';
	@override String get reasonLocalExists => 'Already on this device';
	@override String get reasonRemoteMissing => 'Missing on remote';
	@override String get reasonTakeover => 'Took over stale lock';
	@override String get reasonExpiredLock => 'Cleared expired lock';
	@override String get reasonCasVerified => 'Conditional write verified';
	@override String get reasonCasUnsupported => 'Server ignores conditional writes';
	@override String get reasonRenewFailed => 'Lease renewal failed';
	@override String get reasonReleaseFailed => 'Lock release failed';
	@override String get reasonDecodeFailed => 'Malformed remote object';
	@override String get reasonUnknownTombstone => 'Unrecognized deletion record';
	@override String get reasonStopped => 'Stopped';
	@override String get reasonAborted => 'Aborted';
	@override String get statusTitle => 'Sync status';
	@override String get encrypted => 'encrypted';
	@override String get notEncrypted => 'not encrypted';
	@override String get statusFailed => 'Sync failed';
	@override String get statusNoBackend => 'No sync backend configured';
	@override String get statusNoBackendDetail => 'Set one up under Backup and sync';
	@override String get statusSynced => 'Synced';
	@override String get statusNever => 'Never synced';
	@override String get rowDiary => 'Entries';
	@override String get rowCategory => 'Categories';
	@override String get rowTag => 'Tags';
	@override String get rowMedia => _root.common.media;
	@override String get statusRunning => 'Syncing';
	@override String get lanTransferEncrypted => 'Transfers are encrypted end to end';
	@override String get lanSendTitle => 'Send over the local network';
	@override String get lanSendIntro => 'Only what the other device is missing gets sent. Changes merge by last-modified time, so sending twice never duplicates anything.';
	@override String get lanNearbyDevices => 'Nearby devices';
	@override String lanPeerIncompatible({required Object version}) => 'Incompatible version · peer ${version}';
	@override String get lanReceiverAddress => 'Receiver address';
	@override String get lanAddressHint => 'Filled in when you pick a device above';
	@override String get lanPin => 'Pairing code';
	@override String get lanPinHint => 'The 6 digits shown on the receiving device';
	@override String get lanSendAction => 'Send';
	@override String get lanBadAddress => 'That address is not valid';
	@override String get lanSearching => 'Searching — open the Receive page on the other device';
	@override String get lanConnecting => 'Connecting…';
	@override String get lanPacking => 'Preparing the data…';
	@override String get lanUploading => 'Sending';
	@override String get lanApplying => 'Waiting for the other device to save…';
	@override String get lanSendUpToDate => 'The other device is already up to date. Nothing to send.';
	@override String get lanSendCompletedUpToDate => 'Transfer complete. The other device is up to date.';
	@override String lanSendCompleted({required Object diaries, required Object categories, required Object tags}) => 'Transfer complete: ${diaries} · ${categories} · ${tags}';
	@override String lanSentDiaries({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: '1 entry',
		other: '${count} entries',
	);
	@override String lanSentCategories({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: '${count} category',
		other: '${count} categories',
	);
	@override String lanSentTags({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: '${count} tag',
		other: '${count} tags',
	);
	@override String get lanSendDetailsSeparator => '; ';
	@override String lanSendCompletedWithDetails({required Object base, required Object details}) => '${base} (${details})';
	@override String get lanReceiveTitle => 'Receive over the local network';
	@override String lanStartFailed({required Object error}) => 'Could not start receiving: ${error}';
	@override String get lanPinCopied => 'Pairing code copied';
	@override String get lanPinHelp => 'Enter it on the sending device · tap to copy';
	@override String get lanAddressCopied => 'Address copied';
	@override String get lanUpToDate => 'Already up to date — nothing changed';
	@override String lanReceivedDiaries({required num diary}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(diary,
		one: '1 entry',
		other: '${diary} entries',
	);
	@override String lanReceivedCategories({required num category}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(category,
		one: '1 category',
		other: '${category} categories',
	);
	@override String lanReceivedTags({required num tag}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(tag,
		one: '1 tag',
		other: '${tag} tags',
	);
	@override String lanReceived({required num diary, required num category, required num tag}) => '${_root.sync.lanReceivedDiaries(diary: diary)} · ${_root.sync.lanReceivedCategories(category: category)} · ${_root.sync.lanReceivedTags(tag: tag)}';
	@override String lanReceivedFailed({required Object base, required Object failed}) => '${base} (${failed} failed)';
	@override String get lanWaiting => 'Waiting for the sender to connect…';
	@override String get lanReceiving => 'Receiving';
	@override String get lanSaving => 'Saving…';
	@override String get lanDone => 'Received';
	@override String get lanDonePartialHint => 'Some content did not arrive. Check storage space and receive again; don\'t delete the sender\'s data until you\'ve confirmed it\'s complete';
	@override String get lanDoneHint => 'You can keep receiving — the pairing code stays the same';
	@override String get lanFailed => 'Receiving failed';
	@override String get lanFailedHint => 'The pairing code is unchanged, so the sender can just retry';
	@override String get lanLocalAddress => 'This device';
	@override String get lanNoWifi => 'Not on Wi-Fi — this device has no address to show';
	@override String get keyGuardTitle => 'Cloud data is encrypted';
	@override String get keyGuardMessageMismatch => 'This device\'s key doesn\'t match the cloud. Enter the cloud password.';
	@override String get keyGuardMessage => 'Enter the encryption password to continue syncing.';
	@override String get keyGuardHint => 'Encryption password';
	@override String get keyGuardConfirm => 'Unlock';
	@override String get keyNeedPassword => 'Enter a password';
	@override String get keyConfigured => 'Unlocked';
	@override String get e2eTitle => 'End-to-end encryption';
	@override String get keyNew => 'New password';
	@override String get keyChanged => 'Password changed';
	@override String get keyEncryptCloudTitle => 'Encrypt cloud data?';
	@override String get keyEncryptCloudMessage => 'Existing entries, categories and media in the cloud will be encrypted, with the key protected by your password.';
	@override String get keyContinue => 'Continue';
	@override String keyWriteFailed({required Object error}) => 'Could not write the key to the cloud: ${error}';
	@override String get keyEncryptionOn => 'Encryption is on';
	@override String get keyDecryptTitle => 'Turn off encryption?';
	@override String get keyDecryptMessage => 'The cloud will be decrypted to plain text. When complete, this device will remove its key.';
	@override String get keyEncryptionOff => 'Encryption is off';
	@override String get keyProcessing => 'Working on the remote data';
	@override String get keyPreparing => 'Preparing';
	@override String get keyChangeAction => 'Change password';
	@override String get keyMissingTitle => 'Cannot decrypt cloud';
	@override String get keyResetAction => 'Reset cloud';
	@override String get keyResetTitle => 'Reset cloud?';
	@override String get keyResetMessage => 'Clears the cloud; local data is kept.';
	@override String get keyResetConfirm => 'Clear and reset';
	@override String get keyWiping => 'Clearing cloud';
	@override String keyWiped({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: 'Cleared 1 file',
		other: 'Cleared ${count} files',
	);
	@override String keyWipePartial({required num failed}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(failed,
		one: '1 file could not be deleted; reset again later',
		other: '${failed} files could not be deleted; reset again later',
	);
	@override String get keyRemoteDecryptedTitle => 'Cloud isn\'t encrypted';
	@override String get keyRemoteDecryptedEncrypt => 'Re-encrypt cloud data';
	@override String get keyRemoteDecryptedTurnOff => 'Turn off encryption here';
	@override String get errKeyConflict => 'The remote is encrypted with a different key that this device cannot open. Sync stopped so the remote key file is not overwritten.';
	@override String get lanReceiveHint => 'The sender usually finds this device on its own; the address above can also be typed in by hand. Keep this page open while receiving.';
	@override String get errKeyfileCorrupt => 'The remote key file is corrupt (not a JSON object)';
	@override String errManifestVersion({required Object remote, required Object local}) => 'Backup format version mismatch: the data is v${remote}, this device supports v${local}. Open it with a matching version rather than letting this one overwrite it';
	@override String get errManifestEntriesCorrupt => 'The backup manifest\'s entries field is corrupt (not an object); stopped to avoid losing entries';
	@override String get errDecryptFailed => 'Could not decrypt the file — the key may not match';
	@override String get errManifestCorrupt => 'The remote manifest is corrupt (not a JSON object). Sync was stopped so remote entries are not lost.';
	@override String get errManifestRace => 'Another device overwrote the manifest while it was being written; re-encryption was stopped';
	@override String get errManifestRacePush => 'Another device overwrote the manifest while it was being written, so this push was stopped. Nothing was damaged locally or on the remote — try again.';
	@override String get errKeyfileNoLocalCache => 'This device has no cached key file (keys.json). Set an encryption password in Backup and sync and try again.';
	@override String errMediaNameInvalid({required Object name}) => 'Invalid media name, entry skipped: ${name}';
	@override String get errNotBackup => 'Not a Moodiary backup file';
	@override String get errLegacyBackup => 'This backup is from version 2.7.3 or earlier. Version 2.10.0 cannot import it. Restore it in 2.7.3, then upgrade to 2.9.2 to migrate your data.';
	@override String errBackupParse({required Object error}) => 'Could not parse the backup file: ${error}';
	@override String get errNotReceiver => 'That host is not a Moodiary receiver';
	@override String errVersionMismatchDetail({required Object sender, required Object receiver}) => 'Version mismatch: sender ${sender}, receiver ${receiver}. Update Moodiary on both devices to the same version';
	@override String get errReceiverOffline => 'The other device is not receiving. Make sure its Receive page is open.';
	@override String get errS3Config => 'Finish the S3 configuration first';
	@override String get errWebdavConfig => 'Finish the WebDAV configuration first';
	@override String get errWrongKeyPassword => 'Wrong password — the key file could not be unlocked';
	@override String errKdf({required Object error}) => 'Key derivation failed: ${error}';
	@override String get errLocked => 'Another device is syncing right now — try again shortly';
	@override String get errMediaUpload => 'Some media files failed to upload, so this entry was skipped';
	@override String get errNoUserKey => 'The remote files are encrypted but no user key is configured';
	@override String errReadRemote({required Object key, required Object error}) => 'Could not read the remote object (${key}): ${error}';
	@override String errCreateRemote({required Object key, required Object error}) => 'Could not create the remote object (${key}): ${error}';
	@override String get errNoBackend => 'No sync backend configured';
	@override String uploading({required Object backend}) => 'Uploading / exporting: ${backend}';
	@override String downloading({required Object backend}) => 'Downloading / importing: ${backend}';
	@override String syncing({required Object backend}) => 'Syncing: ${backend}';
	@override String pendingSummary({required Object parts}) => 'Syncing from the cloud: ${parts}';
	@override String pendingNew({required Object count}) => '${count} to download';
	@override String pendingUpdate({required Object count}) => '${count} to update';
	@override String get warnRemoteEmpty => 'The remote is empty — nothing has been uploaded yet';
	@override String warnFailedSkipped({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: '1 item failed and was skipped',
		other: '${count} items failed and were skipped',
	);
	@override String warnMediaFailed({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: '1 media file could not be downloaded; images or audio may be missing from that entry',
		other: '${count} media files could not be downloaded; images or audio may be missing from those entries',
	);
	@override String get warnStopped => 'Stopped by you — the rest will continue on the next sync';
	@override String warnFailedCount({required Object count}) => '${count} failed';
	@override String reCipherSummaryDiaries({required num diary}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(diary,
		one: '1 entry',
		other: '${diary} entries',
	);
	@override String reCipherSummaryCategories({required num category}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(category,
		one: '1 category',
		other: '${category} categories',
	);
	@override String reCipherSummaryTags({required num tag}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(tag,
		one: '1 tag',
		other: '${tag} tags',
	);
	@override String reCipherSummaryMedia({required num media}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(media,
		one: '1 file',
		other: '${media} files',
	);
	@override String reCipherSummary({required Object ms, required num diary, required num category, required num tag, required num media}) => '${_root.sync.reCipherSummaryDiaries(diary: diary)} + ${_root.sync.reCipherSummaryCategories(category: category)} + ${_root.sync.reCipherSummaryTags(tag: tag)} + ${_root.sync.reCipherSummaryMedia(media: media)} (${ms}ms)';
	@override String reCipherFailedSuffix({required num failed, required Object base}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(failed,
		one: '${base}\n1 object failed and was skipped',
		other: '${base}\n${failed} objects failed and were skipped',
	);
	@override String get stepPrepare => 'Preparing';
	@override String stepDiary({required Object id}) => 'Entry ${id}';
	@override String stepCategory({required Object id}) => 'Category ${id}';
	@override String stepTag({required Object id}) => 'Tag ${id}';
	@override String stepPlace({required Object id}) => 'Place ${id}';
	@override String stepMediaInfo({required Object id}) => 'Media record ${id}';
	@override String stepMedia({required Object ref}) => 'Media ${ref}';
	@override String get stepManifest => 'Writing the manifest';
	@override String get statusPartial => 'Sync incomplete';
	@override String get summaryUpToDate => 'Nothing to sync';
	@override String summaryUploadedDiaries({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: '1 entry uploaded',
		other: '${count} entries uploaded',
	);
	@override String summaryUploadedCategories({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: '1 category uploaded',
		other: '${count} categories uploaded',
	);
	@override String summaryUploadedTags({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: '1 tag uploaded',
		other: '${count} tags uploaded',
	);
	@override String summaryDownloadedDiaries({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: '1 entry downloaded',
		other: '${count} entries downloaded',
	);
	@override String summaryDownloadedCategories({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: '1 category downloaded',
		other: '${count} categories downloaded',
	);
	@override String summaryDownloadedTags({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: '1 tag downloaded',
		other: '${count} tags downloaded',
	);
	@override String summaryMedia({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: '1 media file',
		other: '${count} media files',
	);
	@override String get lanAuthLocked => 'Too many incorrect pairing codes. This session is locked — start receiving again to get a new code.';
	@override String errWriteRemote({required Object key, required Object error}) => 'Failed to write remote object (${key}): ${error}';
	@override String errDeleteRemote({required Object key, required Object error}) => 'Failed to delete remote object (${key}): ${error}';
	@override String errListRemote({required Object error}) => 'Failed to list remote objects: ${error}';
	@override String errStatRemote({required Object key, required Object error}) => 'Failed to query remote object (${key}): ${error}';
	@override String errBucketMissing({required Object bucket}) => 'Bucket “${bucket}” does not exist';
	@override String elapsedSeconds({required Object seconds}) => '${seconds}s';
	@override String pendingLocal({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: '1 entry waiting to upload',
		other: '${count} entries waiting to upload',
	);
	@override String get healthConnected => 'Connected';
	@override String healthUnreachable({required Object backend}) => 'Cannot reach ${backend}';
	@override String get healthAuthFailed => 'Username or password no longer works';
	@override String get healthKeyConflict => 'Remote key differs from this device';
	@override String get healthUnreachableShort => 'unreachable';
	@override String get healthAuthFailedShort => 'credentials rejected';
	@override String get healthKeyConflictShort => 'key conflict';
	@override String healthSince({required Object time}) => 'since ${time}';
	@override String get reasonRecovered => 'Remote reachable again';
	@override String get logFilterProblems => 'Problems only';
	@override String get logRunInterrupted => 'Interrupted';
	@override String get logRunStopped => 'Stopped';
	@override String get logRunFailed => 'Failed';
	@override String get logRunPartial => 'Incomplete';
	@override String get logRunUpToDate => 'Up to date';
	@override String get directionSync => 'Sync';
	@override String elapsedMillis({required Object ms}) => '${ms} ms';
	@override String get consoleTitle => 'Sync';
	@override String autoSyncEvery({required Object interval}) => 'Auto sync · every ${interval}';
	@override String get autoSyncOff => 'Auto sync is off';
	@override String nextPollIn({required Object minutes, required Object seconds}) => 'in ${minutes} min ${seconds}s';
	@override String nextPollInSeconds({required Object seconds}) => 'in ${seconds}s';
	@override String remoteCount({required Object count}) => 'remote ${count}';
	@override String get logHealth => 'Connection';
	@override String lastSuccess({required Object time}) => 'last success ${time}';
	@override String get pullToSync => 'Pull to sync';
	@override String get releaseToSync => 'Release to sync';
	@override String get pullUpToDate => 'Up to date';
	@override String get pullSynced => 'Synced';
	@override String pullSyncedCount({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(count,
		one: 'Synced ${count} item',
		other: 'Synced ${count} items',
	);
	@override String get pullPartial => 'Partially synced';
	@override String get pullStopped => 'Sync stopped';
	@override String get pullFailed => 'Sync failed';
	@override String get pullUnreachable => 'Unable to connect';
	@override String get pullBusy => 'Sync in progress';
	@override String get statusSyncing => 'Syncing…';
	@override String get remoteOverview => 'Remote overview';
	@override String get eventHistory => 'Sync history';
	@override String get editKeyAfterSync => 'Encryption settings can be changed after syncing';
	@override String get openSettings => 'Backup and sync settings…';
	@override String checkedAt({required Object time}) => 'Next check ${time}';
	@override String get viewLiveLog => 'View live log';
	@override String get statusOffline => 'Offline';
	@override String get offlineHint => 'Entries are saved locally and will sync when you reconnect.';
	@override String get localOnlyHint => 'Entries are saved locally.';
	@override String get reconnectAction => 'Check connection again';
	@override String get useLanSync => 'Sync over LAN';
	@override String get retrySync => 'Retry sync';
	@override String get viewSyncLog => 'View sync log';
	@override String get checkServerConfig => 'Check server settings…';
	@override String get statusAttention => 'Action needed';
	@override String get openEncryptionSettings => 'Encryption and sync settings';
	@override String get statusOff => 'Sync off';
	@override String get lanPairSection => 'Connection and pairing';
	@override String get lanInfoSection => 'Connection details';
	@override String get lanCopyAddress => 'Copy address';
	@override String get lanCopyPin => 'Copy pairing code';
	@override String get lanPairHint => 'Enter these six digits on the sending device’s LAN send page to begin.';
	@override String get localArchiveBackend => 'Local backup';
	@override String healthStatusSince({required Object status, required Object time}) => '${status} (${time})';
	@override String get errLanPinMismatch => 'Incorrect pairing code';
	@override String get errLanPeerBusy => 'The other device is busy, try again in a moment';
	@override String errLanPeerFailedStatus({required Object status}) => 'The other device failed (${status})';
	@override String errLanPeerFailedDetail({required Object detail}) => 'The other device failed: ${detail}';
	@override String get errLanUploadInterrupted => 'Transfer interrupted — make sure the other device is still on the receive screen and try again';
	@override String get errLanTimeout => 'Connection timed out — check the address and network';
	@override String get errLanUnreachable => 'Couldn\'t reach the other device — make sure both devices are on the same Wi-Fi';
	@override String errLanNetwork({required Object message}) => 'Network error: ${message}';
	@override String get errLanUnknownEndpoint => 'Unknown endpoint';
}

// Path: ui
class _Translations$ui$en extends Translations$ui$zh {
	_Translations$ui$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get imageBrowserSave => 'Save to Photos';
	@override String get imageBrowserSaved => 'Saved to Photos';
	@override String get imageBrowserSaveFailed => 'Save failed';
	@override String get imageBrowserInfo => 'Image info';
	@override String get imageBrowserInfoUrl => 'URL';
	@override String get imageBrowserInfoResolution => 'Resolution';
	@override String get imageBrowserInfoSize => 'Size';
	@override String get imageBrowserInfoFormat => 'Format';
	@override String get imageBrowserInfoDecode => 'Decoding';
	@override String get imageBrowserDecodeTiled => 'Tiled (visible region on demand)';
	@override String get imageBrowserDecodeTiledBaseline => 'Tiled (via baseline copy)';
	@override String get imageBrowserDecodeWhole => 'Whole image (longest side capped at 4096)';
	@override String get imageBrowserDecodeWholeProgressive => 'Whole image (progressive JPEG within 4096, no tiling needed)';
	@override String get imageBrowserInfoModified => 'Modified';
	@override String get videoPlayerLoadFailed => 'Couldn\'t load this video';
	@override String get play => 'Play';
	@override String get pause => 'Pause';
	@override String get playbackProgress => 'Playback progress';
	@override String get videoPlayerReplay => 'Replay';
	@override String get videoPlayerBrightness => 'Brightness';
	@override String get videoPlayerVolume => 'Volume';
	@override String videoPlayerSpeedBoost({required String speed}) => 'Playing at ${speed}×';
}

// Path: editor.toolbar
class _Translations$editor$toolbar$en extends Translations$editor$toolbar$zh {
	_Translations$editor$toolbar$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get insert => 'Insert';
	@override String get format => 'Format';
	@override String get task => 'To-do';
	@override String get image => _root.common.image;
	@override String get link => 'Link';
	@override String get diaryLink => 'Entry link';
	@override String get showKeyboard => 'Show keyboard';
	@override String get hideKeyboard => 'Hide keyboard';
	@override String get bold => 'Bold';
	@override String get italic => 'Italic';
	@override String get underline => 'Underline';
	@override String get strike => 'Strikethrough';
	@override String get highlight => 'Highlight';
	@override String get inlineCode => 'Inline code';
	@override String get paragraph => 'Body';
	@override String get bulletList => 'Bullets';
	@override String get orderedList => 'Numbered';
	@override String get taskList => 'To-do';
	@override String get outdent => 'Outdent';
	@override String get indent => 'Indent';
	@override String get quote => 'Quote';
	@override String get codeBlock => 'Code block';
	@override String get clearFormat => 'Clear format';
	@override String get mediaAndFiles => 'Media and files';
	@override String get blocks => 'Blocks';
	@override String get gallery => 'Photos';
	@override String get camera => 'Camera';
	@override String get video => _root.common.video;
	@override String get record => 'Record';
	@override String get audio => _root.common.audio;
	@override String get attachment => 'File';
	@override String get table => 'Table';
	@override String get divider => 'Divider';
	@override String get view => 'View';
	@override String get width => 'Width';
	@override String get originalSize => 'Original size';
	@override String get original => 'Original';
	@override String get moveUp => 'Move up';
	@override String get moveDown => 'Move down';
	@override String get delete => _root.common.delete;
	@override String get open => 'Open';
	@override String get rename => _root.common.rename;
	@override String get style => 'Style';
	@override String get dividerSolid => 'Solid';
	@override String get dividerDashed => 'Dashed';
	@override String get dividerDotted => 'Dotted';
	@override String get dividerDouble => 'Double';
	@override String get dividerWavy => 'Wavy';
	@override String get dividerText => 'With text';
	@override String get dividerLabel => 'Divider text';
	@override String get tableAddRow => 'Add row';
	@override String get tableDeleteRow => 'Delete row';
	@override String get tableAddColumn => 'Add column';
	@override String get tableDeleteColumn => 'Delete column';
	@override String get tableMenu => 'Table';
	@override String get tableHeaderRow => 'Header row';
	@override String get tableDelete => 'Delete table';
	@override String get copyCode => 'Copy code';
	@override String get exitCode => 'Exit code block';
	@override String get pasteFormatted => 'Formatting applied';
	@override String get restoreOriginal => 'Restore original';
	@override String get pasteKeptFormat => 'Formatting kept';
	@override String get pasteUsePlain => 'Use plain text';
	@override String get openLink => 'Open link';
	@override String get copyLink => 'Copy link';
	@override String get editLink => 'Edit link';
	@override String get removeLink => 'Remove link';
	@override String get addLinkTitle => 'Add link';
	@override String get editLinkTitle => 'Edit link';
	@override String get linkText => 'Text';
	@override String get linkUrl => 'URL';
	@override String get undo => _root.common.undo;
	@override String get redo => 'Redo';
	@override String get find => 'Find';
	@override String get findHint => 'Find';
	@override String get replaceHint => 'Replace with';
	@override String get replace => 'Replace';
	@override String get replaceAll => 'Replace all';
	@override String get toggleReplace => 'Replace';
	@override String get previousMatch => 'Previous';
	@override String get nextMatch => 'Next';
	@override String get closeFind => 'Close find';
	@override String matchCount({required Object current, required Object total}) => '${current}/${total}';
	@override String get settingsTitle => 'Editor toolbar';
	@override String get resetDefault => 'Reset';
	@override String get preview => 'Preview';
	@override String get shownSection => 'Toolbar';
	@override String get availableSection => 'Available';
	@override String get removeTools => 'Remove tools';
	@override String selectedCount({required Object count}) => '${count} selected';
	@override String get remove => 'Remove';
	@override String get addToToolbar => 'Add to toolbar';
	@override String get attachmentFailed => 'Could not save the file';
	@override String get insertFailed => 'Could not insert';
}

// Path: editor.content
class _Translations$editor$content$en extends Translations$editor$content$zh {
	_Translations$editor$content$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get audioProgress => 'Audio progress';
	@override String get videoProgress => 'Video progress';
	@override String get codeCopy => _root.common.copy;
	@override String get codeCopied => 'Copied';
	@override String get bodyPlaceholder => 'Text';
	@override String get codeAutoDetect => 'Auto-detect';
	@override String get plainText => 'Plain text';
	@override String get mute => 'Mute';
	@override String get fullscreen => 'Fullscreen';
}

// Path: editor.meta
class _Translations$editor$meta$en extends Translations$editor$meta$zh {
	_Translations$editor$meta$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get mood => 'Mood';
	@override String get weather => 'Weather';
	@override String get place => 'Location';
	@override String get category => _root.common.category;
	@override String get tag => 'Tag';
	@override String get addTag => 'Add tag';
	@override String get removeTag => 'Remove tag';
	@override String get moodUnset => _root.common.moodUnset;
	@override String get moodClear => 'Don\'t record';
}

// Path: reminder.copy
class _Translations$reminder$copy$en extends Translations$reminder$copy$zh {
	_Translations$reminder$copy$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override late final _Translations$reminder$copy$morning$en morning = _Translations$reminder$copy$morning$en._(_root);
	@override late final _Translations$reminder$copy$noon$en noon = _Translations$reminder$copy$noon$en._(_root);
	@override late final _Translations$reminder$copy$afternoon$en afternoon = _Translations$reminder$copy$afternoon$en._(_root);
	@override late final _Translations$reminder$copy$evening$en evening = _Translations$reminder$copy$evening$en._(_root);
	@override late final _Translations$reminder$copy$night$en night = _Translations$reminder$copy$night$en._(_root);
}

// Path: reminder.copy.morning
class _Translations$reminder$copy$morning$en extends Translations$reminder$copy$morning$zh {
	_Translations$reminder$copy$morning$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get title => 'Good morning';
	@override String get body => 'Write how you feel this morning.';
}

// Path: reminder.copy.noon
class _Translations$reminder$copy$noon$en extends Translations$reminder$copy$noon$zh {
	_Translations$reminder$copy$noon$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get title => 'Midday pause';
	@override String get body => 'Jot down a moment from your morning.';
}

// Path: reminder.copy.afternoon
class _Translations$reminder$copy$afternoon$en extends Translations$reminder$copy$afternoon$zh {
	_Translations$reminder$copy$afternoon$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get title => 'Good afternoon';
	@override String get body => 'Write a line about how you feel.';
}

// Path: reminder.copy.evening
class _Translations$reminder$copy$evening$en extends Translations$reminder$copy$evening$zh {
	_Translations$reminder$copy$evening$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get title => 'Good evening';
	@override String get body => 'Write about one moment from today.';
}

// Path: reminder.copy.night
class _Translations$reminder$copy$night$en extends Translations$reminder$copy$night$zh {
	_Translations$reminder$copy$night$en._(TranslationsEn root) : this._root = root, super.internal(root);

	final TranslationsEn _root; // ignore: unused_field

	// Translations
	@override String get title => 'Before bed';
	@override String get body => 'Write a few lines about today.';
}
