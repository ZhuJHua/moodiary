///
/// Generated file. Do not edit.
///
// coverage:ignore-file
// ignore_for_file: type=lint, unused_import
// dart format off

part of 'strings.g.dart';

// Path: <root>
typedef MuiLocalizationsDataZh = MuiLocalizationsData; // ignore: unused_element
class MuiLocalizationsData with BaseTranslations<MuiLocale, MuiLocalizationsData> {
	/// You can call this constructor and build your own translation instance of this locale.
	/// Constructing via the enum [MuiLocale.build] is preferred.
	MuiLocalizationsData({Map<String, Node>? overrides, PluralResolver? cardinalResolver, PluralResolver? ordinalResolver, TranslationMetadata<MuiLocale, MuiLocalizationsData>? meta})
		: assert(overrides == null, 'Set "translation_overrides: true" in order to enable this feature.'),
		  _meta = meta ?? TranslationMetadata(
		    locale: MuiLocale.zh,
		    overrides: overrides ?? {},
		    cardinalResolver: cardinalResolver,
		    ordinalResolver: ordinalResolver,
		  );

	/// Metadata for the translations of <zh>.
	final TranslationMetadata<MuiLocale, MuiLocalizationsData> _meta;
	@override TranslationMetadata<MuiLocale, MuiLocalizationsData> get $meta => _meta;

	late final MuiLocalizationsData _root = this; // ignore: unused_field

	MuiLocalizationsData $copyWith({TranslationMetadata<MuiLocale, MuiLocalizationsData>? meta}) => MuiLocalizationsData(meta: meta ?? this.$meta);

	// Translations

	/// zh: '确认'
	String get ok => '确认';

	/// zh: '取消'
	String get cancel => '取消';

	/// zh: '关闭'
	String get close => '关闭';

	/// zh: '删除'
	String get remove => '删除';

	/// zh: '返回'
	String get back => '返回';

	/// zh: '选择颜色'
	String get colorPickerTitle => '选择颜色';

	/// zh: '加载中'
	String get toastLoading => '加载中';

	/// zh: '已完成'
	String get completed => '已完成';

	/// zh: '成功'
	String get toastSuccess => '成功';

	/// zh: '出错了'
	String get toastError => '出错了';

	/// zh: '已配置'
	String get configured => '已配置';

	/// zh: '未配置'
	String get notConfigured => '未配置';

	/// zh: '输入'
	String get input => '输入';

	/// zh: '保存'
	String get save => '保存';

	/// zh: '上移'
	String get moveUp => '上移';

	/// zh: '下移'
	String get moveDown => '下移';

	/// zh: '下拉刷新'
	String get refreshPull => '下拉刷新';

	/// zh: '松开刷新'
	String get refreshArmed => '松开刷新';

	/// zh: '正在刷新'
	String get refreshLoading => '正在刷新';

	/// zh: '已更新'
	String get refreshComplete => '已更新';
}
