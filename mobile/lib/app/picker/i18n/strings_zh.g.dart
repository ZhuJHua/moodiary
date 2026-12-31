///
/// Generated file. Do not edit.
///
// coverage:ignore-file
// ignore_for_file: type=lint, unused_import
// dart format off

part of 'strings.g.dart';

// Path: <root>
typedef PickerTranslationsZh = PickerTranslations; // ignore: unused_element
class PickerTranslations with BaseTranslations<PickerLocale, PickerTranslations> {
	/// You can call this constructor and build your own translation instance of this locale.
	/// Constructing via the enum [PickerLocale.build] is preferred.
	PickerTranslations({Map<String, Node>? overrides, PluralResolver? cardinalResolver, PluralResolver? ordinalResolver, TranslationMetadata<PickerLocale, PickerTranslations>? meta})
		: assert(overrides == null, 'Set "translation_overrides: true" in order to enable this feature.'),
		  _meta = meta ?? TranslationMetadata(
		    locale: PickerLocale.zh,
		    overrides: overrides ?? {},
		    cardinalResolver: cardinalResolver,
		    ordinalResolver: ordinalResolver,
		  );

	/// Metadata for the translations of <zh>.
	final TranslationMetadata<PickerLocale, PickerTranslations> _meta;
	@override TranslationMetadata<PickerLocale, PickerTranslations> get $meta => _meta;

	late final PickerTranslations _root = this; // ignore: unused_field

	PickerTranslations $copyWith({TranslationMetadata<PickerLocale, PickerTranslations>? meta}) => PickerTranslations(meta: meta ?? this.$meta);

	// Translations

	/// zh: '最近'
	String get recentAlbum => '最近';

	/// zh: '完成'
	String get done => '完成';

	/// zh: '完成 {count}/{max}'
	String doneCount({required Object count, required Object max}) => '完成 ${count}/${max}';

	/// zh: '你只允许应用访问部分照片和视频'
	String get limitedTip => '你只允许应用访问部分照片和视频';

	/// zh: '管理'
	String get limitedManage => '管理';

	/// zh: '暂无可访问的照片，请点「管理」选择允许访问的照片'
	String get limitedEmptyImages => '暂无可访问的照片，请点「管理」选择允许访问的照片';

	/// zh: '暂无可访问的视频，请点「管理」选择允许访问的视频'
	String get limitedEmptyVideos => '暂无可访问的视频，请点「管理」选择允许访问的视频';

	/// zh: '请前往设置中开启相册权限'
	String get permissionDenied => '请前往设置中开启相册权限';

	/// zh: '选择'
	String get a11ySelect => '选择';

	/// zh: '取消选择'
	String get a11yUnselect => '取消选择';

	/// zh: '拍摄'
	String get capture => '拍摄';

	/// zh: '录像'
	String get record => '录像';

	/// zh: '拍摄失败'
	String get captureFailed => '拍摄失败';
}
