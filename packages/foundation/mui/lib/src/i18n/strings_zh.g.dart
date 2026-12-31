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

	/// zh: '清空输入'
	String get clearText => '清空输入';

	/// zh: '显示密码'
	String get showPassword => '显示密码';

	/// zh: '隐藏密码'
	String get hidePassword => '隐藏密码';

	/// zh: '返回'
	String get back => '返回';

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

	/// zh: '实况文本'
	String get liveTextInput => '实况文本';

	/// zh: '翻译'
	String get translate => '翻译';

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

	/// zh: '日期'
	String get date => '日期';

	/// zh: '开始日期'
	String get startDate => '开始日期';

	/// zh: '结束日期'
	String get endDate => '结束日期';

	/// zh: '选择日期'
	String get selectDate => '选择日期';

	/// zh: '选择日期范围'
	String get selectDateRange => '选择日期范围';

	/// zh: '再选一天确定范围'
	String get selectAnotherDate => '再选一天确定范围';

	/// zh: '(other) {已选 {count: int} 天}'
	String selectedDays({required int count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '已选 ${count} 天',
	);

	/// zh: '范围内'
	String get inRange => '范围内';

	/// zh: '今天'
	String get today => '今天';

	/// zh: '请输入允许范围内的有效日期'
	String get invalidDate => '请输入允许范围内的有效日期';

	/// zh: '结束日期早于开始日期'
	String get reversedRange => '结束日期早于开始日期';

	/// zh: '清除'
	String get clearRange => '清除';

	/// zh: '上个月'
	String get previousMonth => '上个月';

	/// zh: '下个月'
	String get nextMonth => '下个月';

	/// zh: '上一年'
	String get previousYear => '上一年';

	/// zh: '下一年'
	String get nextYear => '下一年';

	/// zh: '日历'
	String get calendar => '日历';

	/// zh: '小时'
	String get hour => '小时';

	/// zh: '分钟'
	String get minute => '分钟';

	/// zh: '请输入 00–23'
	String get invalidHour => '请输入 00–23';

	/// zh: '请输入 00–59'
	String get invalidMinute => '请输入 00–59';

	/// zh: '下一页'
	String get nextPage => '下一页';

	/// zh: '上一页'
	String get previousPage => '上一页';

	/// zh: '对话框'
	String get dialogLabel => '对话框';

	/// zh: '关闭'
	String get modalBarrierDismissLabel => '关闭';

	/// zh: '底部动作条'
	String get bottomSheetLabel => '底部动作条';

	/// zh: '{count: int} 位数字密码'
	String pinCode({required int count}) => '${count} 位数字密码';

	/// zh: '调整面板宽度'
	String get resizePane => '调整面板宽度';
}
