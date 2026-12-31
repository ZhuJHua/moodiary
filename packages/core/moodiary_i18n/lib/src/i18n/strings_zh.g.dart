///
/// Generated file. Do not edit.
///
// coverage:ignore-file
// ignore_for_file: type=lint, unused_import
// dart format off

part of 'strings.g.dart';

// Path: <root>
typedef TranslationsZh = Translations; // ignore: unused_element
class Translations with BaseTranslations<AppLocale, Translations> {
	/// You can call this constructor and build your own translation instance of this locale.
	/// Constructing via the enum [AppLocale.build] is preferred.
	Translations({Map<String, Node>? overrides, PluralResolver? cardinalResolver, PluralResolver? ordinalResolver, TranslationMetadata<AppLocale, Translations>? meta})
		: assert(overrides == null, 'Set "translation_overrides: true" in order to enable this feature.'),
		  _meta = meta ?? TranslationMetadata(
		    locale: AppLocale.zh,
		    overrides: overrides ?? {},
		    cardinalResolver: cardinalResolver,
		    ordinalResolver: ordinalResolver,
		  );

	/// Metadata for the translations of <zh>.
	final TranslationMetadata<AppLocale, Translations> _meta;
	@override TranslationMetadata<AppLocale, Translations> get $meta => _meta;

	late final Translations _root = this; // ignore: unused_field

	Translations $copyWith({TranslationMetadata<AppLocale, Translations>? meta}) => Translations(meta: meta ?? this.$meta);

	// Translations
	late final Translations$app$zh app = Translations$app$zh.internal(_root);
	late final Translations$assistant$zh assistant = Translations$assistant$zh.internal(_root);
	late final Translations$common$zh common = Translations$common$zh.internal(_root);
	late final Translations$desktop$zh desktop = Translations$desktop$zh.internal(_root);
	late final Translations$diary$zh diary = Translations$diary$zh.internal(_root);
	late final Translations$editor$zh editor = Translations$editor$zh.internal(_root);
	late final Translations$export$zh export = Translations$export$zh.internal(_root);
	late final Translations$insights$zh insights = Translations$insights$zh.internal(_root);
	late final Translations$lock$zh lock = Translations$lock$zh.internal(_root);
	late final Translations$mcp$zh mcp = Translations$mcp$zh.internal(_root);
	late final Translations$media$zh media = Translations$media$zh.internal(_root);
	late final Translations$migration$zh migration = Translations$migration$zh.internal(_root);
	late final Translations$picker$zh picker = Translations$picker$zh.internal(_root);
	late final Translations$reminder$zh reminder = Translations$reminder$zh.internal(_root);
	late final Translations$share$zh share = Translations$share$zh.internal(_root);
	late final Translations$storage$zh storage = Translations$storage$zh.internal(_root);
	late final Translations$sync$zh sync = Translations$sync$zh.internal(_root);
	late final Translations$ui$zh ui = Translations$ui$zh.internal(_root);
}

// Path: app
class Translations$app$zh {
	Translations$app$zh.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// zh: '心情配色'
	String get moodColors => '心情配色';

	/// zh: '经典'
	String get moodPaletteClassic => '经典';

	/// zh: '默认'
	String get moodPaletteDefault => '默认';

	/// zh: '蓝橙'
	String get moodPaletteBlueOrange => '蓝橙';

	/// zh: '色盲友好'
	String get moodPaletteColorblind => '色盲友好';

	/// zh: '强调色'
	String get accentTitle => '强调色';

	/// zh: '番茄红'
	String get accentTomato => '番茄红';

	/// zh: '红色'
	String get accentRed => '红色';

	/// zh: '宝石红'
	String get accentRuby => '宝石红';

	/// zh: '绯红'
	String get accentCrimson => '绯红';

	/// zh: '粉色'
	String get accentPink => '粉色';

	/// zh: '李紫'
	String get accentPlum => '李紫';

	/// zh: '紫色'
	String get accentPurple => '紫色';

	/// zh: '紫罗兰'
	String get accentViolet => '紫罗兰';

	/// zh: '鸢尾紫'
	String get accentIris => '鸢尾紫';

	/// zh: '靛蓝'
	String get accentIndigo => '靛蓝';

	/// zh: '蓝色'
	String get accentBlue => '蓝色';

	/// zh: '青色'
	String get accentCyan => '青色';

	/// zh: '蓝绿'
	String get accentTeal => '蓝绿';

	/// zh: '翡翠绿'
	String get accentJade => '翡翠绿';

	/// zh: '绿色'
	String get accentGreen => '绿色';

	/// zh: '草绿'
	String get accentGrass => '草绿';

	/// zh: '橙色'
	String get accentOrange => '橙色';

	/// zh: '灰色'
	String get accentGray => '灰色';

	/// zh: '浅色预览'
	String get accentPreviewLight => '浅色预览';

	/// zh: '深色预览'
	String get accentPreviewDark => '深色预览';

	/// zh: '写一篇日记'
	String get accentPreviewAction => '写一篇日记';

	/// zh: '日常'
	String get accentPreviewTag => '日常';

	/// zh: '随笔'
	String get accentPreviewTagMuted => '随笔';

	/// zh: '本月记录'
	String get accentPreviewProgress => '本月记录';

	/// zh: '语言'
	String get language => '语言';

	/// zh: '日记'
	String get homeNavigatorDiary => '日记';

	/// zh: '助手'
	String get homeNavigatorAssistant => '助手';

	/// zh: '新建日记'
	String get homePageAddDiaryButton => '新建日记';

	/// zh: '分类已被删除，已切回全部'
	String get categoryDeletedReset => '分类已被删除，已切回全部';

	/// zh: '标签已改名或删除，已切回全部'
	String get tagFilterReset => '标签已改名或删除，已切回全部';

	/// zh: '跟随系统'
	String get languageSystem => '跟随系统';

	/// zh: '简体中文'
	String get languageSimplifiedChinese => '简体中文';

	/// zh: 'English'
	String get languageEnglish => 'English';

	/// zh: '设置'
	String get settingsTitle => '设置';

	/// zh: '数据'
	String get sectionData => '数据';

	/// zh: '回收站'
	String get recycle => '回收站';

	/// zh: '数据同步与备份'
	String get syncBackup => '数据同步与备份';

	/// zh: '分类管理'
	String get categoryManager => '分类管理';

	/// zh: '常用地点'
	String get placeManager => '常用地点';

	/// zh: '足迹'
	String get mapTitle => '足迹';

	/// zh: '显示'
	String get sectionDisplay => '显示';

	/// zh: '日记设置'
	String get diarySettings => '日记设置';

	/// zh: '主题模式'
	String get themeMode => '主题模式';

	/// zh: '字体样式'
	String get fontStyle => '字体样式';

	/// zh: '触感反馈'
	String get hapticsTitle => '触感反馈';

	/// zh: '交互与状态变化时的轻触震动'
	String get hapticsSubtitle => '交互与状态变化时的轻触震动';

	/// zh: '隐私'
	String get sectionPrivacy => '隐私';

	/// zh: '后台隐私保护'
	String get backgroundPrivacy => '后台隐私保护';

	/// zh: '退到后台时遮罩内容'
	String get backgroundPrivacySubtitle => '退到后台时遮罩内容';

	/// zh: '更多'
	String get sectionMore => _root.common.more;

	/// zh: '关于'
	String get about => '关于';

	/// zh: '第三方服务'
	String get services => '第三方服务';

	/// zh: '跟随系统'
	String get themeModeSystem => '跟随系统';

	/// zh: '浅色'
	String get themeModeLight => '浅色';

	/// zh: '深色'
	String get themeModeDark => '深色';

	/// zh: '已选 {count}'
	String homeSelected({required Object count}) => '已选 ${count}';

	/// zh: '没有可删除的日记'
	String get homeNothingToDelete => '没有可删除的日记';

	/// zh: '(other) {已移入回收站（{count} 篇）}'
	String homeMovedToRecycle({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '已移入回收站（${count} 篇）',
	);

	/// zh: '检查更新'
	String get aboutCheckUpdate => '检查更新';

	/// zh: '当前已是最新版本'
	String get aboutUpToDate => '当前已是最新版本';

	/// zh: '发现新版本 {version}'
	String aboutUpdateAvailable({required Object version}) => '发现新版本 ${version}';

	/// zh: '前往下载'
	String get aboutUpdateDownload => '前往下载';

	/// zh: '检查更新失败，请稍后重试'
	String get aboutUpdateFailed => '检查更新失败，请稍后重试';

	/// zh: '源码仓库'
	String get aboutSource => '源码仓库';

	/// zh: '暂无许可证'
	String get noLicenses => '暂无许可证';

	/// zh: '开源许可'
	String get aboutLicenses => '开源许可';

	/// zh: '隐私政策'
	String get aboutPrivacy => '隐私政策';

	/// zh: '字体'
	String get fontTitle => '字体';

	/// zh: '导入 ttf / otf 字体，长按可删除'
	String get fontImportSubtitle => '导入 ttf / otf 字体，长按可删除';

	/// zh: '预览'
	String get fontPreview => '预览';

	/// zh: '字号跟随系统设置，App 内不再单独提供'
	String get fontPreviewSubtitle => '字号跟随系统设置，App 内不再单独提供';

	/// zh: '系统'
	String get fontSystem => '系统';

	/// zh: '删除字体'
	String get fontDeleteTitle => '删除字体';

	/// zh: '确认删除字体「{name}」吗？'
	String fontDeleteMessage({required Object name}) => '确认删除字体「${name}」吗？';

	/// zh: '可变'
	String get fontVariable => '可变';

	/// zh: '添加'
	String get fontAdd => '添加';

	/// zh: '八月的忧愁'
	String get fontPreviewTitle => '八月的忧愁';

	/// zh: '黄水塘里游着白鸭， 高粱梗油青的刚高过头， 这跳动的心怎样安插， 田里一窄条路，八月里这忧愁？ 天是昨夜雨洗过的，山岗 照着太阳又留一片影； 羊跟着放羊的转进村庄， 一大棵树荫下罩着井，又像是心！ 从没有人说过八月什么话， 夏天过去了，也不到秋天。 但我望着田垄，土墙上的瓜， 仍不明白生活同梦怎样的连牵。'
	String get fontPreviewText => '黄水塘里游着白鸭，\n高粱梗油青的刚高过头，\n这跳动的心怎样安插，\n田里一窄条路，八月里这忧愁？\n天是昨夜雨洗过的，山岗\n照着太阳又留一片影；\n羊跟着放羊的转进村庄，\n一大棵树荫下罩着井，又像是心！\n从没有人说过八月什么话，\n夏天过去了，也不到秋天。\n但我望着田垄，土墙上的瓜，\n仍不明白生活同梦怎样的连牵。';

	/// zh: '编辑器'
	String get diaryPrefsEditor => '编辑器';

	/// zh: '首行缩进'
	String get firstLineIndent => '首行缩进';

	/// zh: '展示写作时长'
	String get showWritingTime => '展示写作时长';

	/// zh: '展示字数统计'
	String get showWordCount => '展示字数统计';

	/// zh: '天气与位置'
	String get diaryPrefsWeather => '天气与位置';

	/// zh: '自动记录天气'
	String get autoWeather => '自动记录天气';

	/// zh: '新建日记时从和风天气获取'
	String get autoWeatherSubtitle => '新建日记时从和风天气获取';

	/// zh: '自动记录位置'
	String get autoPosition => '自动记录位置';

	/// zh: '新建日记时从和风天气获取所在城市'
	String get autoPositionSubtitle => '新建日记时从和风天气获取所在城市';

	/// zh: '自动匹配常用地点'
	String get autoNearestPlace => '自动匹配常用地点';

	/// zh: '新建日记时若在某个常用地点附近，就记为该地点而不是城市'
	String get autoNearestPlaceSubtitle => '新建日记时若在某个常用地点附近，就记为该地点而不是城市';

	/// zh: '需先配置和风天气'
	String get qweatherRequired => '需先配置和风天气';

	/// zh: '去配置'
	String get qweatherSetup => '去配置';

	/// zh: 'AI 助手'
	String get servicesAssistant => 'AI 助手';

	/// zh: '和风天气'
	String get servicesQweather => '和风天气';

	/// zh: 'devapi.qweather.com 或自定义'
	String get servicesQweatherHostHint => 'devapi.qweather.com 或自定义';

	/// zh: '地图'
	String get servicesMap => '地图';

	/// zh: '已保存'
	String get servicesSaved => _root.common.saved;

	/// zh: '保存失败，请重试'
	String get servicesSaveFailed => '保存失败，请重试';

	/// zh: '记录天数'
	String get dashJournalDays => '记录天数';

	/// zh: '总字数'
	String get dashWordCount => '总字数';

	/// zh: '分类数'
	String get dashCategoryCount => '分类数';

	/// zh: '标签数'
	String get dashTagCount => '标签数';

	/// zh: '我的'
	String get homeNavigatorMe => '我的';

	/// zh: '我的'
	String get meTitle => '我的';

	/// zh: '过去一年'
	String get meYearLabel => '过去一年';

	/// zh: '本月 {count} 篇'
	String meThisMonth({required Object count}) => '本月 ${count} 篇';

	/// zh: '连续 {count} 天'
	String meStreak({required Object count}) => '连续 ${count} 天';

	/// zh: '点一个格子看那天'
	String get meHeatmapHint => '点一个格子看那天';

	/// zh: '写下第一篇，点亮第一格'
	String get meHeatmapEmpty => '写下第一篇，点亮第一格';

	/// zh: '写作热力图'
	String get meHeatmapSemantics => '写作热力图';

	/// zh: '没有记录'
	String get meDayNothing => '没有记录';

	/// zh: '少'
	String get meLegendLess => '少';

	/// zh: '多'
	String get meLegendMore => '多';

	/// zh: '回顾'
	String get meSectionRecall => '回顾';

	/// zh: '管理'
	String get meSectionManage => '管理';

	/// zh: '日历'
	String get meCalendar => '日历';

	/// zh: '功能'
	String get sectionFeature => '功能';

	/// zh: '智能助手'
	String get assistantEntry => '智能助手';

	/// zh: '已关闭'
	String get assistantStatusOff => '已关闭';

	/// zh: '压测数据（调试）'
	String get stressTitle => '压测数据（调试）';

	/// zh: '批量生成或清除随机双链日记，用于图谱性能测试'
	String get stressSubtitle => '批量生成或清除随机双链日记，用于图谱性能测试';

	/// zh: '压测数据'
	String get stressDialogTitle => '压测数据';

	/// zh: '用于知识图谱等极限性能测试。每篇随机链接 {min}–{max} 篇其他日记，正文首行以「{prefix}」开头，可一键清除。'
	String stressDialogMessage({required Object min, required Object max, required Object prefix}) => '用于知识图谱等极限性能测试。每篇随机链接 ${min}–${max} 篇其他日记，正文首行以「${prefix}」开头，可一键清除。';

	/// zh: '清除压测'
	String get stressClear => '清除压测';

	/// zh: '生成'
	String get stressGenerate => '生成';

	/// zh: '生成数量'
	String get stressCountTitle => '生成数量';

	/// zh: '数量需在 {min}–{max} 之间'
	String stressCountRange({required Object min, required Object max}) => '数量需在 ${min}–${max} 之间';

	/// zh: '正在生成'
	String get stressGenerating => '正在生成';

	/// zh: '生成失败'
	String get stressGenerateFailed => '生成失败';

	/// zh: '(other) {已生成 {count} 篇双链日记}'
	String stressGenerated({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '已生成 ${count} 篇双链日记',
	);

	/// zh: '没有压测日记'
	String get stressEmpty => '没有压测日记';

	/// zh: '正在清除'
	String get stressClearing => '正在清除';

	/// zh: '清除失败'
	String get stressClearFailed => '清除失败';

	/// zh: '(other) {已清除 {count} 篇压测日记}'
	String stressCleared({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '已清除 ${count} 篇压测日记',
	);

	/// zh: '数据修复'
	String get repairTitle => '数据修复';

	/// zh: '检查并修复日记的衍生数据'
	String get repairSubtitle => '检查并修复日记的衍生数据';

	/// zh: '将扫描全部日记，重新生成卡片预览与媒体引用、清理失效分类并重建搜索索引，不会改动日记正文。'
	String get repairMessage => '将扫描全部日记，重新生成卡片预览与媒体引用、清理失效分类并重建搜索索引，不会改动日记正文。';

	/// zh: '开始修复'
	String get repairStart => '开始修复';

	/// zh: '正在修复数据…'
	String get repairRunning => '正在修复数据…';

	/// zh: '数据修复失败'
	String get repairFailed => '数据修复失败';

	/// zh: '(other) {共扫描 {count} 篇日记。}'
	String repairScanned({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '共扫描 ${count} 篇日记。',
	);

	/// zh: '所有数据正常，无需修复。'
	String get repairAllGood => '所有数据正常，无需修复。';

	/// zh: '(other) {修复 {count} 篇：}'
	String repairFixed({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '修复 ${count} 篇：',
	);

	/// zh: '· 卡片预览 {count} 篇'
	String repairFixedPreview({required Object count}) => '· 卡片预览 ${count} 篇';

	/// zh: '· 媒体引用 {count} 篇'
	String repairFixedMedia({required Object count}) => '· 媒体引用 ${count} 篇';

	/// zh: '(other) {搜索索引已重建（{count} 篇）。}'
	String repairReindexed({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '搜索索引已重建（${count} 篇）。',
	);

	/// zh: '修复完成'
	String get repairDoneTitle => '修复完成';

	/// zh: '好'
	String get repairOk => '好';

	/// zh: '图片优化'
	String get imageOptimizeTitle => '图片优化';

	/// zh: '转码旧的 HEIC 图片，补齐缩略图'
	String get imageOptimizeSubtitle => '转码旧的 HEIC 图片，补齐缩略图';

	/// zh: '日记里的 HEIC 图片会转成 JPG（原文件删除，正文引用一并更新），然后为所有图片补齐缩略图。图片多时需要几分钟，期间请不要退出。'
	String get imageOptimizeMessage => '日记里的 HEIC 图片会转成 JPG（原文件删除，正文引用一并更新），然后为所有图片补齐缩略图。图片多时需要几分钟，期间请不要退出。';

	/// zh: '开始'
	String get imageOptimizeStart => '开始';

	/// zh: '正在处理图片'
	String get imageOptimizeRunning => '正在处理图片';

	/// zh: '优化完成'
	String get imageOptimizeDoneTitle => '优化完成';

	/// zh: '(other) {共检查 {count} 张图片。}'
	String imageOptimizeScanned({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '共检查 ${count} 张图片。',
	);

	/// zh: '(other) {HEIC 转为 JPG {count} 张。}'
	String imageOptimizeConverted({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: 'HEIC 转为 JPG ${count} 张。',
	);

	/// zh: '(other) {转码失败 {count} 张（文件损坏或无法读取），已保持原样。}'
	String imageOptimizeConvertFailed({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '转码失败 ${count} 张（文件损坏或无法读取），已保持原样。',
	);

	/// zh: '缩略图已就绪。'
	String get imageOptimizeThumbs => '缩略图已就绪。';

	/// zh: '图片优化失败'
	String get imageOptimizeFailed => '图片优化失败';

	/// zh: '好'
	String get imageOptimizeOk => '好';

	/// zh: '字体名称获取失败'
	String get fontNameFailed => '字体名称获取失败';

	/// zh: '字体已存在'
	String get fontExists => '字体已存在';

	/// zh: '页面不存在'
	String get routeErrorTitle => '页面不存在';

	/// zh: '返回首页'
	String get routeErrorBackHome => '返回首页';

	/// zh: '偏好'
	String get sectionPreferences => '偏好';

	/// zh: '智能与服务'
	String get sectionSmartServices => '智能与服务';

	/// zh: '通用'
	String get settingsGeneral => '通用';

	/// zh: '外观'
	String get settingsAppearance => '外观';

	/// zh: '日记与编辑器'
	String get settingsDiaryAndEditor => '日记与编辑器';

	/// zh: '隐私与锁定'
	String get settingsPrivacyAndLock => '隐私与锁定';

	/// zh: '同步与备份'
	String get settingsSyncAndBackup => '同步与备份';

	/// zh: '应用语言'
	String get appLanguage => '应用语言';

	/// zh: '系统默认'
	String get fontSystemDefault => '系统默认';

	/// zh: '黄水塘里游着白鸭， 高粱梗油青的刚高过头， 这跳动的心怎样安插， 田里一窄条路，八月里这忧愁？ 天是昨夜雨洗过的，山岗 照着太阳又留一片影。'
	String get fontSample => '黄水塘里游着白鸭，\n高粱梗油青的刚高过头，\n这跳动的心怎样安插，\n田里一窄条路，八月里这忧愁？\n天是昨夜雨洗过的，山岗\n照着太阳又留一片影。';

	/// zh: '预设配色'
	String get accentPresets => '预设配色';

	/// zh: '项目与法律信息'
	String get aboutLegal => '项目与法律信息';

	/// zh: '版本 {value}'
	String aboutVersion({required Object value}) => '版本 ${value}';

	/// zh: '搜索组件名称（共 {count} 项）'
	String licenseSearchPackages({required Object count}) => '搜索组件名称（共 ${count} 项）';

	/// zh: '{count} 份许可'
	String licenseCount({required Object count}) => '${count} 份许可';

	/// zh: '第 {index} / {total} 份'
	String licenseIndex({required Object index, required Object total}) => '第 ${index} / ${total} 份';

	/// zh: '复制全文'
	String get licenseCopyAll => '复制全文';

	/// zh: 'Moodiary 是遵循 GNU Affero General Public License v3.0 许可的自由软件。以下为本应用包含的开源 Dart、Rust 与 JavaScript 组件许可信息。'
	String get licenseIntro => 'Moodiary 是遵循 GNU Affero General Public License v3.0 许可的自由软件。以下为本应用包含的开源 Dart、Rust 与 JavaScript 组件许可信息。';

	/// zh: '和风天气 API Key'
	String get servicesQweatherKeyTitle => '和风天气 API Key';

	/// zh: '用于为日记自动记录当日天气，密钥仅保存在本机钥匙串中'
	String get servicesQweatherKeyHint => '用于为日记自动记录当日天气，密钥仅保存在本机钥匙串中';

	/// zh: 'API Host'
	String get servicesApiHost => 'API Host';

	/// zh: '常规'
	String get sectionGeneral => '常规';
}

// Path: assistant
class Translations$assistant$zh {
	Translations$assistant$zh.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// zh: '对话'
	String get chats => '对话';

	/// zh: '切换对话列表'
	String get toggleChats => '切换对话列表';

	/// zh: '重命名对话'
	String get renameChat => '重命名对话';

	/// zh: '删除对话'
	String get deleteChat => '删除对话';

	/// zh: '待确认'
	String get pendingApproval => '待确认';

	/// zh: '连接后，助手可以检索、整理和回顾日记。'
	String get connectHint => '连接后，助手可以检索、整理和回顾日记。';

	/// zh: 'API Key 仅保存在本机安全存储，不会上传至 Moodiary 服务器'
	String get keyPrivacy => 'API Key 仅保存在本机安全存储，不会上传至 Moodiary 服务器';

	/// zh: '切换对话并停止生成？'
	String get stopAndSwitch => '切换对话并停止生成？';

	/// zh: '将保留已生成的回复。'
	String get partialReply => '将保留已生成的回复。';

	/// zh: '放弃当前草稿？'
	String get discardDraft => '放弃当前草稿？';

	/// zh: '切换对话会清空尚未发送的内容。'
	String get discardHint => '切换对话会清空尚未发送的内容。';

	/// zh: '智能助手'
	String get settingFunctionAIAssistant => '智能助手';

	/// zh: '编辑'
	String get diaryEdit => _root.common.edit;

	/// zh: '说点什么…'
	String get inputHint => '说点什么…';

	/// zh: '回到底部'
	String get scrollToBottom => '回到底部';

	/// zh: '发送'
	String get send => '发送';

	/// zh: '尚未配置可用的模型供应商，点击前往配置。'
	String get notConfiguredBanner => '尚未配置可用的模型供应商，点击前往配置。';

	/// zh: '请先在「模型供应商」中添加并选择一个可用的供应商。'
	String get needProvider => '请先在「模型供应商」中添加并选择一个可用的供应商。';

	/// zh: '请先在「模型供应商」中填写 API Key。'
	String get needApiKey => '请先在「模型供应商」中填写 API Key。';

	/// zh: 'AI 助手配置'
	String get settingTitle => 'AI 助手配置';

	/// zh: '已切换到 {model}'
	String modelSwitched({required Object model}) => '已切换到 ${model}';

	/// zh: '加载中…'
	String get providerEntryLoading => '加载中…';

	/// zh: '尚未添加供应商，点击去添加'
	String get providerEntryEmpty => '尚未添加供应商，点击去添加';

	/// zh: '默认供应商已不可用，点击重新选择'
	String get providerEntryDefaultGone => '默认供应商已不可用，点击重新选择';

	/// zh: '已复制'
	String get copied => '已复制';

	/// zh: '复制'
	String get copyTooltip => _root.common.copy;

	/// zh: '新对话'
	String get newChat => '新对话';

	/// zh: '压缩历史'
	String get menuCompactNow => '压缩历史';

	/// zh: '助手设置'
	String get menuSettings => '助手设置';

	/// zh: '已压缩较早的消息'
	String get compactedNow => '已压缩较早的消息';

	/// zh: '没有可压缩的内容'
	String get compactNothing => '没有可压缩的内容';

	/// zh: '压缩失败，请稍后再试'
	String get compactFailed => '压缩失败，请稍后再试';

	/// zh: '「{name}」缺少 API Key，点此填写'
	String providerKeyMissingBanner({required Object name}) => '「${name}」缺少 API Key，点此填写';

	/// zh: '原供应商已删除，正在用「{name}」回答，点此换一个'
	String providerMissingBanner({required Object name}) => '原供应商已删除，正在用「${name}」回答，点此换一个';

	/// zh: '切换模型'
	String get modelSwitchTitle => '切换模型';

	/// zh: '(other) {该模型不读图，历史中的 {count} 张图片会被跳过。}'
	String modelSwitchNoImages({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '该模型不读图，历史中的 ${count} 张图片会被跳过。',
	);

	/// zh: '已选的图片将被移除。'
	String get modelSwitchDropPending => '已选的图片将被移除。';

	/// zh: '该模型上下文更小，发送前会先压缩历史。'
	String get modelSwitchSmallerContext => '该模型上下文更小，发送前会先压缩历史。';

	/// zh: '仍要切换'
	String get modelSwitchConfirm => '仍要切换';

	/// zh: '启用智能助手'
	String get enableAssistant => '启用智能助手';

	/// zh: '入口已隐藏'
	String get entryPointsHidden => '入口已隐藏';

	/// zh: '还没有连接模型'
	String get noModelConnected => '还没有连接模型';

	/// zh: '连接模型'
	String get connectModel => '连接模型';

	/// zh: '隐藏助手'
	String get hideAssistant => '隐藏助手';

	/// zh: '已隐藏智能助手'
	String get assistantHidden => '已隐藏智能助手';

	/// zh: '还没有对话'
	String get historyEmpty => '还没有对话';

	/// zh: '今天'
	String get historyToday => _root.common.today;

	/// zh: '近 7 天'
	String get historyLast7 => '近 7 天';

	/// zh: '更早'
	String get historyEarlier => '更早';

	/// zh: '未配置'
	String get historyModelUnset => '未配置';

	/// zh: '停止生成'
	String get stop => '停止生成';

	/// zh: '重新回答'
	String get regenerate => '重新回答';

	/// zh: '思考中…'
	String get thinking => '思考中…';

	/// zh: '协议'
	String get protocolTitle => '协议';

	/// zh: '切换协议？'
	String get protocolSwitchTitle => '切换协议？';

	/// zh: '切换协议将清空已配置的模型列表。'
	String get protocolSwitchMessage => '切换协议将清空已配置的模型列表。';

	/// zh: 'OpenAI /chat/completions'
	String get protocolOpenAiCompletions => 'OpenAI /chat/completions';

	/// zh: 'OpenAI /responses'
	String get protocolOpenAiResponses => 'OpenAI /responses';

	/// zh: 'Anthropic /messages'
	String get protocolAnthropicMessages => 'Anthropic /messages';

	/// zh: '从端点获取模型列表'
	String get modelListFetch => '从端点获取模型列表';

	/// zh: '请先填写 API Key'
	String get modelListNeedKey => '请先填写 API Key';

	/// zh: '可手动填写模型'
	String get modelListManualHint => '可手动填写模型';

	/// zh: '(other) {获取到 {count} 个模型}'
	String modelListFetched({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '获取到 ${count} 个模型',
	);

	/// zh: '连接超时'
	String get netTimeout => '连接超时';

	/// zh: '网络不可用，请检查连接'
	String get netUnreachable => '网络不可用，请检查连接';

	/// zh: '服务端返回 {code}'
	String netStatus({required Object code}) => '服务端返回 ${code}';

	/// zh: '返回的数据无法解析'
	String get netDecode => '返回的数据无法解析';

	/// zh: '请求失败'
	String get netUnknown => '请求失败';

	/// zh: '不思考'
	String get reasoningOff => '不思考';

	/// zh: '极低'
	String get reasoningLevelMinimal => '极低';

	/// zh: '低'
	String get reasoningLevelLow => '低';

	/// zh: '中'
	String get reasoningLevelMedium => '中';

	/// zh: '高'
	String get reasoningLevelHigh => '高';

	/// zh: '最高'
	String get reasoningLevelMax => '最高';

	/// zh: '已思考 {duration} 秒'
	String thoughtFor({required Object duration}) => '已思考 ${duration} 秒';

	/// zh: '工具'
	String get tool => '工具';

	/// zh: '工具按权限模式执行：读取直接跑，写入按模式确认。删除类操作请留意：日记会进回收站，记忆则是永久删除。'
	String get toolSectionNote => '工具按权限模式执行：读取直接跑，写入按模式确认。删除类操作请留意：日记会进回收站，记忆则是永久删除。';

	/// zh: '个性化'
	String get personalSectionTitle => '个性化';

	/// zh: '助手说明'
	String get notesTitle => '助手说明';

	/// zh: '未填写'
	String get notesEmpty => '未填写';

	/// zh: '写给助手的话，每次对话都会带上：怎么称呼你、偏好、忌讳。'
	String get notesLede => '写给助手的话，每次对话都会带上：怎么称呼你、偏好、忌讳。';

	/// zh: '说明'
	String get notesFieldLabel => '说明';

	/// zh: '已保存'
	String get notesSaved => _root.common.saved;

	/// zh: '助手记忆'
	String get memoryTitle => '助手记忆';

	/// zh: '已记住的内容'
	String get savedMemories => '已记住的内容';

	/// zh: '{count} 条'
	String memoryCount({required Object count}) => '${count} 条';

	/// zh: '开启后助手才会记住你告诉它的事，只存在这台设备上'
	String get memoryTileSubtitle => '开启后助手才会记住你告诉它的事，只存在这台设备上';

	/// zh: '助手记下的关于你的事。只存在这台设备上，不会同步也不会进导出。'
	String get memoryLede => '助手记下的关于你的事。只存在这台设备上，不会同步也不会进导出。';

	/// zh: '搜索记忆'
	String get memorySearchHint => '搜索记忆';

	/// zh: '{date} · {source}'
	String memoryMeta({required Object date, required Object source}) => '${date} · ${source}';

	/// zh: '你说的'
	String get memorySourceSaid => '你说的';

	/// zh: '你让我记的'
	String get memorySourceAsked => '你让我记的';

	/// zh: '偏好'
	String get memoryKindPreference => '偏好';

	/// zh: '主题'
	String get memoryKindTheme => '主题';

	/// zh: '目标'
	String get memoryKindGoal => '目标';

	/// zh: '事实'
	String get memoryKindFact => '事实';

	/// zh: '删除这条记忆？'
	String get memoryDeleteTitle => '删除这条记忆？';

	/// zh: '「{text}」会被永久删除，助手之后不会再记得它。'
	String memoryDeleteMessage({required Object text}) => '「${text}」会被永久删除，助手之后不会再记得它。';

	/// zh: '清空全部记忆？'
	String get memoryClearTitle => '清空全部记忆？';

	/// zh: '助手记下的所有事都会被永久删除，无法恢复。'
	String get memoryClearMessage => '助手记下的所有事都会被永久删除，无法恢复。';

	/// zh: '全部清空'
	String get memoryClearConfirm => '全部清空';

	/// zh: '编辑'
	String get memoryEdit => _root.common.edit;

	/// zh: '编辑记忆'
	String get memoryEditTitle => '编辑记忆';

	/// zh: '内容'
	String get memoryFieldText => '内容';

	/// zh: '类别'
	String get memoryFieldKind => '类别';

	/// zh: '还没有记忆'
	String get memoryEmpty => '还没有记忆';

	/// zh: '聊天时说一句「记住……」，或者告诉助手你的习惯，它就会存下来。'
	String get memoryEmptyDes => '聊天时说一句「记住……」，或者告诉助手你的习惯，它就会存下来。';

	/// zh: '没有匹配的记忆'
	String get memoryNoMatch => '没有匹配的记忆';

	/// zh: '查找日记'
	String get toolSearchTitle => '查找日记';

	/// zh: '按关键词查找你的本地日记，也能按时间范围和分类浏览。'
	String get toolSearchDes => '按关键词查找你的本地日记，也能按时间范围和分类浏览。';

	/// zh: '读取日记全文'
	String get toolGetTitle => '读取日记全文';

	/// zh: '按 id 读取日记的完整内容，可一次读多篇。'
	String get toolGetDes => '按 id 读取日记的完整内容，可一次读多篇。';

	/// zh: '日记概览'
	String get toolOverviewTitle => '日记概览';

	/// zh: '统计日记总数、各分类篇数与时间跨度。'
	String get toolOverviewDes => '统计日记总数、各分类篇数与时间跨度。';

	/// zh: '创建日记'
	String get toolCreateTitle => '创建日记';

	/// zh: '按你的请求把内容保存为一篇新的本地日记。'
	String get toolCreateDes => '按你的请求把内容保存为一篇新的本地日记。';

	/// zh: '修改日记'
	String get toolUpdateTitle => '修改日记';

	/// zh: '按你的要求修改日记的正文、心情或归类，可一次改多篇。'
	String get toolUpdateDes => '按你的要求修改日记的正文、心情或归类，可一次改多篇。';

	/// zh: '删除日记'
	String get toolDeleteTitle => '删除日记';

	/// zh: '把指定日记移入回收站（可在回收站恢复），可一次删多篇。'
	String get toolDeleteDes => '把指定日记移入回收站（可在回收站恢复），可一次删多篇。';

	/// zh: '查看分类'
	String get toolListCategoriesTitle => '查看分类';

	/// zh: '列出你的全部日记分类。'
	String get toolListCategoriesDes => '列出你的全部日记分类。';

	/// zh: '创建分类'
	String get toolCreateCategoryTitle => '创建分类';

	/// zh: '新建日记分类。'
	String get toolCreateCategoryDes => '新建日记分类。';

	/// zh: '重命名分类'
	String get toolUpdateCategoryTitle => '重命名分类';

	/// zh: '修改分类的名称。'
	String get toolUpdateCategoryDes => '修改分类的名称。';

	/// zh: '删除分类'
	String get toolDeleteCategoryTitle => '删除分类';

	/// zh: '删除分类（仅当其下没有日记时）。'
	String get toolDeleteCategoryDes => '删除分类（仅当其下没有日记时）。';

	/// zh: '回忆记忆'
	String get toolRecallMemoryTitle => '回忆记忆';

	/// zh: '按需查找助手保存过的关于你的长期记忆，只在需要时调用。'
	String get toolRecallMemoryDes => '按需查找助手保存过的关于你的长期记忆，只在需要时调用。';

	/// zh: '记住事实'
	String get toolRememberTitle => '记住事实';

	/// zh: '把关于你的长期事实（稳定偏好 / 反复出现的主题 / 持续目标）保存下来，供日后对话记起。'
	String get toolRememberDes => '把关于你的长期事实（稳定偏好 / 反复出现的主题 / 持续目标）保存下来，供日后对话记起。';

	/// zh: '删除记忆'
	String get toolForgetTitle => '删除记忆';

	/// zh: '删除已保存的记忆。'
	String get toolForgetDes => '删除已保存的记忆。';

	/// zh: '已折叠较早的消息以节省上下文'
	String get compactionNotice => '已折叠较早的消息以节省上下文';

	/// zh: '上下文摘要'
	String get compactionSheetTitle => '上下文摘要';

	/// zh: '为节省上下文，较早的消息已折叠成下面的摘要发送给模型。完整消息仍保留在本会话中，可随时向上翻看。'
	String get compactionSheetNote => '为节省上下文，较早的消息已折叠成下面的摘要发送给模型。完整消息仍保留在本会话中，可随时向上翻看。';

	/// zh: '恢复完整历史'
	String get compactionRestore => '恢复完整历史';

	/// zh: '使用前必读'
	String get disclaimerTitle => '使用前必读';

	/// zh: 'Moodiary 助手由第三方大语言模型驱动，使用前请知悉： • AI 生成的内容可能不准确、不完整甚至具有误导性，请勿将其作为医疗、心理、法律、财务等专业建议，或任何重要决策的依据。 • 发送消息后，你输入的内容会被发送给你所配置的模型供应商；当助手调用日记工具时，相关的本地日记摘要也会一并发送以生成回复。是否信任该供应商由你自行判断。 • 你的 API Key 仅保存在本机安全存储，不会上传到 Moodiary 的服务器。 继续使用即代表你已知悉并接受以上风险。'
	String get disclaimerContent => 'Moodiary 助手由第三方大语言模型驱动，使用前请知悉：\n\n• AI 生成的内容可能不准确、不完整甚至具有误导性，请勿将其作为医疗、心理、法律、财务等专业建议，或任何重要决策的依据。\n\n• 发送消息后，你输入的内容会被发送给你所配置的模型供应商；当助手调用日记工具时，相关的本地日记摘要也会一并发送以生成回复。是否信任该供应商由你自行判断。\n\n• 你的 API Key 仅保存在本机安全存储，不会上传到 Moodiary 的服务器。\n\n继续使用即代表你已知悉并接受以上风险。';

	/// zh: 'Moodiary 本地助手在你的这台设备上离线运行，使用前请知悉： • AI 生成的内容可能不准确、不完整甚至具有误导性，请勿将其作为医疗、心理、法律、财务等专业建议，或任何重要决策的依据。 • 所有推理均在本机完成，你的消息与日记内容不会上传至任何第三方模型供应商或 Moodiary 服务器。 继续使用即代表你已知悉并接受以上说明。'
	String get disclaimerLocalContent => 'Moodiary 本地助手在你的这台设备上离线运行，使用前请知悉：\n\n• AI 生成的内容可能不准确、不完整甚至具有误导性，请勿将其作为医疗、心理、法律、财务等专业建议，或任何重要决策的依据。\n\n• 所有推理均在本机完成，你的消息与日记内容不会上传至任何第三方模型供应商或 Moodiary 服务器。\n\n继续使用即代表你已知悉并接受以上说明。';

	/// zh: '同意并继续'
	String get disclaimerAgree => '同意并继续';

	/// zh: '暂不使用'
	String get disclaimerDecline => '暂不使用';

	/// zh: '需先同意免责声明才能使用助手'
	String get disclaimerGateTitle => '需先同意免责声明才能使用助手';

	/// zh: '查看免责声明'
	String get disclaimerGateAction => '查看免责声明';

	/// zh: '[图片]'
	String get imageMessageLabel => '[图片]';

	/// zh: '查看日记'
	String get citationRead => '查看日记';

	/// zh: '创建日记'
	String get citationCreated => '创建日记';

	/// zh: '修改日记'
	String get citationUpdated => '修改日记';

	/// zh: '删除日记'
	String get citationDeleted => '删除日记';

	/// zh: '{count} 篇'
	String citationCount({required Object count}) => '${count} 篇';

	/// zh: '早上好'
	String get emptyGreetingMorning => '早上好';

	/// zh: '下午好'
	String get emptyGreetingAfternoon => '下午好';

	/// zh: '晚上好'
	String get emptyGreetingEvening => '晚上好';

	/// zh: '想记录些什么？'
	String get emptySubtitle => '想记录些什么？';

	/// zh: '本地模型'
	String get localModels => '本地模型';

	/// zh: '尚未下载对话模型'
	String get localNoChatModel => '尚未下载对话模型';

	/// zh: '使用本地模型'
	String get localStart => '使用本地模型';

	/// zh: '使用云端模型'
	String get localCloud => '使用云端模型';

	/// zh: '需要 API Key'
	String get localKey => '需要 API Key';

	/// zh: '连接'
	String get localConnect => '连接';

	/// zh: '其他本地模型'
	String get localOthers => '其他本地模型';

	/// zh: '需要 {gb} GB 以上内存'
	String localRequired({required Object gb}) => '需要 ${gb} GB 以上内存';

	/// zh: '需要 {vram} GB 显存和 {ram} GB 内存'
	String localRequiredDiscrete({required Object vram, required Object ram}) => '需要 ${vram} GB 显存和 ${ram} GB 内存';

	/// zh: '需要 {vram} GB 显存、{ram} GB 内存（合计 {total} GB）'
	String localRequiredDiscreteTotal({required Object vram, required Object ram, required Object total}) => '需要 ${vram} GB 显存、${ram} GB 内存（合计 ${total} GB）';

	/// zh: '{k}K 上下文'
	String localContext({required Object k}) => '${k}K 上下文';

	/// zh: '对话模型'
	String get localChat => '对话模型';

	/// zh: '推荐'
	String get localRecommended => '推荐';

	/// zh: '思考'
	String get localThinking => '思考';

	/// zh: '正在准备 {percent}%'
	String localPreparing({required Object percent}) => '正在准备 ${percent}%';

	/// zh: '正在加载模型 {percent}%'
	String localLoading({required Object percent}) => '正在加载模型 ${percent}%';

	/// zh: '此设备上没有原来的模型供应商。'
	String get localUnavailable => '此设备上没有原来的模型供应商。';

	/// zh: '需要配备 Apple 芯片且内存不低于 16 GB 的 Mac。'
	String get localHardwareUnsupported => '需要配备 Apple 芯片且内存不低于 16 GB 的 Mac。';

	/// zh: '需要支持 Vulkan 1.2 且显存不低于 6 GB、内存不低于 16 GB 的 Windows 设备。'
	String get localHardwareUnsupportedWindows => '需要支持 Vulkan 1.2 且显存不低于 6 GB、内存不低于 16 GB 的 Windows 设备。';

	/// zh: '原本地模型已删除，点此切换到其他已下载的本地模型'
	String get localModelMissing => '原本地模型已删除，点此切换到其他已下载的本地模型';

	/// zh: '已跳过这项操作。接下来想做什么？'
	String get localSkipped => '已跳过这项操作。接下来想做什么？';

	/// zh: '对话太长，请缩短问题或开始新对话。'
	String get localContextFull => '对话太长，请缩短问题或开始新对话。';

	/// zh: '这次操作的内容太长，未执行。请分段重试。'
	String get localCallTooLong => '这次操作的内容太长，未执行。请分段重试。';

	/// zh: '现有信息不足，暂时无法回答。'
	String get localNoAnswer => '现有信息不足，暂时无法回答。';

	/// zh: '显存或内存不足，请关闭其他应用，或换用更小的模型。'
	String get localOOM => '显存或内存不足，请关闭其他应用，或换用更小的模型。';

	/// zh: '本地对话只能使用本地模型。请新建对话使用云端模型。'
	String get localOnly => '本地对话只能使用本地模型。请新建对话使用云端模型。';

	/// zh: '本机内存 {gb} GB'
	String localMemory({required Object gb}) => '本机内存 ${gb} GB';

	/// zh: '显存 {vram} GB · 内存 {ram} GB'
	String localMemoryDiscrete({required Object vram, required Object ram}) => '显存 ${vram} GB · 内存 ${ram} GB';

	/// zh: '检索模型'
	String get localSearch => '检索模型';

	/// zh: '用于搜索和 AI 助手'
	String get localSearchPurpose => '用于搜索和 AI 助手';

	/// zh: '其他'
	String get localOther => _root.common.other;

	/// zh: '模型源'
	String get localSource => '模型源';

	/// zh: '暂停下载后可切换'
	String get localSourceLocked => '暂停下载后可切换';

	/// zh: '删除「{name}」模型？'
	String localDelete({required Object name}) => '删除「${name}」模型？';

	/// zh: '同时删除未完成的下载。日记不受影响。'
	String get localDeleteHint => '同时删除未完成的下载。日记不受影响。';

	/// zh: '导入模型'
	String get localImport => '导入模型';

	/// zh: '(other) {已导入 {count} 个模型文件}'
	String localImportDone({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '已导入 ${count} 个模型文件',
	);

	/// zh: '所选模型已存在'
	String get localImportExisting => '所选模型已存在';

	/// zh: '未匹配到支持的模型文件'
	String get localImportNoMatch => '未匹配到支持的模型文件';

	/// zh: '模型供应商'
	String get modelProviderTitle => '模型供应商';

	/// zh: '新增'
	String get modelProviderAdd => '新增';

	/// zh: '缺少 Key'
	String get modelProviderNoKey => '缺少 Key';

	/// zh: '还没有模型供应商'
	String get modelProviderEmptyTitle => '还没有模型供应商';

	/// zh: '点击右下角「新增」添加一个服务商'
	String get modelProviderEmptyHint => '点击右下角「新增」添加一个服务商';

	/// zh: '删除供应商'
	String get modelProviderDeleteTitle => '删除供应商';

	/// zh: '确定删除「{name}」？其 API Key 也会一并清除。'
	String modelProviderDeleteContent({required Object name}) => '确定删除「${name}」？其 API Key 也会一并清除。';

	/// zh: '(other) {{count} 个会话正在用它，之后会改用默认供应商回答。}'
	String modelProviderDeleteAffects({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '${count} 个会话正在用它，之后会改用默认供应商回答。',
	);

	/// zh: '已删除'
	String get modelProviderDeleted => _root.common.deleted;

	/// zh: '新增供应商'
	String get modelProviderEditNew => '新增供应商';

	/// zh: '编辑供应商'
	String get modelProviderEditEdit => '编辑供应商';

	/// zh: '例如 DeepSeek / 本地 Ollama'
	String get modelProviderNameHint => '例如 DeepSeek / 本地 Ollama';

	/// zh: '接口地址'
	String get modelProviderBaseUrl => '接口地址';

	/// zh: '留空使用该协议官方端点'
	String get modelProviderBaseUrlHint => '留空使用该协议官方端点';

	/// zh: 'API Key'
	String get modelProviderApiKey => 'API Key';

	/// zh: '已配置，留空保持不变'
	String get modelProviderApiKeyHintSet => '已配置，留空保持不变';

	/// zh: '粘贴 API Key'
	String get modelProviderApiKeyHintUnset => '粘贴 API Key';

	/// zh: '请填写名称'
	String get modelProviderNeedName => '请填写名称';

	/// zh: '请填写模型'
	String get modelProviderNeedModel => '请填写模型';

	/// zh: '已保存'
	String get modelProviderSaved => _root.common.saved;

	/// zh: '获取 API Key'
	String get modelProviderGetApiKey => '获取 API Key';

	/// zh: '选择供应商'
	String get llmPickerTitle => '选择供应商';

	/// zh: '手动填写供应商配置'
	String get llmPickerCustomDes => '手动填写供应商配置';

	/// zh: '刷新'
	String get llmPickerRefresh => '刷新';

	/// zh: '已更新'
	String get llmPickerRefreshed => '已更新';

	/// zh: '加载失败'
	String get llmPickerLoadFailed => '加载失败';

	/// zh: '(other) {{count} 个模型}'
	String llmPickerModelCount({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '${count} 个模型',
	);

	/// zh: '更新于 {time}'
	String llmPickerUpdatedAt({required Object time}) => '更新于 ${time}';

	/// zh: '暂无可用的预设供应商'
	String get llmPickerEmpty => '暂无可用的预设供应商';

	/// zh: '数据来自 models.dev'
	String get llmPickerDataSource => '数据来自 models.dev';

	/// zh: '搜索供应商'
	String get llmPickerSearchHint => '搜索供应商';

	/// zh: '选择模型'
	String get modelProviderPickModel => '选择模型';

	/// zh: '推理'
	String get modelProviderBadgeReasoning => '推理';

	/// zh: '视觉'
	String get modelProviderBadgeVision => '视觉';

	/// zh: '搜索模型'
	String get modelProviderSearchModelHint => '搜索模型';

	/// zh: '无匹配模型'
	String get modelProviderNoModelMatch => '无匹配模型';

	/// zh: '去填写'
	String get modelProviderFillKey => '去填写';

	/// zh: '管理供应商'
	String get modelProviderManage => '管理供应商';

	/// zh: '还没有模型目录'
	String get modelCatalogMissing => '还没有模型目录';

	/// zh: '下载模型目录'
	String get modelCatalogDownload => '下载模型目录';

	/// zh: '目录更新于 {time}'
	String modelCatalogUpdatedAt({required Object time}) => '目录更新于 ${time}';

	/// zh: '目录中已无此模型'
	String get modelNotInCatalog => '目录中已无此模型';

	/// zh: '加载中…'
	String get summaryLoading => '加载中…';

	/// zh: '未配置模型供应商'
	String get summaryNoProvider => '未配置模型供应商';

	/// zh: 'Key 已配置'
	String get summaryKeySet => 'Key 已配置';

	/// zh: 'Key 未配置'
	String get summaryKeyUnset => 'Key 未配置';

	/// zh: 'AI 助手配置'
	String get summaryTitle => 'AI 助手配置';

	/// zh: ' （出错：{error}）'
	String streamError({required Object error}) => '\n（出错：${error}）';

	/// zh: '（请求失败：{error}）'
	String requestFailed({required Object error}) => '（请求失败：${error}）';

	/// zh: '默认'
	String get modelProviderDefault => '默认';

	/// zh: '默认模型'
	String get modelProviderDefaultModel => '默认模型';

	/// zh: '(other) {共 {count} 个模型}'
	String modelListCount({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '共 ${count} 个模型',
	);

	/// zh: '更新列表'
	String get modelListUpdate => '更新列表';

	/// zh: '还没有可选模型'
	String get modelListEmpty => '还没有可选模型';

	/// zh: '已下线'
	String get modelDeprecated => '已下线';

	/// zh: '全屏编辑'
	String get composerFullscreen => '全屏编辑';

	/// zh: '参数'
	String get toolArgs => '参数';

	/// zh: '结果'
	String get toolResult => '结果';

	/// zh: '权限'
	String get permissionTitle => '权限';

	/// zh: '变更前确认'
	String get permissionConfirm => '变更前确认';

	/// zh: '新建、修改、删除前都会先问你'
	String get permissionConfirmDes => '新建、修改、删除前都会先问你';

	/// zh: '自动编辑'
	String get permissionAuto => '自动编辑';

	/// zh: '只在覆盖正文和永久删除前问你'
	String get permissionAutoDes => '只在覆盖正文和永久删除前问你';

	/// zh: '完全访问'
	String get permissionFull => '完全访问';

	/// zh: '所有操作直接执行，不再询问'
	String get permissionFullDes => '所有操作直接执行，不再询问';

	/// zh: '只影响本次对话'
	String get permissionSessionOnly => '只影响本次对话';

	/// zh: '跳过'
	String get approvalSkip => '跳过';

	/// zh: '或者直接回复'
	String get approvalOrReply => '或者直接回复';

	/// zh: '确认新建'
	String get approvalConfirmCreate => '确认新建';

	/// zh: '确认修改'
	String get approvalConfirmUpdate => '确认修改';

	/// zh: '确认修改 {count} 项'
	String approvalConfirmUpdateCount({required Object count}) => '确认修改 ${count} 项';

	/// zh: '覆盖正文'
	String get approvalOverwrite => '覆盖正文';

	/// zh: '移入回收站'
	String get approvalConfirmTrash => '移入回收站';

	/// zh: '删除'
	String get approvalConfirmDelete => _root.common.delete;

	/// zh: '记住'
	String get approvalConfirmRemember => '记住';

	/// zh: '分类'
	String get approvalFieldCategory => _root.common.category;

	/// zh: '正文'
	String get approvalFieldContent => '正文';

	/// zh: '追加'
	String get approvalFieldAppend => '追加';

	/// zh: '前插'
	String get approvalFieldPrepend => '前插';

	/// zh: '名称'
	String get approvalFieldName => _root.common.name;

	/// zh: '未分类'
	String get approvalNoCategory => '未分类';

	/// zh: '(other) {约 {count} 字}'
	String approvalContentNew({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '约 ${count} 字',
	);

	/// zh: '整篇重写，约 {from} 字 → {to} 字'
	String approvalContentRewrite({required Object from, required Object to}) => '整篇重写，约 ${from} 字 → ${to} 字';

	/// zh: '会覆盖现在的正文，没有历史版本可以退回'
	String get approvalOverwriteWarning => '会覆盖现在的正文，没有历史版本可以退回';

	/// zh: '删了就找不回来'
	String get approvalIrreversible => '删了就找不回来';

	/// zh: '(other) {{count} 篇}'
	String approvalDiaryCount({required num count}) => _root.common.entryCount(count: count);

	/// zh: '(other) {{count} 项}'
	String approvalItemCount({required num count}) => _root.common.itemCount(count: count);

	/// zh: '分类改为 {name}'
	String approvalCategoryTo({required Object name}) => '分类改为 ${name}';

	/// zh: '还有 {count} 条'
	String approvalMore({required Object count}) => '还有 ${count} 条';

	/// zh: '等你确认'
	String get toolAwaitingConfirm => '等你确认';

	/// zh: '已跳过'
	String get toolSkipped => '已跳过';

	/// zh: '回复被截断'
	String get truncatedNotice => '回复被截断';

	/// zh: '继续'
	String get continueTurn => '继续';

	/// zh: '工具调用轮数用完了，换个问法或缩小范围再试'
	String get errorMaxTurns => '工具调用轮数用完了，换个问法或缩小范围再试';

	/// zh: '模型调用了一个不存在的工具'
	String get errorUnknownTool => '模型调用了一个不存在的工具';

	/// zh: '已停止'
	String get errorCancelled => '已停止';

	/// zh: '已完成'
	String get toolDone => '已完成';

	/// zh: '未成功'
	String get toolFailed => '未成功';

	/// zh: '无结果'
	String get toolNoMatch => '无结果';

	/// zh: '(other) {{count} 篇}'
	String toolMatched({required num count}) => _root.common.entryCount(count: count);

	/// zh: '{count} 篇全文'
	String toolRead({required Object count}) => '${count} 篇全文';

	/// zh: '(other) {{count} 项}'
	String toolListed({required num count}) => _root.common.itemCount(count: count);

	/// zh: '已更新'
	String get toolUpdated => '已更新';

	/// zh: '已移入回收站'
	String get toolTrashed => '已移入回收站';

	/// zh: '{count} 篇已移入回收站'
	String toolTrashedCount({required Object count}) => '${count} 篇已移入回收站';

	/// zh: '(other) {{count} 篇}'
	String toolBatchDiaries({required num count}) => _root.common.entryCount(count: count);

	/// zh: '(other) {{count} 项}'
	String toolBatchItems({required num count}) => _root.common.itemCount(count: count);

	/// zh: '已删除'
	String get toolDeleted => _root.common.deleted;

	/// zh: '日记链接'
	String get toolLinksTitle => '日记链接';

	/// zh: '查看日记链接和反向链接'
	String get toolLinksDes => '查看日记链接和反向链接';

	/// zh: '标签'
	String get toolTagsTitle => '标签';

	/// zh: '查看标签和日记数量'
	String get toolTagsDes => '查看标签和日记数量';

	/// zh: '{succeeded} 项成功 · {failed} 项失败'
	String toolBatchOutcome({required Object succeeded, required Object failed}) => '${succeeded} 项成功 · ${failed} 项失败';

	/// zh: '心情'
	String get approvalFieldMood => '心情';

	/// zh: '标签'
	String get approvalFieldTags => '标签';

	/// zh: '日期和时间'
	String get approvalFieldTime => '日期和时间';

	/// zh: '颜色'
	String get approvalFieldColor => '颜色';

	/// zh: '已清空'
	String get approvalCleared => '已清空';

	/// zh: '内置工具'
	String get builtInTools => '内置工具';

	/// zh: '{count} 项'
	String availableToolsCount({required Object count}) => '${count} 项';

	/// zh: '默认供应商'
	String get defaultProvider => '默认供应商';

	/// zh: '供应商'
	String get providers => '供应商';

	/// zh: '已配置 {count} 个'
	String providerCount({required Object count}) => '已配置 ${count} 个';

	/// zh: '搜索记忆（共 {count} 条）'
	String searchMemoryCount({required Object count}) => '搜索记忆（共 ${count} 条）';

	/// zh: 'API Key 仅保存在本机钥匙串，不参与同步与导出。'
	String get providerKeysHint => 'API Key 仅保存在本机钥匙串，不参与同步与导出。';

	/// zh: '设为默认'
	String get makeDefault => '设为默认';

	/// zh: '预设目录'
	String get presetCatalog => '预设目录';

	/// zh: '说明内容仅保存在本机，发起新对话时作为系统提示发送给当前选用的模型供应商。'
	String get notesPrivacy => '说明内容仅保存在本机，发起新对话时作为系统提示发送给当前选用的模型供应商。';

	/// zh: '已修改 · 按 {key} 保存'
	String saveChangesKey({required Object key}) => '已修改 · 按 ${key} 保存';

	/// zh: '共 {count} 个可用模型'
	String availableModelsCount({required Object count}) => '共 ${count} 个可用模型';

	/// zh: '添加模型'
	String get customModelAdd => '添加模型';

	/// zh: '编辑模型'
	String get customModelEdit => '编辑模型';

	/// zh: '模型 ID'
	String get customModelId => '模型 ID';

	/// zh: '显示名称'
	String get customModelDisplayName => '显示名称';

	/// zh: '选填'
	String get customModelDisplayNameHint => '选填';

	/// zh: '上下文窗口'
	String get customModelContextLimit => '上下文窗口';

	/// zh: '最大输出'
	String get customModelOutputLimit => '最大输出';

	/// zh: '请输入正整数'
	String get customModelLimitInvalid => '请输入正整数';

	/// zh: '不能超过上下文窗口'
	String get customModelOutputExceedsContext => '不能超过上下文窗口';

	/// zh: '上下文窗口'
	String get contextWindowTitle => '上下文窗口';

	/// zh: '压缩'
	String get contextCompact => '压缩';

	/// zh: '恢复'
	String get contextRestore => '恢复';

	/// zh: '已用 {percent}%'
	String contextUsedPercent({required Object percent}) => '已用 ${percent}%';

	/// zh: '{used} / {limit} token'
	String contextUsedTokens({required Object used, required Object limit}) => '${used} / ${limit} token';

	/// zh: '指令和工具'
	String get contextSystemTools => '指令和工具';

	/// zh: '对话'
	String get contextConversation => '对话';

	/// zh: '可用'
	String get contextAvailable => '可用';

	/// zh: '添加上下文'
	String get addContextTitle => '添加上下文';

	/// zh: '文件'
	String get addContextFile => _root.common.file;

	/// zh: '图片'
	String get addContextImage => _root.common.image;

	/// zh: '文件过大（上限 512 KB）'
	String get fileTooLarge => '文件过大（上限 512 KB）';

	/// zh: '不支持的文件（仅支持纯文本）'
	String get fileUnsupportedText => '不支持的文件（仅支持纯文本）';

	/// zh: '(other) {最多只能附加 {max} 个文件}'
	String fileLimitReached({required num max}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(max,
		other: '最多只能附加 ${max} 个文件',
	);
}

// Path: common
class Translations$common$zh {
	Translations$common$zh.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// zh: '确定'
	String get ok => '确定';

	/// zh: '没有可以打开它的应用'
	String get openFailed => '没有可以打开它的应用';

	/// zh: '晴'
	String get weatherSunny => '晴';

	/// zh: '多云'
	String get weatherCloudy => '多云';

	/// zh: '阴'
	String get weatherOvercast => '阴';

	/// zh: '阵雨'
	String get weatherShowerRain => '阵雨';

	/// zh: '小雨'
	String get weatherLightRain => '小雨';

	/// zh: '中雨'
	String get weatherModerateRain => '中雨';

	/// zh: '大雨'
	String get weatherHeavyRain => '大雨';

	/// zh: '暴雨'
	String get weatherStorm => '暴雨';

	/// zh: '雷阵雨'
	String get weatherThundershower => '雷阵雨';

	/// zh: '小雪'
	String get weatherLightSnow => '小雪';

	/// zh: '大雪'
	String get weatherHeavySnow => '大雪';

	/// zh: '雨夹雪'
	String get weatherSleet => '雨夹雪';

	/// zh: '雾'
	String get weatherFoggy => '雾';

	/// zh: '霾'
	String get weatherHaze => '霾';

	/// zh: '热'
	String get weatherHot => '热';

	/// zh: '冷'
	String get weatherCold => '冷';

	/// zh: '取消'
	String get cancel => '取消';

	/// zh: '撤销'
	String get undo => '撤销';

	/// zh: '更多'
	String get more => '更多';

	/// zh: '自定义'
	String get custom => '自定义';

	/// zh: '保存'
	String get save => '保存';

	/// zh: '媒体'
	String get media => '媒体';

	/// zh: '音频'
	String get audio => '音频';

	/// zh: '视频'
	String get video => '视频';

	/// zh: '分类'
	String get category => '分类';

	/// zh: '名称'
	String get name => '名称';

	/// zh: '删除'
	String get delete => '删除';

	/// zh: '加载失败'
	String get loadFailed => '加载失败';

	/// zh: '无标题'
	String get untitled => '无标题';

	/// zh: '重试'
	String get retry => '重试';

	/// zh: '(other) {{count} 个分类}'
	String categoryCount({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '${count} 个分类',
	);

	/// zh: '文件名'
	String get fileName => '文件名';

	/// zh: '关闭'
	String get close => '关闭';

	/// zh: 'Moodiary'
	String get appName => 'Moodiary';

	/// zh: '已配置'
	String get configured => '已配置';

	/// zh: '未配置'
	String get notConfigured => '未配置';

	/// zh: '已复制到剪贴板'
	String get copied => '已复制到剪贴板';

	/// zh: '学习'
	String get legacySceneStudy => '学习';

	/// zh: '工作'
	String get legacySceneWork => '工作';

	/// zh: '旅行'
	String get legacySceneTravel => '旅行';

	/// zh: '运动'
	String get legacySceneSports => '运动';

	/// zh: '好吃'
	String get legacySceneFood => '好吃';

	/// zh: '摸鱼'
	String get legacySceneSlacking => '摸鱼';

	/// zh: '糟糕'
	String get moodAwful => '糟糕';

	/// zh: '不好'
	String get moodBad => '不好';

	/// zh: '一般'
	String get moodOkay => '一般';

	/// zh: '不错'
	String get moodGood => '不错';

	/// zh: '很棒'
	String get moodGreat => '很棒';

	/// zh: '未记录'
	String get moodUnset => '未记录';

	/// zh: '详情'
	String get details => '详情';

	/// zh: '详情栏'
	String get detailsPane => '详情栏';

	/// zh: '日期'
	String get date => '日期';

	/// zh: '全选'
	String get selectAll => '全选';

	/// zh: '完成'
	String get done => '完成';

	/// zh: '清除'
	String get clear => '清除';

	/// zh: '重置'
	String get reset => '重置';

	/// zh: '+{count} 个文件'
	String dropMore({required Object count}) => '+${count} 个文件';

	/// zh: '已保存'
	String get saved => '已保存';

	/// zh: '已删除'
	String get deleted => '已删除';

	/// zh: '复制'
	String get copy => '复制';

	/// zh: '编辑'
	String get edit => '编辑';

	/// zh: '重命名'
	String get rename => '重命名';

	/// zh: '今天'
	String get today => '今天';

	/// zh: '其他'
	String get other => '其他';

	/// zh: '图片'
	String get image => '图片';

	/// zh: '文件'
	String get file => '文件';

	/// zh: '、'
	String get listSep => '、';

	/// zh: '(other) {{count} 篇}'
	String entryCount({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '${count} 篇',
	);

	/// zh: '(other) {{count} 项}'
	String itemCount({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '${count} 项',
	);
}

// Path: desktop
class Translations$desktop$zh {
	Translations$desktop$zh.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// zh: '快捷键一览'
	String get shortcuts => '快捷键一览';

	/// zh: '打开快捷键一览'
	String get openShortcuts => '打开快捷键一览';

	/// zh: '撤销刚删除的日记'
	String get undoRecycle => '撤销刚删除的日记';

	/// zh: '通用与窗口'
	String get generalWindow => '通用与窗口';

	/// zh: '导航与布局'
	String get navigationLayout => '导航与布局';

	/// zh: '日记与列表'
	String get diaryList => '日记与列表';

	/// zh: '编辑与格式'
	String get editingFormat => '编辑与格式';

	/// zh: '切换上一篇 / 下一篇'
	String get previousNext => '切换上一篇 / 下一篇';

	/// zh: '立即锁定'
	String get lockNow => '立即锁定';

	/// zh: '关闭窗口'
	String get closeWindow => '关闭窗口';

	/// zh: '页内查找'
	String get findPage => '页内查找';

	/// zh: '查找与替换'
	String get findReplace => '查找与替换';

	/// zh: '粘贴为纯文本'
	String get pastePlain => '粘贴为纯文本';

	/// zh: '搜索日记'
	String get searchDiaries => '搜索日记';

	/// zh: '显示'
	String get viewMenu => '显示';

	/// zh: '导出当前日记…'
	String get exportCurrent => '导出当前日记…';

	/// zh: '插入图片…'
	String get insertImage => '插入图片…';

	/// zh: '录制语音…'
	String get recordAudio => '录制语音…';

	/// zh: '插入双链…'
	String get insertLink => '插入双链…';

	/// zh: '添加标签…'
	String get addTag => '添加标签…';

	/// zh: '复制日记文本'
	String get copyDiaryText => '复制日记文本';

	/// zh: '设置心情与天气'
	String get moodWeather => '设置心情与天气';

	/// zh: '使用文档'
	String get documentation => '使用文档';

	/// zh: '在访达中显示数据目录'
	String get showDataFinder => '在访达中显示数据目录';

	/// zh: '在文件资源管理器中显示数据目录'
	String get showDataExplorer => '在文件资源管理器中显示数据目录';

	/// zh: '源码仓库'
	String get repository => '源码仓库';

	/// zh: '反馈问题…'
	String get feedback => '反馈问题…';

	/// zh: '仍然退出'
	String get quitAnyway => '仍然退出';

	/// zh: '部分日记修改未能保存。现在退出将丢失这些修改。'
	String get unsavedEdits => '部分日记修改未能保存。现在退出将丢失这些修改。';

	/// zh: '整理'
	String get organize => '整理';

	/// zh: '切换侧边栏'
	String get sidebar => '切换侧边栏';

	/// zh: '切换列表栏'
	String get toggleList => '切换列表栏';

	/// zh: '切换详情栏'
	String get toggleMetadata => '切换详情栏';

	/// zh: '窗口'
	String get window => '窗口';

	/// zh: '关闭主窗口时'
	String get closeBehaviorTitle => '关闭主窗口时';

	/// zh: '退出应用'
	String get closeBehaviorQuit => '退出应用';

	/// zh: '最小化到系统托盘'
	String get closeBehaviorTray => '最小化到系统托盘';

	/// zh: '显示主窗口'
	String get trayShowWindow => '显示主窗口';

	/// zh: '退出 Moodiary'
	String get trayQuit => '退出 Moodiary';

	/// zh: '菜单'
	String get appMenuTooltip => '菜单';

	/// zh: '切换全屏'
	String get toggleFullScreen => '切换全屏';

	/// zh: '帮助'
	String get help => '帮助';

	/// zh: '剪切'
	String get cut => '剪切';

	/// zh: '粘贴'
	String get paste => '粘贴';

	/// zh: '设置…'
	String get settingsMenu => '设置…';

	/// zh: '正在保存修改…'
	String get savingChanges => '正在保存修改…';

	/// zh: '仍有任务正在进行'
	String get exitTasks => '仍有任务正在进行';

	/// zh: '现在退出可能丢失未保存的修改，或中断正在进行的同步与传输。'
	String get exitMessage => '现在退出可能丢失未保存的修改，或中断正在进行的同步与传输。';

	/// zh: '正在处理数据'
	String get exitBlocked => '正在处理数据';

	/// zh: '现在中断可能损坏数据，请等处理完成后再退出。'
	String get exitBlockedMessage => '现在中断可能损坏数据，请等处理完成后再退出。';

	/// zh: '留在本页'
	String get stay => '留在本页';

	/// zh: '未保存的编辑'
	String get pendingChanges => '未保存的编辑';

	/// zh: '正在同步到云端'
	String get exitSync => '正在同步到云端';

	/// zh: '现在退出会停止本次同步，未完成的内容将在下次打开时继续。'
	String get exitSyncMessage => '现在退出会停止本次同步，未完成的内容将在下次打开时继续。';

	/// zh: '等待完成'
	String get wait => '等待完成';

	/// zh: '停止并退出'
	String get stopQuit => '停止并退出';

	/// zh: '正在导出备份'
	String get exitExport => '正在导出备份';

	/// zh: '正在导出文件'
	String get exportRunning => '正在导出文件';

	/// zh: '现在退出将取消导出，文件不会保存。'
	String get exitExportMessage => '现在退出将取消导出，文件不会保存。';

	/// zh: '继续导出'
	String get continueExport => '继续导出';

	/// zh: '取消并退出'
	String get cancelQuit => '取消并退出';

	/// zh: '正在恢复备份'
	String get exitRestore => '正在恢复备份';

	/// zh: '现在退出将中断恢复，部分数据可能尚未导入。'
	String get exitRestoreMessage => '现在退出将中断恢复，部分数据可能尚未导入。';

	/// zh: '正在进行局域网传输'
	String get exitLan => '正在进行局域网传输';

	/// zh: '现在退出将中断连接，需要重新传输。'
	String get exitLanMessage => '现在退出将中断连接，需要重新传输。';

	/// zh: '中断并退出'
	String get interruptQuit => '中断并退出';

	/// zh: '文件'
	String get fileMenu => _root.common.file;

	/// zh: '编辑'
	String get editMenu => _root.common.edit;
}

// Path: diary
class Translations$diary$zh {
	Translations$diary$zh.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// zh: '全部日记'
	String get graphGlobal => '全部日记';

	/// zh: '当前日记'
	String get graphEgo => '当前日记';

	/// zh: '节点预览'
	String get graphPreview => '节点预览';

	/// zh: '返回日记'
	String get graphBack => '返回日记';

	/// zh: '全景'
	String get graphFit => '全景';

	/// zh: '这里一片荒芜'
	String get tabViewEmpty => '这里一片荒芜';

	/// zh: '视图模式'
	String get pageViewModeButton => '视图模式';

	/// zh: '无分类'
	String get categoryNoCategory => '无分类';

	/// zh: '全部分类'
	String get allCategories => '全部分类';

	/// zh: '全部标签'
	String get allTags => '全部标签';

	/// zh: '全部'
	String get categoryAll => '全部';

	/// zh: '颜色'
	String get categoryColorLabel => '颜色';

	/// zh: '搜索'
	String get search => '搜索';

	/// zh: '(other) {共有 {count} 篇}'
	String searchResult({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '共有 ${count} 篇',
	);

	/// zh: '耗时 {ms}ms'
	String searchTime({required Object ms}) => '耗时 ${ms}ms';

	/// zh: '全部时间'
	String get rangeAll => '全部时间';

	/// zh: '近 30 天'
	String get rangeLast30 => '近 30 天';

	/// zh: '今年'
	String get rangeThisYear => '今年';

	/// zh: '语义搜索'
	String get semanticSearch => '语义搜索';

	/// zh: '需要下载模型'
	String get semanticNeedsModel => '需要下载模型';

	/// zh: '显示语义结果'
	String get showSemantic => '显示语义结果';

	/// zh: '在关键词结果下方列出意思相近的日记'
	String get showSemanticHint => '在关键词结果下方列出意思相近的日记';

	/// zh: '关键词匹配'
	String get keywordMatches => '关键词匹配';

	/// zh: '语义相关'
	String get semanticMatches => '语义相关';

	/// zh: '正在建立索引 {percent}%'
	String indexing({required Object percent}) => '正在建立索引 ${percent}%';

	/// zh: '等待下载'
	String get modelWaiting => '等待下载';

	/// zh: '正在下载'
	String get modelDownloading => '正在下载';

	/// zh: '已暂停'
	String get modelPaused => '已暂停';

	/// zh: '正在校验'
	String get modelVerifying => '正在校验';

	/// zh: '正在删除'
	String get modelDeleting => '正在删除';

	/// zh: '网络中断'
	String get modelNetwork => '网络中断';

	/// zh: '文件损坏，请重新下载'
	String get modelDamaged => '文件损坏，请重新下载';

	/// zh: '磁盘空间不足，还需 {size}'
	String modelDisk({required Object size}) => '磁盘空间不足，还需 ${size}';

	/// zh: '无法读写文件'
	String get modelFileError => '无法读写文件';

	/// zh: '暂停'
	String get modelPause => '暂停';

	/// zh: '继续下载'
	String get modelResume => '继续下载';

	/// zh: '下载'
	String get modelDownload => '下载';

	/// zh: '{speed} MB/秒'
	String modelSpeed({required Object speed}) => '${speed} MB/秒';

	/// zh: '相关度'
	String get searchSortRelevance => '相关度';

	/// zh: '最新'
	String get searchSortNewest => '最新';

	/// zh: '最早'
	String get searchSortOldest => '最早';

	/// zh: '没有匹配的日记'
	String get searchNoResult => '没有匹配的日记';

	/// zh: '搜索历史'
	String get searchHistory => '搜索历史';

	/// zh: '清空'
	String get searchHistoryClear => '清空';

	/// zh: '暂无搜索历史'
	String get searchHistoryEmpty => '暂无搜索历史';

	/// zh: '视图'
	String get viewModeTitle => '视图';

	/// zh: '时间线'
	String get viewModeTimeline => '时间线';

	/// zh: '信息流'
	String get viewModeFeed => '信息流';

	/// zh: '日记不存在或已删除'
	String get linkNotFound => '日记不存在或已删除';

	/// zh: '知识图谱'
	String get knowledgeGraph => '知识图谱';

	/// zh: '(other) {{nodes} 篇}'
	String graphNodesCount({required num nodes}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(nodes,
		other: '${nodes} 篇',
	);

	/// zh: '(other) {{edges} 条链接}'
	String graphEdgesCount({required num edges}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(edges,
		other: '${edges} 条链接',
	);

	/// zh: '(other) {{nodes} 篇} · (other) {{edges} 条链接}'
	String graphCount({required num nodes, required num edges}) => '${_root.diary.graphNodesCount(nodes: nodes)} · ${_root.diary.graphEdgesCount(edges: edges)}';

	/// zh: '近一年'
	String get graphTimeLast365 => '近一年';

	/// zh: '打开日记'
	String get graphOpenDiary => '打开日记';

	/// zh: '布局风格'
	String get graphStyle => '布局风格';

	/// zh: '稀疏'
	String get graphStyleSparse => '稀疏';

	/// zh: '标准'
	String get graphStyleNormal => '标准';

	/// zh: '稠密'
	String get graphStyleDense => '稠密';

	/// zh: '视图'
	String get graphView => '视图';

	/// zh: '着色'
	String get graphColorBy => '着色';

	/// zh: '时间'
	String get time => '时间';

	/// zh: '素色'
	String get graphColorByPlain => '素色';

	/// zh: '显示日记摘要'
	String get graphShowLabels => '显示日记摘要';

	/// zh: '回到全景'
	String get graphResetCamera => '回到全景';

	/// zh: '还没有双链'
	String get graphEmptyTitle => '还没有双链';

	/// zh: '在日记里输入 [[ 引用另一篇日记，它们就会出现在这里'
	String get graphEmptyDesc => '在日记里输入 [[ 引用另一篇日记，它们就会出现在这里';

	/// zh: '写一篇日记'
	String get graphEmptyAction => '写一篇日记';

	/// zh: '当前筛选下没有链接'
	String get graphFilterEmpty => '当前筛选下没有链接';

	/// zh: '清除筛选'
	String get graphClearFilter => '清除筛选';

	/// zh: '出链'
	String get graphOutgoing => '出链';

	/// zh: '入链'
	String get graphIncoming => '入链';

	/// zh: '{count} 条出链'
	String graphOutgoingCount({required Object count}) => '${count} 条出链';

	/// zh: '{count} 条入链'
	String graphIncomingCount({required Object count}) => '${count} 条入链';

	/// zh: '以此为中心'
	String get graphSetAsCenter => '以此为中心';

	/// zh: '回到中心'
	String get graphBackToCenter => '回到中心';

	/// zh: '链接'
	String get graphLinks => '链接';

	/// zh: '这篇日记还没有关联'
	String get graphNoLocalLinks => '这篇日记还没有关联';

	/// zh: '搜索分类'
	String get categorySearchHint => '搜索分类';

	/// zh: '搜索分类和标签'
	String get drawerSearchHint => '搜索分类和标签';

	/// zh: '没有匹配的分类或标签'
	String get drawerNoMatch => '没有匹配的分类或标签';

	/// zh: '还没有分类，点右侧图标新建'
	String get drawerNoCategories => '还没有分类，点右侧图标新建';

	/// zh: '还没有标签，点右侧图标新建'
	String get drawerNoTags => '还没有标签，点右侧图标新建';

	/// zh: '全部日记'
	String get categoryAllDiary => '全部日记';

	/// zh: '标签'
	String get tags => '标签';

	/// zh: '标签管理'
	String get tagManagerTitle => '标签管理';

	/// zh: '搜索标签'
	String get tagSearchHint => '搜索标签';

	/// zh: '还没有标签'
	String get tagEmpty => '还没有标签';

	/// zh: '在上面输入名称即可新建，之后会出现在这里方便复用'
	String get tagEmptyBody => '在上面输入名称即可新建，之后会出现在这里方便复用';

	/// zh: '移除 {name}'
	String tagRemove({required Object name}) => '移除 ${name}';

	/// zh: '全部 {count} 个'
	String tagShowAll({required Object count}) => '全部 ${count} 个';

	/// zh: '新建标签'
	String get tagNew => '新建标签';

	/// zh: '没有匹配的标签'
	String get tagNoMatch => '没有匹配的标签';

	/// zh: '(other) {{count} 篇 · 最近 {date}}'
	String tagUsage({required num count, required Object date}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '${count} 篇 · 最近 ${date}',
	);

	/// zh: '标签已存在'
	String get tagExists => '标签已存在';

	/// zh: '合并标签'
	String get tagMergeTitle => '合并标签';

	/// zh: '(other) {#{target} 已存在。确认后「{source}」的 {count} 篇日记会合并到 #{target}。}'
	String tagMergeMessage({required num count, required Object target, required Object source}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '#${target} 已存在。确认后「${source}」的 ${count} 篇日记会合并到 #${target}。',
	);

	/// zh: '删除标签？'
	String get tagDeleteTitle => '删除标签？';

	/// zh: '(other) {{count} 篇日记将不再显示 #{name}，回收站里的日记也一样。}'
	String tagDeleteMessage({required num count, required Object name}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '${count} 篇日记将不再显示 #${name}，回收站里的日记也一样。',
	);

	/// zh: '删除后无法恢复此标签。'
	String get tagDeleteUnused => '删除后无法恢复此标签。';

	/// zh: '标签名称'
	String get tagNameHint => '标签名称';

	/// zh: '标签名称不能为空'
	String get tagNameEmpty => '标签名称不能为空';

	/// zh: '没有匹配的分类'
	String get categoryNoMatch => '没有匹配的分类';

	/// zh: '正在同步分类…'
	String get categorySyncingPlaceholder => '正在同步分类…';

	/// zh: '管理分类'
	String get categoryManageEntry => '管理分类';

	/// zh: '管理标签'
	String get tagManageEntry => '管理标签';

	/// zh: '更多 {count}'
	String drawerMoreTags({required Object count}) => '更多 ${count}';

	/// zh: '排序'
	String get sortTitle => '排序';

	/// zh: '最新在前'
	String get sortNewestFirst => '最新在前';

	/// zh: '最早在前'
	String get sortOldestFirst => '最早在前';

	/// zh: '最近修改在前'
	String get sortModifiedFirst => '最近修改在前';

	/// zh: '(other) {{count} 篇}'
	String timelineMonthCount({required num count}) => _root.common.entryCount(count: count);

	/// zh: '近 7 天'
	String get rangeLast7 => '近 7 天';

	/// zh: '分类管理'
	String get categoryManagerTitle => '分类管理';

	/// zh: '已创建「{name}」'
	String categoryCreated({required Object name}) => '已创建「${name}」';

	/// zh: '创建失败'
	String get categoryCreateFailed => '创建失败';

	/// zh: '已重命名为「{name}」'
	String categoryRenamed({required Object name}) => '已重命名为「${name}」';

	/// zh: '重命名失败'
	String get categoryRenameFailed => '重命名失败';

	/// zh: '删除分类？'
	String get categoryDeleteTitle => '删除分类？';

	/// zh: '(other) {「{name}」下的 {count} 篇日记将变为未分类。}'
	String categoryDeleteMessage({required num count, required Object name}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '「${name}」下的 ${count} 篇日记将变为未分类。',
	);

	/// zh: '已删除'
	String get categoryDeleted => _root.common.deleted;

	/// zh: '暂无分类'
	String get categoryEmpty => '暂无分类';

	/// zh: '新建分类'
	String get categoryNew => '新建分类';

	/// zh: '(other) {{count} 篇日记}'
	String categoryDiaryCount({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '${count} 篇日记',
	);

	/// zh: '暂无日记'
	String get categoryNoDiary => '暂无日记';

	/// zh: '重命名'
	String get rename => _root.common.rename;

	/// zh: '分类名称'
	String get categoryNameHint => '分类名称';

	/// zh: '分类名称不能为空'
	String get categoryNameEmpty => '分类名称不能为空';

	/// zh: '回收站'
	String get recycleTitle => '回收站';

	/// zh: '清空回收站'
	String get recycleClear => '清空回收站';

	/// zh: '已恢复'
	String get recycleRestored => '已恢复';

	/// zh: '已恢复 {restored} 篇，{failed} 篇恢复失败'
	String recycleRestorePartial({required Object restored, required Object failed}) => '已恢复 ${restored} 篇，${failed} 篇恢复失败';

	/// zh: '恢复失败'
	String get recycleRestoreFailed => '恢复失败';

	/// zh: '彻底删除？'
	String get recyclePurgeTitle => '彻底删除？';

	/// zh: '此操作不可恢复，日记将永久消失。'
	String get recyclePurgeMessage => '此操作不可恢复，日记将永久消失。';

	/// zh: '彻底删除'
	String get recyclePurgeConfirm => '彻底删除';

	/// zh: '已永久删除'
	String get recyclePurged => '已永久删除';

	/// zh: '删除失败'
	String get recyclePurgeFailed => '删除失败';

	/// zh: '清空回收站？'
	String get recycleClearTitle => '清空回收站？';

	/// zh: '(other) {将永久删除 {count} 条日记。此操作不可恢复。}'
	String recycleClearMessage({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '将永久删除 ${count} 条日记。此操作不可恢复。',
	);

	/// zh: '清空'
	String get recycleClearConfirm => '清空';

	/// zh: '(other) {已清空 {count} 条}'
	String recycleCleared({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '已清空 ${count} 条',
	);

	/// zh: '回收站为空'
	String get recycleEmpty => '回收站为空';

	/// zh: '恢复'
	String get recycleRestore => '恢复';

	/// zh: '日记管理'
	String get managerTitle => '日记管理';

	/// zh: '已选 {count}'
	String managerSelected({required Object count}) => '已选 ${count}';

	/// zh: '批量移入回收站'
	String get managerBatchRecycle => '批量移入回收站';

	/// zh: '当前筛选下没有日记'
	String get managerEmpty => '当前筛选下没有日记';

	/// zh: '已移入回收站'
	String get movedToRecycle => '已移入回收站';

	/// zh: '已移入回收站 {done} / {total}'
	String managerRecycled({required Object done, required Object total}) => '已移入回收站 ${done} / ${total}';

	/// zh: '全部'
	String get managerAll => '全部';

	/// zh: '足迹'
	String get mapTitle => '足迹';

	/// zh: '地点'
	String get mapPlaces => '地点';

	/// zh: '暂无足迹'
	String get mapEmpty => '暂无足迹';

	/// zh: '全屏'
	String get mapExpand => '全屏';

	/// zh: '显示全部'
	String get mapFitAll => '显示全部';

	/// zh: '地图源'
	String get mapSource => '地图源';

	/// zh: '选择地图源'
	String get mapChooseSource => '选择地图源';

	/// zh: '天地图'
	String get mapSourceTianditu => '天地图';

	/// zh: '天地图 Key'
	String get mapTiandituKey => '天地图 Key';

	/// zh: '天地图需要 Key'
	String get mapTiandituNoKey => '天地图需要 Key';

	/// zh: '地图加载失败'
	String get mapLoadFailed => '地图加载失败';

	/// zh: '获取天气失败，请稍后重试'
	String get weatherFailed => '获取天气失败，请稍后重试';

	/// zh: '已获取天气：{weather}'
	String weatherFetched({required Object weather}) => '已获取天气：${weather}';

	/// zh: '自动获取'
	String get weatherAuto => '自动获取';

	/// zh: '清除天气'
	String get weatherClear => '清除天气';

	/// zh: '获取位置失败，请稍后重试'
	String get positionFailed => '获取位置失败，请稍后重试';

	/// zh: '尚未配置和风天气，请前往设置 - 第三方服务填写'
	String get qweatherNotConfigured => '尚未配置和风天气，请前往设置 - 第三方服务填写';

	/// zh: '未授予定位权限，无法获取位置'
	String get positionPermissionDenied => '未授予定位权限，无法获取位置';

	/// zh: '定位权限已被拒绝，请前往系统设置开启'
	String get positionPermissionForever => '定位权限已被拒绝，请前往系统设置开启';

	/// zh: '系统定位服务未开启'
	String get positionServiceOff => '系统定位服务未开启';

	/// zh: '正在定位'
	String get positionLocating => '正在定位';

	/// zh: '自动获取'
	String get positionAuto => '自动获取';

	/// zh: '新建常用地点'
	String get positionNewPlace => '新建常用地点';

	/// zh: '管理常用地点'
	String get positionManagePlaces => '管理常用地点';

	/// zh: '清除位置'
	String get positionClear => '清除位置';

	/// zh: '常用地点'
	String get placeManagerTitle => '常用地点';

	/// zh: '搜索地点'
	String get placeSearchHint => '搜索地点';

	/// zh: '没有匹配的地点'
	String get placeNoMatch => '没有匹配的地点';

	/// zh: '还没有常用地点'
	String get placeEmpty => '还没有常用地点';

	/// zh: '新建地点'
	String get placeNew => '新建地点';

	/// zh: '新建常用地点'
	String get placeCreateTitle => '新建常用地点';

	/// zh: '编辑常用地点'
	String get placeEditTitle => '编辑常用地点';

	/// zh: '名称'
	String get placeNameLabel => _root.common.name;

	/// zh: '名称不能为空'
	String get placeNameEmpty => '名称不能为空';

	/// zh: '更新为当前位置'
	String get placeRelocate => '更新为当前位置';

	/// zh: '图标'
	String get placeIconLabel => '图标';

	/// zh: '{meters} m'
	String placeDistanceMeters({required Object meters}) => '${meters} m';

	/// zh: '{km} km'
	String placeDistanceKilometers({required Object km}) => '${km} km';

	/// zh: '(other) {{count} 篇日记}'
	String placeDiaryCount({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '${count} 篇日记',
	);

	/// zh: '暂无日记'
	String get placeNoDiary => '暂无日记';

	/// zh: '删除「{name}」？'
	String placeDeleteTitle({required Object name}) => '删除「${name}」？';

	/// zh: '仍有日记（含回收站）使用「{name}」时不可删除，日记本身不受影响。'
	String placeDeleteMessage({required Object name}) => '仍有日记（含回收站）使用「${name}」时不可删除，日记本身不受影响。';

	/// zh: '仍有日记（含回收站），无法删除'
	String get placeDeleteBlocked => '仍有日记（含回收站），无法删除';

	/// zh: '已添加「{name}」'
	String placeCreated({required Object name}) => '已添加「${name}」';

	/// zh: '已保存'
	String get placeSaved => _root.common.saved;

	/// zh: '已删除'
	String get placeDeleted => _root.common.deleted;

	/// zh: '保存失败'
	String get placeSaveFailed => '保存失败';

	/// zh: '距此 {distance}'
	String placeDistanceAway({required Object distance}) => '距此 ${distance}';

	/// zh: '合并'
	String get placeMerge => '合并';

	/// zh: '(other) {已选 {count} 个地点}'
	String placeSelectedTitle({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '已选 ${count} 个地点',
	);

	/// zh: '合并地点'
	String get placeMergeSheetTitle => '合并地点';

	/// zh: '保留一个，其余 {count} 个并入它'
	String placeMergeSheetSubtitle({required Object count}) => '保留一个，其余 ${count} 个并入它';

	/// zh: '保留哪一个'
	String get placeMergeKeepLabel => '保留哪一个';

	/// zh: '合并后的名称'
	String get placeMergeNameLabel => '合并后的名称';

	/// zh: '确认合并地点？'
	String get placeMergeConfirmTitle => '确认合并地点？';

	/// zh: '(other) {{count} 个地点}'
	String placeMergePlacesCount({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '${count} 个地点',
	);

	/// zh: '(other) {{diaries} 篇日记}'
	String placeMergeDiariesCount({required num diaries}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(diaries,
		other: '${diaries} 篇日记',
	);

	/// zh: '「{name}」将合并 (other) {{count} 个地点}，(other) {{diaries} 篇日记}随之指向它，原地点会被删除。'
	String placeMergeConfirmMessage({required Object name, required num count, required num diaries}) => '「${name}」将合并 ${_root.diary.placeMergePlacesCount(count: count)}，${_root.diary.placeMergeDiariesCount(diaries: diaries)}随之指向它，原地点会被删除。';

	/// zh: '已合并为「{name}」'
	String placeMerged({required Object name}) => '已合并为「${name}」';

	/// zh: '撤销'
	String get placeUndo => _root.common.undo;

	/// zh: '已撤销合并'
	String get placeUndone => '已撤销合并';

	/// zh: '撤销失败'
	String get placeUndoFailed => '撤销失败';

	/// zh: '主页'
	String get home => '主页';

	/// zh: '后退'
	String get goBack => '后退';

	/// zh: '前进'
	String get goForward => '前进';

	/// zh: '编辑'
	String get edit => _root.common.edit;

	/// zh: '分享'
	String get share => '分享';

	/// zh: '问问助手'
	String get askAssistant => '问问助手';

	/// zh: '已在回收站'
	String get citationRecycled => '已在回收站';

	/// zh: '目录'
	String get outline => '目录';

	/// zh: '(other) {{count} 字}'
	String wordCount({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '${count} 字',
	);

	/// zh: '保存中'
	String get saving => '保存中';

	/// zh: '已保存'
	String get saved => _root.common.saved;

	/// zh: '未保存'
	String get unsaved => '未保存';

	/// zh: '保存失败'
	String get saveFailed => '保存失败';

	/// zh: '升级后需重建索引，旧日记正文才能被搜索到'
	String get searchReindexHint => '升级后需重建索引，旧日记正文才能被搜索到';

	/// zh: '重建'
	String get searchReindex => '重建';

	/// zh: '自动保存'
	String get autoSaved => '自动保存';

	/// zh: '回到今天'
	String get calendarBackToToday => '回到今天';

	/// zh: '这天没有写'
	String get calendarEmptyDay => '这天没有写';

	/// zh: '年视图'
	String get calendarYearView => '年视图';

	/// zh: '月视图'
	String get calendarMonthView => '月视图';

	/// zh: '日记'
	String get diaries => '日记';

	/// zh: '移动分类…'
	String get moveBatch => '移动分类…';

	/// zh: '批量标签…'
	String get batchTags => '批量标签…';

	/// zh: '导出 {count} 篇…'
	String exportBatch({required Object count}) => '导出 ${count} 篇…';

	/// zh: '在日记中查看'
	String get showInDiaries => '在日记中查看';

	/// zh: '新建'
	String get newItem => '新建';

	/// zh: '写日记'
	String get writeDiary => '写日记';

	/// zh: '其他'
	String get otherGroup => _root.common.other;

	/// zh: '未分类'
	String get uncategorized => '未分类';

	/// zh: '编辑分类'
	String get editCategory => '编辑分类';

	/// zh: '编辑颜色…'
	String get editColor => '编辑颜色…';

	/// zh: '删除分类'
	String get deleteCategory => '删除分类';

	/// zh: '未使用'
	String get tagUnused => '未使用';

	/// zh: '使用次数'
	String get tagOrderByUsage => '使用次数';

	/// zh: '最近使用'
	String get tagOrderByLastUsed => '最近使用';

	/// zh: '名称 A–Z'
	String get tagOrderByName => '名称 A–Z';

	/// zh: '最近 {date}'
	String tagRecentDate({required Object date}) => '最近 ${date}';

	/// zh: '定位在 {distance} 内将自动匹配此地点'
	String emptyPlaceHint({required Object distance}) => '定位在 ${distance} 内将自动匹配此地点';

	/// zh: '可将日记归入此分类'
	String get emptyCategoryHint => '可将日记归入此分类';

	/// zh: '「{name}」下还没有日记'
	String emptyGroup({required Object name}) => '「${name}」下还没有日记';

	/// zh: '这个地点还没有关联日记'
	String get emptyPlace => '这个地点还没有关联日记';

	/// zh: '编辑地点'
	String get editPlace => '编辑地点';

	/// zh: '合并后可通过底部提示条立即撤销。'
	String get placeMergeUndoHint => '合并后可通过底部提示条立即撤销。';

	/// zh: '坐标'
	String get placeCoordinates => '坐标';

	/// zh: '输入坐标…'
	String get placeEnterCoordinates => '输入坐标…';

	/// zh: '纬度, 经度'
	String get placeCoordinateHint => '纬度, 经度';

	/// zh: '请输入有效的纬度和经度，以逗号分隔。'
	String get placeInvalidCoordinates => '请输入有效的纬度和经度，以逗号分隔。';

	/// zh: '{distance} 匹配范围'
	String placeMatchRadius({required Object distance}) => '${distance} 匹配范围';

	/// zh: '不可撤销'
	String get irreversible => '不可撤销';

	/// zh: '合并到…'
	String get mergeInto => '合并到…';

	/// zh: '移入回收站'
	String get recycleDiary => '移入回收站';

	/// zh: '显示日记列表'
	String get showList => '显示日记列表';

	/// zh: '隐藏列表'
	String get hideList => '隐藏列表';

	/// zh: '搜索日记、标签、地点'
	String get searchPlaceholder => '搜索日记、标签、地点';

	/// zh: '排序与筛选'
	String get sortAndFilter => '排序与筛选';

	/// zh: '复制文本'
	String get copyText => '复制文本';

	/// zh: '导出与分享…'
	String get exportDiary => '导出与分享…';

	/// zh: '更新于 {time}'
	String updatedAt({required Object time}) => '更新于 ${time}';

	/// zh: '今天还没有写日记'
	String get noDiaryToday => '今天还没有写日记';

	/// zh: '(other) {今天已写 {count} 篇}'
	String writtenTodayCount({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '今天已写 ${count} 篇',
	);

	/// zh: '(other) {本月已写 {count} 篇}'
	String monthWrittenCount({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '本月已写 ${count} 篇',
	);

	/// zh: '(other) {连续记录 {count} 天}'
	String streakDaysCount({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '连续记录 ${count} 天',
	);

	/// zh: '欢迎使用 Moodiary'
	String get welcomeTitle => '欢迎使用 Moodiary';

	/// zh: '日记默认保存在这台电脑上，可随时开启同步或应用锁'
	String get welcomeSubtitle => '日记默认保存在这台电脑上，可随时开启同步或应用锁';

	/// zh: '已经有日记了？'
	String get welcomeAlreadyHaveDiaries => '已经有日记了？';

	/// zh: '从云端同步'
	String get welcomeSyncCloud => '从云端同步';

	/// zh: '连接 WebDAV 或 S3，与手机上的 Moodiary 保持一致'
	String get welcomeSyncCloudSubtitle => '连接 WebDAV 或 S3，与手机上的 Moodiary 保持一致';

	/// zh: '从手机接收'
	String get welcomeLanReceive => '从手机接收';

	/// zh: '同一局域网内直接传输，不经过任何服务器'
	String get welcomeLanReceiveSubtitle => '同一局域网内直接传输，不经过任何服务器';

	/// zh: '从备份恢复'
	String get welcomeRestoreBackup => '从备份恢复';

	/// zh: '选择之前导出的 .zip 备份文件'
	String get welcomeRestoreBackupSubtitle => '选择之前导出的 .zip 备份文件';

	/// zh: '导入 Markdown'
	String get welcomeImportMarkdown => '导入 Markdown';

	/// zh: '从其他笔记应用导出的 .md 文件'
	String get welcomeImportMarkdownSubtitle => '从其他笔记应用导出的 .md 文件';

	/// zh: '视图'
	String get listView => '视图';

	/// zh: '紧凑列表'
	String get compactList => '紧凑列表';

	/// zh: '图文卡片'
	String get photoCards => '图文卡片';

	/// zh: '分组'
	String get grouping => '分组';

	/// zh: '按月分组'
	String get groupByMonth => '按月分组';

	/// zh: '不分组'
	String get ungroup => '不分组';

	/// zh: '多选'
	String get multiSelect => '多选';

	/// zh: '「{name}」下还没有日记，可清除筛选或直接新建。'
	String filterEmpty({required Object name}) => '「${name}」下还没有日记，可清除筛选或直接新建。';

	/// zh: '复制日记链接'
	String get copyLink => '复制日记链接';

	/// zh: '移动到分类'
	String get moveCategory => '移动到分类';

	/// zh: '新日记'
	String get draftTitle => '新日记';

	/// zh: '等待输入内容…'
	String get draftWaiting => '等待输入内容…';

	/// zh: '选择天气'
	String get pickWeather => '选择天气';

	/// zh: '添加地点'
	String get addPlace => '添加地点';

	/// zh: '清除心情'
	String get clearMood => '清除心情';

	/// zh: '关联日记'
	String get relatedDiaries => '关联日记';

	/// zh: '在这一天写日记'
	String get writeOnDay => '在这一天写日记';

	/// zh: '最近搜索'
	String get recentSearches => '最近搜索';

	/// zh: '按时间浏览'
	String get browseByDate => '按时间浏览';

	/// zh: '常用标签与地点'
	String get frequentTagsPlaces => '常用标签与地点';

	/// zh: '标签与地点'
	String get tagsAndPlaces => '标签与地点';

	/// zh: '查看全部结果'
	String get viewAllResults => '查看全部结果';

	/// zh: '共 {count} 篇'
	String resultCount({required Object count}) => '共 ${count} 篇';

	/// zh: '全部地点'
	String get allPlaces => '全部地点';

	/// zh: '在日记中打开'
	String get openInDiaries => '在日记中打开';

	/// zh: '放宽为全部时间'
	String get searchAllTime => '放宽为全部时间';

	/// zh: '移入回收站的日记保留在此，可随时恢复或彻底删除'
	String get recycleEmptyHint => '移入回收站的日记保留在此，可随时恢复或彻底删除';

	/// zh: '只读预览'
	String get readOnlyPreview => '只读预览';

	/// zh: '恢复后所有标签、地点与附件将一并还原'
	String get recycleRestoreHint => '恢复后所有标签、地点与附件将一并还原';

	/// zh: '已选 {count} 篇'
	String selectedCount({required Object count}) => '已选 ${count} 篇';

	/// zh: '已选 {count} 篇日记'
	String selectedEntries({required Object count}) => '已选 ${count} 篇日记';

	/// zh: '恢复后回到原日期，彻底删除将不可恢复'
	String get recycleBatchHint => '恢复后回到原日期，彻底删除将不可恢复';

	/// zh: '恢复 {count} 篇'
	String recycleRestoreCount({required Object count}) => '恢复 ${count} 篇';

	/// zh: '彻底删除 {count} 篇'
	String recyclePurgeCount({required Object count}) => '彻底删除 ${count} 篇';

	/// zh: '(other) {将永久删除 {count} 篇日记。此操作不可恢复。}'
	String recyclePurgeMany({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '将永久删除 ${count} 篇日记。此操作不可恢复。',
	);

	/// zh: '含 {photos}'
	String recyclePurgeAttachment({required Object photos}) => '含 ${photos}';

	/// zh: '写第一篇日记'
	String get writeFirstDiary => '写第一篇日记';
}

// Path: editor
class Translations$editor$zh {
	Translations$editor$zh.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// zh: '音频文件错误'
	String get audioFileError => '音频文件错误';

	/// zh: '选择分类'
	String get pickCategory => '选择分类';

	/// zh: '无分类'
	String get noCategory => '无分类';

	/// zh: '点选即保存'
	String get categoryPickerSubtitle => '点选即保存';

	/// zh: '选择标签'
	String get pickTags => '选择标签';

	/// zh: '可多选 · 已选 {count} 个'
	String tagPickerSubtitle({required Object count}) => '可多选 · 已选 ${count} 个';

	/// zh: '搜索或新建标签'
	String get tagSearchHint => '搜索或新建标签';

	/// zh: '最近使用'
	String get tagRecent => '最近使用';

	/// zh: '匹配 · {count}'
	String pickerMatches({required Object count}) => '匹配 · ${count}';

	/// zh: '新建「{name}」'
	String createTag({required Object name}) => '新建「${name}」';

	late final Translations$editor$toolbar$zh toolbar = Translations$editor$toolbar$zh.internal(_root);
	late final Translations$editor$content$zh content = Translations$editor$content$zh.internal(_root);
	late final Translations$editor$meta$zh meta = Translations$editor$meta$zh.internal(_root);

	/// zh: '一级标题'
	String get heading1 => '一级标题';

	/// zh: '二级标题'
	String get heading2 => '二级标题';

	/// zh: '三级标题'
	String get heading3 => '三级标题';

	/// zh: '自定义工具栏…'
	String get customizeToolbar => '自定义工具栏…';

	/// zh: '当前工具栏布局'
	String get toolbarCurrentLayout => '当前工具栏布局';

	/// zh: '拖动调整顺序 · 点击 × 移除'
	String get toolbarDragHint => '拖动调整顺序 · 点击 × 移除';

	/// zh: '文本格式'
	String get toolbarGroupText => '文本格式';

	/// zh: '段落与列表'
	String get toolbarGroupBlocks => '段落与列表';

	/// zh: '快捷插入'
	String get toolbarGroupInsert => '快捷插入';

	/// zh: '已保存 {time}'
	String savedAt({required Object time}) => '已保存 ${time}';

	/// zh: '已启用 {count} 项'
	String enabledToolCount({required Object count}) => '已启用 ${count} 项';

	/// zh: '记录今天…'
	String get draftHint => '记录今天…';

	/// zh: '段落与标题'
	String get paragraphStyle => '段落与标题';

	/// zh: '松开以插入 {count} 个文件到当前位置'
	String dropInsert({required Object count}) => '松开以插入 ${count} 个文件到当前位置';

	/// zh: '图片自动内嵌，音频、视频与附件作为内容块插入'
	String get dropInsertHint => '图片自动内嵌，音频、视频与附件作为内容块插入';

	/// zh: '支持图片、音频、视频与常见附件；按 Esc 取消拖放'
	String get dropCancel => '支持图片、音频、视频与常见附件；按 Esc 取消拖放';

	/// zh: '继续录音'
	String get recordResume => '继续录音';
}

// Path: export
class Translations$export$zh {
	Translations$export$zh.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// zh: '导入与导出'
	String get pageTitle => '导入与导出';

	/// zh: '导出'
	String get sectionExport => '导出';

	/// zh: '导入'
	String get sectionImport => '导入';

	/// zh: '备份'
	String get sectionBackup => '备份';

	/// zh: 'DOCX'
	String get formatDocx => 'DOCX';

	/// zh: '导出备份'
	String get backupExport => '导出备份';

	/// zh: '打包全部日记与媒体'
	String get backupExportSubtitle => '打包全部日记与媒体';

	/// zh: '从备份恢复'
	String get restoreFromBackup => '从备份恢复';

	/// zh: '按修改时间合并'
	String get backupRestoreSubtitle => '按修改时间合并';

	/// zh: '备份与本地数据按最后修改时间合并，较新的条目覆盖较旧的。'
	String get restoreConfirmMessage => '备份与本地数据按最后修改时间合并，较新的条目覆盖较旧的。';

	/// zh: '恢复'
	String get restoreConfirmLabel => '恢复';

	/// zh: '正在恢复…'
	String get restoring => '正在恢复…';

	/// zh: '恢复完成：{summary}'
	String restoreDone({required Object summary}) => '恢复完成：${summary}';

	/// zh: '(other) {日记 {diary} 条}'
	String restoreSummaryDiaries({required num diary}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(diary,
		other: '日记 ${diary} 条',
	);

	/// zh: '(other) {分类 {category} 条}'
	String restoreSummaryCategories({required num category}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(category,
		other: '分类 ${category} 条',
	);

	/// zh: '(other) {标签 {tag} 条}'
	String restoreSummaryTags({required num tag}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(tag,
		other: '标签 ${tag} 条',
	);

	/// zh: '(other) {媒体 {media} 个}'
	String restoreSummaryMedia({required num media}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(media,
		other: '媒体 ${media} 个',
	);

	/// zh: '(other) {日记 {diary} 条} / (other) {分类 {category} 条} / (other) {标签 {tag} 条} / (other) {媒体 {media} 个}'
	String restoreSummary({required num diary, required num category, required num tag, required num media}) => '${_root.export.restoreSummaryDiaries(diary: diary)} / ${_root.export.restoreSummaryCategories(category: category)} / ${_root.export.restoreSummaryTags(tag: tag)} / ${_root.export.restoreSummaryMedia(media: media)}';

	/// zh: '{base}，跳过 {skipped} 条（本机内容更新）'
	String restoreSummarySkipped({required Object base, required Object skipped}) => '${base}，跳过 ${skipped} 条（本机内容更新）';

	/// zh: '{base}，失败 {failed} 条'
	String restoreSummaryFailed({required Object base, required Object failed}) => '${base}，失败 ${failed} 条';

	/// zh: '恢复未全部成功：{summary}。请检查存储空间与网络后重试，不要据此删除旧设备的数据'
	String restorePartial({required Object summary}) => '恢复未全部成功：${summary}。请检查存储空间与网络后重试，不要据此删除旧设备的数据';

	/// zh: '恢复已停止（未完成）：{summary}'
	String restoreStopped({required Object summary}) => '恢复已停止（未完成）：${summary}';

	/// zh: '恢复失败：{error}'
	String restoreFailed({required Object error}) => '恢复失败：${error}';

	/// zh: '正在打包备份…'
	String get packingBackup => '正在打包备份…';

	/// zh: '备份已生成'
	String get backupReady => '备份已生成';

	/// zh: '导出失败：{error}'
	String failed({required Object error}) => '导出失败：${error}';

	/// zh: '产物不见了，请重试'
	String get artifactMissing => '产物不见了，请重试';

	/// zh: '已生成'
	String get generated => '已生成';

	/// zh: '导出为 Markdown'
	String get titleMarkdown => '导出为 Markdown';

	/// zh: '导出为 DOCX'
	String get titleDocx => '导出为 DOCX';

	/// zh: '导出为 PDF'
	String get titlePdf => '导出为 PDF';

	/// zh: '范围'
	String get sectionScope => '范围';

	/// zh: '选择日记'
	String get selectDiaries => '选择日记';

	/// zh: '统计中…'
	String get counting => '统计中…';

	/// zh: '(other) {{count} 篇}'
	String entryCount({required num count}) => _root.common.entryCount(count: count);

	/// zh: '合并成一个文件'
	String get mergeIntoOneFile => '合并成一个文件';

	/// zh: '关闭后每篇一个文件'
	String get mergeSubtitle => '关闭后每篇一个文件';

	/// zh: '文件名模板'
	String get fileNameTemplate => '文件名模板';

	/// zh: '可用占位符：{date} 日期、{title} 正文摘要、{id} 日记 id'
	String fileNameTemplateHint({required Object date, required Object title, required Object id}) => '可用占位符：${date} 日期、${title} 正文摘要、${id} 日记 id';

	/// zh: '模板不能为空'
	String get templateEmpty => '模板不能为空';

	/// zh: '内容'
	String get sectionContent => '内容';

	/// zh: '日期与天气'
	String get includeMeta => '日期与天气';

	/// zh: '内嵌图片'
	String get mediaEmbed => '内嵌图片';

	/// zh: '只写占位文字'
	String get mediaPlaceholder => '只写占位文字';

	/// zh: '不含媒体'
	String get mediaNone => '不含媒体';

	/// zh: '排版'
	String get sectionLayout => '排版';

	/// zh: '字体'
	String get font => '字体';

	/// zh: '中文字体'
	String get eastAsiaFont => '中文字体';

	/// zh: '西文字体'
	String get asciiFont => '西文字体';

	/// zh: '还没有选择字体'
	String get noFontSelected => '还没有选择字体';

	/// zh: '字号'
	String get fontSize => '字号';

	/// zh: '{size} pt'
	String fontSizeValue({required Object size}) => '${size} pt';

	/// zh: '行距'
	String get lineSpacing => '行距';

	/// zh: '{value} 倍'
	String lineSpacingValue({required Object value}) => '${value} 倍';

	/// zh: '首行缩进两字符'
	String get firstLineIndent => '首行缩进两字符';

	/// zh: '纸张'
	String get paper => '纸张';

	/// zh: '填写字体名，如「宋体」「Georgia」。'
	String get fontNameHint => '填写字体名，如「宋体」「Georgia」。';

	/// zh: '字体名不能为空'
	String get fontNameEmpty => '字体名不能为空';

	/// zh: '这个范围里没有日记'
	String get scopeEmpty => '这个范围里没有日记';

	/// zh: '已取消导出'
	String get cancelled => '已取消导出';

	/// zh: '(other) {已导出 {count} 个文件}'
	String exported({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '已导出 ${count} 个文件',
	);

	/// zh: '请先选择一个字体'
	String get pickFontFirst => '请先选择一个字体';

	/// zh: '(other) {导出 {count} 篇}'
	String runButton({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '导出 ${count} 篇',
	);

	/// zh: '导出完成，但有几处没带上'
	String get partialTitle => '导出完成，但有几处没带上';

	/// zh: '(other) {所选 {requested} 篇日记中只有 {actual} 篇可导出。}'
	String partialEntries({required num actual, required Object requested}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(actual,
		other: '所选 ${requested} 篇日记中只有 ${actual} 篇可导出。',
	);

	/// zh: '(other) {{count} 个媒体文件找不到，已跳过}'
	String skippedMedia({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '${count} 个媒体文件找不到，已跳过',
	);

	/// zh: '(other) {有 {count} 种内容这个版本还导不出：{types}}'
	String unsupportedNodes({required num count, required Object types}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '有 ${count} 种内容这个版本还导不出：${types}',
	);

	/// zh: '全部日记'
	String get scopeAll => '全部日记';

	/// zh: '按分类'
	String get scopeByCategory => '按分类';

	/// zh: '按时间'
	String get scopeByDate => '按时间';

	/// zh: '手动挑选'
	String get scopePicked => '手动挑选';

	/// zh: '已选 {count} 篇'
	String scopePickedLabel({required Object count}) => '已选 ${count} 篇';

	/// zh: '时间区间'
	String get dateRange => '时间区间';

	/// zh: '点击选择'
	String get tapToPick => '点击选择';

	/// zh: '{from} 至 {to}'
	String dateRangeValue({required Object from, required Object to}) => '${from} 至 ${to}';

	/// zh: '全选'
	String get selectAll => _root.common.selectAll;

	/// zh: '还没有选择'
	String get nothingSelected => '还没有选择';

	/// zh: '未分类'
	String get uncategorized => '未分类';

	/// zh: '已删除分类'
	String get deletedCategory => '已删除分类';

	/// zh: 'PDF 字体'
	String get pdfFontPageTitle => 'PDF 字体';

	/// zh: '已导入的字体'
	String get importedFonts => '已导入的字体';

	/// zh: '导入字体'
	String get importFont => '导入字体';

	/// zh: '正在导入…'
	String get importingFont => '正在导入…';

	/// zh: '导入失败：{error}'
	String importFailed({required Object error}) => '导入失败：${error}';

	/// zh: '读不出字体名，文件可能已损坏'
	String get fontNameUnreadable => '读不出字体名，文件可能已损坏';

	/// zh: '还没有可用于 PDF 的字体'
	String get noPdfFontTitle => '还没有可用于 PDF 的字体';

	/// zh: '导入一个 .ttf 字体后可在此选择。'
	String get noPdfFontMessage => '导入一个 .ttf 字体后可在此选择。';

	/// zh: '正在转换 {done}/{total}'
	String progressConverting({required Object done, required Object total}) => '正在转换 ${done}/${total}';

	/// zh: '正在排版…'
	String get progressWriting => '正在排版…';

	/// zh: '正在排版 {done}/{total}'
	String progressWritingCount({required Object done, required Object total}) => '正在排版 ${done}/${total}';

	/// zh: '正在生成文件…'
	String get progressSerializing => '正在生成文件…';

	/// zh: '视频'
	String get mediaVideo => _root.common.video;

	/// zh: '音频'
	String get mediaAudio => _root.common.audio;

	/// zh: '附件'
	String get mediaAttachment => '附件';

	/// zh: '图片'
	String get formatImage => _root.common.image;

	/// zh: '导出为图片'
	String get titleImage => '导出为图片';

	/// zh: '图片'
	String get sectionImage => _root.common.image;

	/// zh: '包含地点'
	String get includePosition => '包含地点';

	/// zh: '跟随应用'
	String get imageBrightnessSystem => '跟随应用';

	/// zh: '浅色'
	String get imageBrightnessLight => '浅色';

	/// zh: '深色'
	String get imageBrightnessDark => '深色';

	/// zh: '尺寸与清晰度'
	String get imageSize => '尺寸与清晰度';

	/// zh: '{width} dp · {scale}×'
	String imageSizeValue({required Object width, required Object scale}) => '${width} dp · ${scale}×';

	/// zh: '输出宽 {pixels} px'
	String imagePixelWidth({required Object pixels}) => '输出宽 ${pixels} px';

	/// zh: '显示 Moodiary 标识'
	String get imageWatermark => '显示 Moodiary 标识';

	/// zh: '合并成一张长图'
	String get imageMerge => '合并成一张长图';

	/// zh: '关闭则每篇一张，超过 9 张打包 zip'
	String get imageMergeSubtitle => '关闭则每篇一张，超过 9 张打包 zip';

	/// zh: '预览样张'
	String get previewSample => '预览样张';

	/// zh: '从 Markdown 导入'
	String get importMarkdown => '从 Markdown 导入';

	/// zh: 'zip 包或单个 .md 文件'
	String get importMarkdownSubtitle => 'zip 包或单个 .md 文件';

	/// zh: '从 Markdown 导入'
	String get importTitle => '从 Markdown 导入';

	/// zh: '文件'
	String get importSectionFile => _root.common.file;

	/// zh: '选择文件'
	String get importPickFile => '选择文件';

	/// zh: '还没有选择'
	String get importNoFile => '还没有选择';

	/// zh: '正在读取…'
	String get importScanning => '正在读取…';

	/// zh: '(other) {{count} 篇}'
	String importDetected({required num count}) => _root.common.entryCount(count: count);

	/// zh: '格式说明'
	String get importSpec => '格式说明';

	/// zh: 'zip 顶层的每个 .md 文件是一篇日记；也可以直接选一个 .md 文件。'
	String get importSpecEntries => 'zip 顶层的每个 .md 文件是一篇日记；也可以直接选一个 .md 文件。';

	/// zh: '图片、视频、音频放在 assets/ 目录（可再分子目录），正文里用相对路径引用。'
	String get importSpecAssets => '图片、视频、音频放在 assets/ 目录（可再分子目录），正文里用相对路径引用。';

	/// zh: '文件开头可选 front matter，记录标题、时间、心情、分类、标签、天气、位置。旧格式标题会作为一级标题保留。缺少时间时取文件名开头的日期。'
	String get importSpecFrontMatter => '文件开头可选 front matter，记录标题、时间、心情、分类、标签、天气、位置。旧格式标题会作为一级标题保留。缺少时间时取文件名开头的日期。';

	/// zh: '本应用「不合并」导出的 Markdown 可以直接导回；合并成一个文件的不支持。'
	String get importSpecRoundTrip => '本应用「不合并」导出的 Markdown 可以直接导回；合并成一个文件的不支持。';

	/// zh: '日记.zip ├── 2026-09-06-晴天.md ├── 2026-09-07-散步.md └── assets/ ├── image/a.jpg └── video/b.mp4 2026-09-06-晴天.md --- title: "晴天" time: 2026-09-06T10:30:00+08:00 mood: good category: "生活" tags: ["周末"] --- 今天出门走了走。 ![](assets/image/a.jpg)'
	String get importSpecExample => '日记.zip\n├── 2026-09-06-晴天.md\n├── 2026-09-07-散步.md\n└── assets/\n    ├── image/a.jpg\n    └── video/b.mp4\n\n2026-09-06-晴天.md\n---\ntitle: "晴天"\ntime: 2026-09-06T10:30:00+08:00\nmood: good\ncategory: "生活"\ntags: ["周末"]\n---\n\n今天出门走了走。\n![](assets/image/a.jpg)';

	/// zh: '(other) {导入 {count} 篇}'
	String importRunButton({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '导入 ${count} 篇',
	);

	/// zh: '正在导入 {done}/{total}'
	String importProgress({required Object done, required Object total}) => '正在导入 ${done}/${total}';

	/// zh: '(other) {日记 {diary} 篇}'
	String importSummaryDiaries({required num diary}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(diary,
		other: '日记 ${diary} 篇',
	);

	/// zh: '(other) {新建分类 {category} 个}'
	String importSummaryCategories({required num category}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(category,
		other: '新建分类 ${category} 个',
	);

	/// zh: '(other) {新建地点 {place} 个}'
	String importSummaryPlaces({required num place}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(place,
		other: '新建地点 ${place} 个',
	);

	/// zh: '(other) {日记 {diary} 篇} / (other) {新建分类 {category} 个} / (other) {新建地点 {place} 个}'
	String importSummary({required num diary, required num category, required num place}) => '${_root.export.importSummaryDiaries(diary: diary)} / ${_root.export.importSummaryCategories(category: category)} / ${_root.export.importSummaryPlaces(place: place)}';

	/// zh: '{base}，跳过 {skipped} 篇（已存在）'
	String importSummarySkipped({required Object base, required Object skipped}) => '${base}，跳过 ${skipped} 篇（已存在）';

	/// zh: '{base}，失败 {failed} 篇'
	String importSummaryFailed({required Object base, required Object failed}) => '${base}，失败 ${failed} 篇';

	/// zh: '导入完成：{summary}'
	String importDone({required Object summary}) => '导入完成：${summary}';

	/// zh: '导入未全部成功：{summary}'
	String importPartial({required Object summary}) => '导入未全部成功：${summary}';

	/// zh: '导入已停止（未完成）：{summary}'
	String importStopped({required Object summary}) => '导入已停止（未完成）：${summary}';

	/// zh: '导入失败：{error}'
	String importRunFailed({required Object error}) => '导入失败：${error}';

	/// zh: '包里没有找到 .md 文件'
	String get importEmpty => '包里没有找到 .md 文件';

	/// zh: '(other) {{count} 个媒体文件无法导入（缺失或无法读取），已按普通链接保留}'
	String importMissingMedia({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '${count} 个媒体文件无法导入（缺失或无法读取），已按普通链接保留',
	);

	/// zh: '导出范围'
	String get scopeTitle => '导出范围';

	/// zh: '选择分类'
	String get chooseCategories => '选择分类';

	/// zh: '字体与外观设置共用。可在「外观」中管理或删除字体。'
	String get fontManagement => '字体与外观设置共用。可在「外观」中管理或删除字体。';

	/// zh: '支持 .ttf'
	String get fontSupport => '支持 .ttf';

	/// zh: '字号与行距'
	String get layoutOptions => '字号与行距';

	/// zh: '拖入 .zip 或 .md 文件，或点击选择文件'
	String get dropMarkdown => '拖入 .zip 或 .md 文件，或点击选择文件';

	/// zh: '更换文件'
	String get importChange => '更换文件';

	/// zh: '待导入预览'
	String get importPreview => '待导入预览';

	/// zh: '正在导入…'
	String get importing => '正在导入…';

	/// zh: 'Front Matter'
	String get frontMatter => 'Front Matter';

	/// zh: '已处理'
	String get importProcessed => '已处理';

	/// zh: '由文件名识别日期'
	String get importDateFromFile => '由文件名识别日期';

	/// zh: '日记.zip ├── 2026-12-13-海边.md └── assets/image/beach.jpg --- title: 海边 time: 2026-12-13T15:20:00+08:00 mood: great category: 旅行 ---'
	String get importExampleCompact => '日记.zip\n├── 2026-12-13-海边.md\n└── assets/image/beach.jpg\n\n---\ntitle: 海边\ntime: 2026-12-13T15:20:00+08:00\nmood: great\ncategory: 旅行\n---';

	/// zh: '跳过已存在'
	String get importSkipped => '跳过已存在';

	/// zh: '导入失败'
	String get importErrors => '导入失败';

	/// zh: '继续导入'
	String get importMore => '继续导入';

	/// zh: '导入完成'
	String get importFinished => '导入完成';

	/// zh: '新增日记'
	String get importDiaries => '新增日记';

	/// zh: '新建分类'
	String get importCategories => '新建分类';

	/// zh: '新建地点'
	String get importPlaces => '新建地点';

	/// zh: '{count} 个媒体文件'
	String importMediaCount({required Object count}) => '${count} 个媒体文件';

	/// zh: '纯 Markdown'
	String get plainMarkdown => '纯 Markdown';

	/// zh: '图片选项'
	String get imageOptions => '图片选项';

	/// zh: '长图卡片 · 可直接复制'
	String get pngHint => '长图卡片 · 可直接复制';

	/// zh: '包含地点与天气'
	String get includeLocationWeather => '包含地点与天气';

	/// zh: '保存文件…'
	String get saveFile => '保存文件…';

	/// zh: '内容预览'
	String get contentPreview => '内容预览';

	/// zh: '预览第一篇日记'
	String get batchPreview => '预览第一篇日记';

	/// zh: '已选文件'
	String get importSelectedFile => '已选文件';

	/// zh: '共 {count} 篇 · 重复日记将自动跳过'
	String importPreviewHint({required Object count}) => '共 ${count} 篇 · 重复日记将自动跳过';

	/// zh: '已识别 {count} 篇日记 · 将自动创建缺失的分类与地点'
	String importReady({required Object count}) => '已识别 ${count} 篇日记 · 将自动创建缺失的分类与地点';

	/// zh: '导入进度'
	String get importStatus => '导入进度';

	/// zh: '成功导入 {count} 篇日记'
	String importSuccess({required Object count}) => '成功导入 ${count} 篇日记';

	/// zh: '请将文件拖至日记编辑区插入'
	String get dropToEditor => '请将文件拖至日记编辑区插入';

	/// zh: '松开以从备份恢复'
	String get dropRestore => '松开以从备份恢复';

	/// zh: '确认后将校验备份并合并日记、分类、标签与媒体'
	String get dropRestoreHint => '确认后将校验备份并合并日记、分类、标签与媒体';

	/// zh: '松开后不会立刻覆盖数据，会先弹出确认窗口'
	String get dropConfirm => '松开后不会立刻覆盖数据，会先弹出确认窗口';

	/// zh: '松开以导入 {count} 个 Markdown 文件'
	String dropMarkdownCount({required Object count}) => '松开以导入 ${count} 个 Markdown 文件';

	/// zh: '将打开导入预览，按每个 .md 文件创建一篇日记并自动解析日期与标题。'
	String get dropMarkdownHint => '将打开导入预览，按每个 .md 文件创建一篇日记并自动解析日期与标题。';

	/// zh: '也可直接拖入 .zip 备份或 .md 文件'
	String get dropHint => '也可直接拖入 .zip 备份或 .md 文件';

	/// zh: '{label}：{name}'
	String mediaTitled({required Object label, required Object name}) => '${label}：${name}';
}

// Path: insights
class Translations$insights$zh {
	Translations$insights$zh.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// zh: '本月日记'
	String get monthDiaries => '本月日记';

	/// zh: '本年日记'
	String get yearDiaries => '本年日记';

	/// zh: '点按心情筛选日记'
	String get filterHint => '点按心情筛选日记';

	/// zh: '清除筛选 Esc'
	String get clearFilter => '清除筛选 Esc';

	/// zh: '全部 {count} 篇'
	String all({required Object count}) => '全部 ${count} 篇';

	/// zh: '每日心情'
	String get daily => '每日心情';

	/// zh: '选中某天查看当日日记'
	String get dayHint => '选中某天查看当日日记';

	/// zh: '点按色块查看当日，点按月份下钻'
	String get yearHint => '点按色块查看当日，点按月份下钻';

	/// zh: '在日历中查看'
	String get inCalendar => '在日历中查看';

	/// zh: '近 90 天'
	String get last90 => '近 90 天';

	/// zh: '最低 {low} · 最高 {high}'
	String extremes({required Object low, required Object high}) => '最低 ${low} · 最高 ${high}';

	/// zh: '上期 {score}'
	String previous({required Object score}) => '上期 ${score}';

	/// zh: '包含「{mood}」的日期已高亮'
	String match({required Object mood}) => '包含「${mood}」的日期已高亮';

	/// zh: '{period} 没有包含心情的日记，可切换到其他时段'
	String emptyPeriod({required Object period}) => '${period} 没有包含心情的日记，可切换到其他时段';

	/// zh: '心情洞察'
	String get title => '心情洞察';

	/// zh: '周'
	String get week => '周';

	/// zh: '月'
	String get month => '月';

	/// zh: '年'
	String get year => '年';

	/// zh: '选择月份'
	String get selectMonth => '选择月份';

	/// zh: '选择年份'
	String get selectYear => '选择年份';

	/// zh: '选择周'
	String get selectWeek => '选择周';

	/// zh: '{year} 年'
	String pickerYear({required Object year}) => '${year} 年';

	/// zh: '{year}年'
	String yearTitle({required Object year}) => '${year}年';

	/// zh: '{start} – {end}'
	String weekTitle({required Object start, required Object end}) => '${start} – ${end}';

	/// zh: '记录天数'
	String get recordedDays => '记录天数';

	/// zh: '篇数'
	String get entries => '篇数';

	/// zh: '最好的一天'
	String get bestDay => '最好的一天';

	/// zh: '暂无心情记录'
	String get empty => '暂无心情记录';

	/// zh: '日历'
	String get calendar => '日历';

	/// zh: '趋势'
	String get trend => '趋势';

	/// zh: '分布'
	String get distribution => '分布';

	/// zh: '按星期'
	String get weekdayPattern => '按星期';

	/// zh: '查看'
	String get view => '查看';

	/// zh: '未记录'
	String get unrecorded => _root.common.moodUnset;

	/// zh: '今天'
	String get today => _root.common.today;

	/// zh: '本周日记'
	String get weekDiaries => '本周日记';

	/// zh: '全年'
	String get yearPixels => '全年';

	/// zh: '每月'
	String get monthlyTrend => '每月';

	/// zh: '本月心情 · {level}'
	String monthMood({required Object level}) => '本月心情 · ${level}';

	/// zh: '心情记录更新了'
	String get noticeTitle => '心情记录更新了';

	/// zh: '{version} 新变化'
	String noticeSubtitle({required Object version}) => '${version} 新变化';

	/// zh: '心情只记录今天感觉怎么样，也可以不填'
	String get noticeCaption => '心情只记录今天感觉怎么样，也可以不填';

	/// zh: '场景改成了标签'
	String get noticeTagsTitle => '场景改成了标签';

	/// zh: '以前选过的学习、旅行等，已经加到对应日记的标签里。'
	String get noticeTagsBody => '以前选过的学习、旅行等，已经加到对应日记的标签里。';

	/// zh: '旧的心情已自动换算'
	String get noticeLevelsTitle => '旧的心情已自动换算';

	/// zh: '开心、满足等换成了相近的等级，没选过的显示为未记录。'
	String get noticeLevelsBody => '开心、满足等换成了相近的等级，没选过的显示为未记录。';

	/// zh: '新增心情洞察'
	String get noticeInsightsTitle => '新增心情洞察';

	/// zh: '在「我的」里查看心情日历和变化趋势。'
	String get noticeInsightsBody => '在「我的」里查看心情日历和变化趋势。';

	/// zh: '去看看'
	String get noticeExplore => '去看看';

	/// zh: '知道了'
	String get noticeDone => '知道了';

	/// zh: '加载失败'
	String get loadError => '加载失败';

	/// zh: '重试'
	String get retry => _root.common.retry;

	/// zh: '上一期'
	String get previousPeriod => '上一期';

	/// zh: '下一期'
	String get nextPeriod => '下一期';

	/// zh: '{count} · {percent}%'
	String countPercent({required Object count, required Object percent}) => '${count} · ${percent}%';

	/// zh: '{sign}{value}'
	String signedDelta({required Object sign, required Object value}) => '${sign}${value}';

	/// zh: '{date} · {weekday}'
	String dayHeader({required Object date, required Object weekday}) => '${date} · ${weekday}';

	/// zh: '{count} / 7'
	String recordedWeek({required Object count}) => '${count} / 7';

	/// zh: '好心情连续'
	String get streak => '好心情连续';

	/// zh: '(other) {{count} 天}'
	String streakDays({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '${count} 天',
	);

	/// zh: '{date} · {level}'
	String dayDetail({required Object date, required Object level}) => '${date} · ${level}';

	/// zh: '{start} – {end}年'
	String yearRange({required Object start, required Object end}) => '${start} – ${end}年';

	/// zh: '{start} – {end}日'
	String weekDays({required Object start, required Object end}) => '${start} – ${end}日';
}

// Path: lock
class Translations$lock$zh {
	Translations$lock$zh.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// zh: '访问密码'
	String get title => '访问密码';

	/// zh: '启动与敏感操作时验证'
	String get subtitle => '启动与敏感操作时验证';

	/// zh: '修改访问密码'
	String get changePassword => '修改访问密码';

	/// zh: '离开即锁定'
	String get lockNow => '离开即锁定';

	/// zh: '回到应用时重新验证'
	String get lockNowSubtitle => '回到应用时重新验证';

	/// zh: '生物识别'
	String get biometric => '生物识别';

	/// zh: '代替访问密码'
	String get biometricSubtitle => '代替访问密码';

	/// zh: '访问密码已开启'
	String get turnedOn => '访问密码已开启';

	/// zh: '访问密码已关闭'
	String get turnedOff => '访问密码已关闭';

	/// zh: '访问密码已修改'
	String get passwordChanged => '访问密码已修改';

	/// zh: '设置访问密码'
	String get setPassword => '设置访问密码';

	/// zh: '再次输入'
	String get confirmPassword => '再次输入';

	/// zh: '两次不一致，请重新设置'
	String get mismatch => '两次不一致，请重新设置';

	/// zh: '保存失败，请重试'
	String get saveFailed => '保存失败，请重试';

	/// zh: '输入新密码'
	String get enterNew => '输入新密码';

	/// zh: '再次输入'
	String get confirmNew => '再次输入';

	/// zh: '输入访问密码'
	String get prompt => '输入访问密码';

	/// zh: '(other) {密码错误，还剩 {count} 次}'
	String attemptsLeft({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '密码错误，还剩 ${count} 次',
	);

	/// zh: '尝试过多，{seconds} 秒后重试'
	String cooldown({required Object seconds}) => '尝试过多，${seconds} 秒后重试';

	/// zh: '验证身份'
	String get biometricTitle => '验证身份';

	/// zh: '使用生物识别继续'
	String get biometricReason => '使用生物识别继续';

	/// zh: '使用密码'
	String get biometricUsePasscode => '使用密码';

	/// zh: '需要验证身份'
	String get authSubtitle => '需要验证身份';

	/// zh: '修改加密密码'
	String get actionSyncKeyChange => '修改加密密码';

	/// zh: '关闭加密'
	String get actionSyncKeyDisable => '关闭加密';

	/// zh: '重置云端'
	String get actionSyncCloudReset => '重置云端';

	/// zh: '关闭访问密码'
	String get actionPasscodeDisable => '关闭访问密码';

	/// zh: '修改访问密码'
	String get actionPasscodeChange => '修改访问密码';

	/// zh: '导出数据'
	String get actionDataExport => '导出数据';

	/// zh: '开启生物识别'
	String get actionBiometricEnable => '开启生物识别';

	/// zh: '局域网发送'
	String get actionLanSend => '局域网发送';

	/// zh: '修改同步配置'
	String get actionSyncConfig => '修改同步配置';

	/// zh: '闲置后锁定'
	String get idleLock => '闲置后锁定';

	/// zh: '{count} 分钟'
	String idleMinutes({required Object count}) => '${count} 分钟';

	/// zh: '应用锁'
	String get sectionAppLock => '应用锁';

	/// zh: '开启应用锁'
	String get enableTitle => '开启应用锁';

	/// zh: '修改密码'
	String get changePasscodeShort => '修改密码';

	/// zh: '4 位数字密码'
	String get pinSubtitle => '4 位数字密码';

	/// zh: '使用 Touch ID 解锁'
	String get touchIdTitle => '使用 Touch ID 解锁';

	/// zh: '使用 Windows Hello 解锁'
	String get windowsHelloTitle => '使用 Windows Hello 解锁';

	/// zh: '系统睡眠或锁屏时锁定'
	String get onSleepTitle => '系统睡眠或锁屏时锁定';

	/// zh: 'Moodiary 已锁定'
	String get lockedTitle => 'Moodiary 已锁定';

	/// zh: '闲置 {minutes} 分钟后自动锁定，输入密码继续'
	String reasonIdle({required Object minutes}) => '闲置 ${minutes} 分钟后自动锁定，输入密码继续';

	/// zh: '输入密码继续'
	String get reasonLaunch => '输入密码继续';

	/// zh: '设置应用锁'
	String get setupAction => '设置应用锁';
}

// Path: mcp
class Translations$mcp$zh {
	Translations$mcp$zh.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// zh: 'MCP 服务'
	String get pageTitle => 'MCP 服务';

	/// zh: '已关闭'
	String get statusStopped => '已关闭';

	/// zh: '启动中…'
	String get statusStarting => '启动中…';

	/// zh: '运行中'
	String get statusRunning => '运行中';

	/// zh: '地址已复制'
	String get endpointCopied => '地址已复制';

	/// zh: '令牌'
	String get tokenTitle => '令牌';

	/// zh: '复制'
	String get copy => _root.common.copy;

	/// zh: '令牌已复制'
	String get tokenCopied => '令牌已复制';

	/// zh: '重新生成令牌'
	String get tokenRegenerate => '重新生成令牌';

	/// zh: '重新生成访问令牌？'
	String get tokenRegenerateTitle => '重新生成访问令牌？';

	/// zh: '旧令牌会立即失效，已连接的客户端需要换用新令牌。'
	String get tokenRegenerateMessage => '旧令牌会立即失效，已连接的客户端需要换用新令牌。';

	/// zh: '重新生成'
	String get tokenRegenerateConfirm => '重新生成';

	/// zh: '已生成新令牌'
	String get tokenRegenerated => '已生成新令牌';

	/// zh: '持有令牌即可读写你的日记'
	String get securityHint => '持有令牌即可读写你的日记';

	/// zh: '局域网访问'
	String get lanTitle => '局域网访问';

	/// zh: '开启局域网访问？'
	String get lanConfirmTitle => '开启局域网访问？';

	/// zh: '同一网络中的其他人可能看到传输内容，包括令牌和日记。请仅在可信网络中开启。'
	String get lanConfirmMessage => '同一网络中的其他人可能看到传输内容，包括令牌和日记。请仅在可信网络中开启。';

	/// zh: '开启'
	String get lanConfirm => '开启';

	/// zh: '端口'
	String get portTitle => '端口';

	/// zh: '端口 {port} 已被占用'
	String portInUse({required Object port}) => '端口 ${port} 已被占用';

	/// zh: '请输入 1024–65535 之间的数字'
	String get portInvalid => '请输入 1024–65535 之间的数字';

	/// zh: 'MCP 服务运行中'
	String get keepAliveNotificationText => 'MCP 服务运行中';

	/// zh: '停止'
	String get keepAliveStop => '停止';

	/// zh: 'MCP 服务'
	String get keepAliveChannelName => 'MCP 服务';

	/// zh: '后台运行'
	String get keepAlivePermissionTitle => '后台运行';

	/// zh: '{granted}/{total}'
	String keepAlivePermissionSummary({required Object granted, required Object total}) => '${granted}/${total}';

	/// zh: '已就绪'
	String get keepAlivePermissionReady => '已就绪';

	/// zh: '电池优化'
	String get keepAliveBatteryTitle => '电池优化';

	/// zh: '通知'
	String get keepAliveNotificationPermissionTitle => '通知';

	/// zh: '应用设置'
	String get keepAliveOpenSettings => '应用设置';

	/// zh: '完成'
	String get keepAliveDone => _root.common.done;

	/// zh: '无法打开系统设置，请前往应用信息手动开启'
	String get keepAliveRequestFailed => '无法打开系统设置，请前往应用信息手动开启';

	/// zh: '启动失败'
	String get statusFailedTitle => '启动失败';

	/// zh: '仅本机'
	String get microLocal => '仅本机';

	/// zh: '端口 {port}'
	String microPort({required Object port}) => '端口 ${port}';

	/// zh: '本机'
	String get addressLocal => '本机';

	/// zh: '局域网'
	String get addressLan => '局域网';

	/// zh: '未开启'
	String get lanOff => '未开启';

	/// zh: '未连接 Wi-Fi'
	String get noWifi => '未连接 Wi-Fi';

	/// zh: '复制地址'
	String get copyAddress => '复制地址';

	/// zh: '复制客户端配置'
	String get copyConfig => '复制客户端配置';

	/// zh: '配置已复制'
	String get configCopied => '配置已复制';

	/// zh: '设置'
	String get groupSettings => '设置';

	/// zh: '已关闭'
	String get keepAliveBatteryOff => '已关闭';

	/// zh: '去关闭'
	String get keepAliveBatteryTurnOff => '去关闭';

	/// zh: '已开启'
	String get keepAliveNotificationsOn => '已开启';

	/// zh: '去开启'
	String get keepAliveNotificationsTurnOn => '去开启';

	/// zh: '服务'
	String get service => '服务';

	/// zh: '启用 MCP 服务'
	String get enable => '启用 MCP 服务';

	/// zh: '本机地址'
	String get localAddress => '本机地址';

	/// zh: '局域网地址'
	String get lanAddress => '局域网地址';

	/// zh: '客户端配置'
	String get clientConfig => '客户端配置';

	/// zh: '包含 URL 与 Bearer 令牌，用于 Claude Desktop / Cursor'
	String get configHint => '包含 URL 与 Bearer 令牌，用于 Claude Desktop / Cursor';

	/// zh: '开启服务后即可从 Claude Desktop / Cursor 连接本机日记库'
	String get offHint => '开启服务后即可从 Claude Desktop / Cursor 连接本机日记库';

	/// zh: '复制配置'
	String get copyConfigShort => '复制配置';

	/// zh: '仅在可信网络中开启'
	String get lanHint => '仅在可信网络中开启';

	/// zh: '{port}（冲突）'
	String portConflict({required Object port}) => '${port}（冲突）';

	/// zh: '端口 {port} 已被占用，请在下方更换端口后重试'
	String portHint({required Object port}) => '端口 ${port} 已被占用，请在下方更换端口后重试';

	/// zh: '请将其作为 HTTP Header 中的 Authorization: Bearer 令牌使用。重新生成后旧令牌将立即失效。'
	String get tokenHint => '请将其作为 HTTP Header 中的 Authorization: Bearer 令牌使用。重新生成后旧令牌将立即失效。';
}

// Path: media
class Translations$media$zh {
	Translations$media$zh.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// zh: '附件库'
	String get title => '附件库';

	/// zh: '图片'
	String get typeImage => _root.common.image;

	/// zh: '文件'
	String get typeFile => _root.common.file;

	/// zh: '这里还没有图片'
	String get emptyImage => '这里还没有图片';

	/// zh: '这里还没有视频'
	String get emptyVideo => '这里还没有视频';

	/// zh: '这里还没有音频'
	String get emptyAudio => '这里还没有音频';

	/// zh: '这里还没有文件'
	String get emptyFile => '这里还没有文件';

	/// zh: '用其他应用打开'
	String get openWith => '用其他应用打开';

	/// zh: '等待同步'
	String get waitingSync => '等待同步';

	/// zh: '无法分享这个文件'
	String get shareFailed => '无法分享这个文件';

	/// zh: '重命名'
	String get rename => _root.common.rename;

	/// zh: '(other) {{count} 张照片}'
	String imageCount({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '${count} 张照片',
	);

	/// zh: '(other) {{count} 段音频}'
	String audioCount({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '${count} 段音频',
	);

	/// zh: '(other) {{count} 段视频}'
	String videoCount({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '${count} 段视频',
	);

	/// zh: '(other) {{count} 个文件}'
	String fileCount({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '${count} 个文件',
	);

	/// zh: '图片'
	String get images => '图片';

	/// zh: '视频'
	String get videos => '视频';

	/// zh: '文件'
	String get files => '文件';

	/// zh: '选择媒体以查看详情'
	String get detailsHint => '选择媒体以查看详情';

	/// zh: '在日记中添加附件后，会按日期汇总在这里。'
	String get emptyHint => '在日记中添加附件后，会按日期汇总在这里。';

	/// zh: '媒体库中已找不到此附件。'
	String get linkMissing => '媒体库中已找不到此附件。';

	/// zh: '无法读取媒体列表，请重试。'
	String get loadError => '无法读取媒体列表，请重试。';

	/// zh: '选择'
	String get select => '选择';

	/// zh: '已选 {items: String}'
	String selected({required String items}) => '已选 ${items}';

	/// zh: '全选当天'
	String get selectDay => '全选当天';

	/// zh: '取消全选当天'
	String get clearDay => '取消全选当天';

	/// zh: '取消全选'
	String get clearAll => '取消全选';

	/// zh: '网格大小'
	String get gridSize => '网格大小';

	/// zh: '紧凑'
	String get compact => '紧凑';

	/// zh: '默认'
	String get normal => '默认';

	/// zh: '宽松'
	String get large => '宽松';

	/// zh: '维护'
	String get maintenance => '维护';

	/// zh: '刷新'
	String get refresh => '刷新';

	/// zh: '优化图片缓存…'
	String get optimize => '优化图片缓存…';

	/// zh: '查看大图'
	String get view => '查看大图';

	/// zh: '播放视频'
	String get playVideo => '播放视频';

	/// zh: '复制图片'
	String get copyImage => '复制图片';

	/// zh: '复制图片失败'
	String get copyFailed => '复制图片失败';

	/// zh: '来源日记'
	String get source => '来源日记';

	/// zh: '视频信息'
	String get videoInfo => '视频信息';

	/// zh: '音频信息'
	String get audioInfo => '音频信息';

	/// zh: '文件信息'
	String get fileInfo => '文件信息';

	/// zh: '存储名'
	String get storedName => '存储名';

	/// zh: '时长'
	String get duration => '时长';

	/// zh: '状态'
	String get status => '状态';

	/// zh: '文件尚未同步到此设备，完成后即可打开或下载。'
	String get waitingHint => '文件尚未同步到此设备，完成后即可打开或下载。';

	/// zh: '重新检查'
	String get checkAgain => '重新检查';

	/// zh: '所有引用此文件的日记都会显示新名称。'
	String get renameHint => '所有引用此文件的日记都会显示新名称。';

	/// zh: '请输入有效名称，不能包含 \\ / : * ? " < > |。'
	String get invalidName => '请输入有效名称，不能包含 \\ / : * ? " < > |。';

	/// zh: '无法重命名此附件'
	String get renameFailed => '无法重命名此附件';

	/// zh: '下载'
	String get download => '下载';

	/// zh: '下载到文件夹'
	String get downloadToFolder => '下载到文件夹';

	/// zh: '正在下载…'
	String get downloading => '正在下载…';

	/// zh: '(other) {已下载 {count} 个文件}'
	String downloaded({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '已下载 ${count} 个文件',
	);

	/// zh: '跳过 {count} 个等待同步的文件'
	String skipped({required Object count}) => '跳过 ${count} 个等待同步的文件';

	/// zh: '(other) {{count} 个文件下载失败}'
	String failed({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '${count} 个文件下载失败',
	);

	/// zh: '上一个'
	String get previous => '上一个';

	/// zh: '下一个'
	String get next => '下一个';

	/// zh: '放大'
	String get zoomIn => '放大';

	/// zh: '缩小'
	String get zoomOut => '缩小';

	/// zh: '适应'
	String get fit => '适应';

	/// zh: '全屏'
	String get fullscreen => '全屏';

	/// zh: '退出全屏'
	String get exitFullscreen => '退出全屏';

	/// zh: '(other) {后退 {seconds} 秒}'
	String back({required num seconds}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(seconds,
		other: '后退 ${seconds} 秒',
	);

	/// zh: '(other) {前进 {seconds} 秒}'
	String forward({required num seconds}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(seconds,
		other: '前进 ${seconds} 秒',
	);

	/// zh: '播放速度'
	String get speed => '播放速度';

	/// zh: '静音'
	String get mute => '静音';

	/// zh: '取消静音'
	String get unmute => '取消静音';

	/// zh: '(other) {已达到选择上限，跳过了 {count} 张图片。}'
	String imagesSkipped({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '已达到选择上限，跳过了 ${count} 张图片。',
	);
}

// Path: migration
class Translations$migration$zh {
	Translations$migration$zh.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// zh: '升级数据迁移'
	String get title => '升级数据迁移';

	/// zh: '发现旧版本日记数据'
	String get legacyTitle => '发现旧版本日记数据';

	/// zh: '检测到来自 v{version} 的数据。2.10.0 已不再提供旧数据库转换功能，原始数据完整保存在本机。'
	String legacyIntro({required Object version}) => '检测到来自 v${version} 的数据。2.10.0 已不再提供旧数据库转换功能，原始数据完整保存在本机。';

	/// zh: '检测到旧版本的数据。2.10.0 已不再提供旧数据库转换功能，原始数据完整保存在本机。'
	String get legacyIntroUnknown => '检测到旧版本的数据。2.10.0 已不再提供旧数据库转换功能，原始数据完整保存在本机。';

	/// zh: '旧数据库大小'
	String get legacyDatabaseSize => '旧数据库大小';

	/// zh: '媒体与字体'
	String get legacyMedia => '媒体与字体';

	/// zh: '(other) {{count} 个文件 · {size}}'
	String legacyMediaSummary({required num count, required Object size}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '${count} 个文件 · ${size}',
	);

	/// zh: '导出数据'
	String get legacyExport => '导出数据';

	/// zh: '放弃旧数据，直接使用'
	String get legacyAbandon => '放弃旧数据，直接使用';

	/// zh: '正在导出备份'
	String get legacyExporting => '正在导出备份';

	/// zh: '(other) {已处理 {done} / {total} 个文件}'
	String legacyProgress({required num total, required Object done}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(total,
		other: '已处理 ${done} / ${total} 个文件',
	);

	/// zh: '请勿离开应用。取消操作会在当前文件处理完毕后生效。'
	String get legacyKeepOpen => '请勿离开应用。取消操作会在当前文件处理完毕后生效。';

	/// zh: '备份已生成'
	String get legacyGenerated => '备份已生成';

	/// zh: '备份目前仅保存在应用内。请先将它保存到应用外，卸载后才能保留。'
	String get legacyGeneratedNote => '备份目前仅保存在应用内。请先将它保存到应用外，卸载后才能保留。';

	/// zh: '分享备份'
	String get legacyShare => '分享备份';

	/// zh: '我已保存'
	String get legacyShareConfirmed => '我已保存';

	/// zh: '备份已保存'
	String get legacySaved => '备份已保存';

	/// zh: '你已分享 {name}。卸载前，请确认文件已保存在应用外。'
	String legacySharedVerified({required Object name}) => '你已分享 ${name}。卸载前，请确认文件已保存在应用外。';

	/// zh: '1. 卸载 Moodiary 2.10.0，保留备份文件。'
	String get legacyRecoverOne => '1. 卸载 Moodiary 2.10.0，保留备份文件。';

	/// zh: '2. 安装 2.7.3，导入刚刚保存的 ZIP 备份。'
	String get legacyRecoverTwo => '2. 安装 2.7.3，导入刚刚保存的 ZIP 备份。';

	/// zh: '3. 覆盖安装 2.9.2，打开应用并完成数据迁移。'
	String get legacyRecoverThree => '3. 覆盖安装 2.9.2，打开应用并完成数据迁移。';

	/// zh: '4. 覆盖安装 2.10.0。'
	String get legacyRecoverFour => '4. 覆盖安装 2.10.0。';

	/// zh: '打开版本下载页'
	String get legacyOpenReleases => '打开版本下载页';

	/// zh: '完成，退出应用'
	String get legacyFinishExit => '完成，退出应用';

	/// zh: '备份导出失败'
	String get legacyExportFailed => '备份导出失败';

	/// zh: '剩余空间不足，无法生成备份。请释放空间后重试。'
	String get legacySpaceError => '剩余空间不足，无法生成备份。请释放空间后重试。';

	/// zh: '「{name}」超过备份格式的 4 GiB 限制，请手动另存该文件。'
	String legacyLargeFile({required Object name}) => '「${name}」超过备份格式的 4 GiB 限制，请手动另存该文件。';

	/// zh: '无法读取源文件或写入备份。请检查设备存储后重试。'
	String get legacyExportError => '无法读取源文件或写入备份。请检查设备存储后重试。';

	/// zh: '未能分享备份，请重试。'
	String get legacyShareFailed => '未能分享备份，请重试。';

	/// zh: '无法打开版本下载页。'
	String get legacyOpenFailed => '无法打开版本下载页。';

	/// zh: '未能完成本机数据检查'
	String get legacyProbeFailed => '未能完成本机数据检查';

	/// zh: '请重试以检查数据并继续启动应用。'
	String get legacyProbeNote => '请重试以检查数据并继续启动应用。';

	/// zh: '确认放弃旧数据'
	String get legacyAbandonConfirm => '确认放弃旧数据';

	/// zh: '备份尚未确认保存到应用外。放弃后，旧日记将无法通过本应用找回。'
	String get legacyAbandonWarning => '备份尚未确认保存到应用外。放弃后，旧日记将无法通过本应用找回。';

	/// zh: '备份已保存。确定放弃旧日记并继续使用应用吗？'
	String get legacyAbandonSaved => '备份已保存。确定放弃旧日记并继续使用应用吗？';

	/// zh: '我了解'
	String get legacyUnderstand => '我了解';

	/// zh: '日记格式转换'
	String get stepEditor => '日记格式转换';

	/// zh: '旧格式正文转换为新编辑器格式，转换前自动备份原文'
	String get stepEditorDesc => '旧格式正文转换为新编辑器格式，转换前自动备份原文';

	/// zh: '新版编辑器需要把日记升级到新格式，完成后才能继续使用。'
	String get contentIntro => '新版编辑器需要把日记升级到新格式，完成后才能继续使用。';

	/// zh: '日记格式升级'
	String get stepContent => '日记格式升级';

	/// zh: '升级到新版编辑器格式，升级前自动备份全部日记'
	String get stepContentDesc => '升级到新版编辑器格式，升级前自动备份全部日记';

	/// zh: '全部日记已升级到新格式'
	String get contentDoneSubtitle => '全部日记已升级到新格式';

	/// zh: '开始迁移'
	String get start => '开始迁移';

	/// zh: '退出应用'
	String get exit => '退出应用';

	/// zh: '迁移过程中请勿退出应用；迁移成功前不会删除任何旧数据'
	String get landingNote => '迁移过程中请勿退出应用；迁移成功前不会删除任何旧数据';

	/// zh: '正在迁移数据'
	String get runningTitle => '正在迁移数据';

	/// zh: '请保持应用在前台，不要关闭应用'
	String get runningSubtitle => '请保持应用在前台，不要关闭应用';

	/// zh: '完成'
	String get stageDone => _root.common.done;

	/// zh: '未开始'
	String get stagePending => '未开始';

	/// zh: '失败'
	String get stageFailed => '失败';

	/// zh: '{count} 篇失败'
	String stageFailedCount({required Object count}) => '${count} 篇失败';

	/// zh: '迁移成功前不会删除任何旧数据'
	String get dataSafeNote => '迁移成功前不会删除任何旧数据';

	/// zh: '部分数据迁移失败'
	String get failedTitle => '部分数据迁移失败';

	/// zh: '(other) {{count} 篇日记迁移失败，其余已完成。原文已自动备份，重试不会丢失数据。}'
	String failedSubtitle({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '${count} 篇日记迁移失败，其余已完成。原文已自动备份，重试不会丢失数据。',
	);

	/// zh: '迁移出错'
	String get errorTitle => '迁移出错';

	/// zh: '迁移过程中出现错误。原文已自动备份，重试不会丢失数据。'
	String get errorSubtitle => '迁移过程中出现错误。原文已自动备份，重试不会丢失数据。';

	/// zh: '重试'
	String get retry => _root.common.retry;

	/// zh: '分享失败日志'
	String get shareLog => '分享失败日志';

	/// zh: '日志仅包含错误信息，不含日记内容；迁移成功前不会删除任何旧数据'
	String get failedNote => '日志仅包含错误信息，不含日记内容；迁移成功前不会删除任何旧数据';

	/// zh: '迁移完成'
	String get doneTitle => '迁移完成';

	/// zh: '日记'
	String get summaryDiaries => '日记';

	/// zh: '{count} 篇'
	String summaryDiariesCount({required Object count}) => '${count} 篇';

	/// zh: '分类'
	String get summaryCategories => '分类';

	/// zh: '{count} 个'
	String summaryCategoriesCount({required Object count}) => '${count} 个';

	/// zh: '开始使用'
	String get enter => '开始使用';

	/// zh: '正在将日记升级到新版编辑器格式，请保持应用开启，不要退出'
	String get desktopIntro => '正在将日记升级到新版编辑器格式，请保持应用开启，不要退出';

	/// zh: '已自动备份原文并转换全部旧格式正文'
	String get converted => '已自动备份原文并转换全部旧格式正文';

	/// zh: '正在升级富文本结构与搜索索引…'
	String get upgrading => '正在升级富文本结构与搜索索引…';

	/// zh: '校验数据并启动'
	String get verify => '校验数据并启动';

	/// zh: '核对条目总数并恢复主窗口'
	String get verifyDetail => '核对条目总数并恢复主窗口';

	/// zh: '等待中'
	String get waiting => '等待中';

	/// zh: '迁移成功前不会删除任何旧数据；如意外中断，下次打开会自动续传'
	String get desktopNote => '迁移成功前不会删除任何旧数据；如意外中断，下次打开会自动续传';
}

// Path: picker
class Translations$picker$zh {
	Translations$picker$zh.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// zh: '最近'
	String get recentAlbum => '最近';

	/// zh: '完成'
	String get done => _root.common.done;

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

// Path: reminder
class Translations$reminder$zh {
	Translations$reminder$zh.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// zh: '写日记提醒'
	String get title => '写日记提醒';

	/// zh: '写日记提醒'
	String get channelName => '写日记提醒';

	late final Translations$reminder$copy$zh copy = Translations$reminder$copy$zh.internal(_root);

	/// zh: '通知未开启'
	String get notificationsOff => '通知未开启';

	/// zh: '开启通知后，才能收到写日记提醒。'
	String get notificationsOffHint => '开启通知后，才能收到写日记提醒。';

	/// zh: '开启'
	String get enableNotifications => '开启';

	/// zh: '提醒写日记'
	String get enable => '提醒写日记';

	/// zh: '已关闭'
	String get off => '已关闭';

	/// zh: '没有启用的提醒时间'
	String get noEnabledTimes => '没有启用的提醒时间';

	/// zh: '添加提醒时间'
	String get addFirst => '添加提醒时间';

	/// zh: '下次提醒：{day} {time}'
	String next({required Object day, required Object time}) => '下次提醒：${day} ${time}';

	/// zh: '今天'
	String get today => _root.common.today;

	/// zh: '明天'
	String get tomorrow => '明天';

	/// zh: '提醒时间'
	String get times => '提醒时间';

	/// zh: '添加时间'
	String get add => '添加时间';

	/// zh: '每天'
	String get everyDay => '每天';

	/// zh: '工作日'
	String get workdays => '工作日';

	/// zh: '周末'
	String get weekend => '周末';

	List<String> get weekdays => [
		'周一',
		'周二',
		'周三',
		'周四',
		'周五',
		'周六',
		'周日',
	];
	List<String> get weekdayShort => [
		'一',
		'二',
		'三',
		'四',
		'五',
		'六',
		'日',
	];

	/// zh: '、'
	String get daySeparator => _root.common.listSep;

	/// zh: '通知'
	String get notifications => '通知';

	/// zh: '点按通知时'
	String get tapAction => '点按通知时';

	/// zh: '打开应用'
	String get openApp => '打开应用';

	/// zh: '新建日记'
	String get newDiary => '新建日记';

	/// zh: '发送测试通知'
	String get test => '发送测试通知';

	/// zh: '测试通知已发送'
	String get testSent => '测试通知已发送';

	/// zh: '通知设置'
	String get notificationSettings => '通知设置';

	/// zh: '部分安卓手机需在系统设置中允许自启动，才能按时收到提醒。'
	String get autostartHint => '部分安卓手机需在系统设置中允许自启动，才能按时收到提醒。';

	/// zh: '在 Windows 上，提醒仅在应用运行或最小化到系统托盘时触发。'
	String get windowsRunningHint => '在 Windows 上，提醒仅在应用运行或最小化到系统托盘时触发。';

	/// zh: '新建提醒'
	String get create => '新建提醒';

	/// zh: '编辑提醒'
	String get edit => '编辑提醒';

	/// zh: '删除提醒'
	String get delete => '删除提醒';

	/// zh: '删除这条提醒？'
	String get deleteMessage => '删除这条提醒？';

	/// zh: '重复'
	String get repeat => '重复';

	/// zh: '开启通知'
	String get primerTitle => '开启通知';

	/// zh: '开启后，会在你设定的时间提醒你写日记。'
	String get primerMessage => '开启后，会在你设定的时间提醒你写日记。';

	/// zh: '暂不'
	String get notNow => '暂不';

	/// zh: '继续'
	String get continueAction => '继续';

	/// zh: '在系统设置中开启通知。'
	String get settingsMessage => '在系统设置中开启通知。';

	/// zh: '打开设置'
	String get openSettings => '打开设置';

	/// zh: '操作失败，请重试'
	String get failed => '操作失败，请重试';

	/// zh: '提醒'
	String get sectionTitle => '提醒';

	/// zh: '已开启 {count} 个提醒'
	String enabledTimes({required Object count}) => '已开启 ${count} 个提醒';

	/// zh: '尚未设置提醒时间'
	String get noTimes => '尚未设置提醒时间';

	/// zh: '发送'
	String get testNow => '发送';

	/// zh: '时间'
	String get timeLabel => '时间';
}

// Path: share
class Translations$share$zh {
	Translations$share$zh.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// zh: '分享这篇日记'
	String get sheetTitle => '分享这篇日记';

	/// zh: '长图 · 可存相册'
	String get optionImageSubtitle => '长图 · 可存相册';

	/// zh: '纯文本 + 素材'
	String get optionMarkdownSubtitle => '纯文本 + 素材';

	/// zh: '可继续编辑'
	String get optionDocxSubtitle => '可继续编辑';

	/// zh: '排版固定'
	String get optionPdfSubtitle => '排版固定';

	/// zh: '排版固定 · 需先选字体'
	String get optionPdfNeedFont => '排版固定 · 需先选字体';

	/// zh: '图片预览'
	String get previewTitle => '图片预览';

	/// zh: '样张 · 第一篇'
	String get previewSampleTitle => '样张 · 第一篇';

	/// zh: '正在生成…'
	String get rendering => '正在生成…';

	/// zh: '生成失败：{error}'
	String renderFailed({required Object error}) => '生成失败：${error}';

	/// zh: '没有可分享的日记'
	String get empty => '没有可分享的日记';

	/// zh: '保存到相册'
	String get saveToAlbum => '保存到相册';

	/// zh: '分享'
	String get share => '分享';

	/// zh: '已保存到相册'
	String get savedToAlbum => '已保存到相册';

	/// zh: '(other) {已保存 {count} 张到相册}'
	String savedToAlbumCount({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '已保存 ${count} 张到相册',
	);

	/// zh: '保存失败，检查相册权限'
	String get saveToAlbumFailed => '保存失败，检查相册权限';

	/// zh: '来自 Moodiary 的分享'
	String get subject => '来自 Moodiary 的分享';

	/// zh: '正在生成 {format}…'
	String generating({required Object format}) => '正在生成 ${format}…';
}

// Path: storage
class Translations$storage$zh {
	Translations$storage$zh.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// zh: '存储空间'
	String get title => '存储空间';

	/// zh: '已用空间'
	String get used => '已用空间';

	/// zh: '可释放'
	String get reclaimable => '可释放';

	/// zh: '媒体'
	String get media => _root.common.media;

	/// zh: '缓存'
	String get cache => '缓存';

	/// zh: '日记数据'
	String get database => '日记数据';

	/// zh: '本地模型'
	String get model => '本地模型';

	/// zh: '其他'
	String get other => _root.common.other;

	/// zh: '字体'
	String get font => '字体';

	/// zh: '文件'
	String get file => '文件';

	/// zh: '建议清理'
	String get recommended => '建议清理';

	/// zh: '谨慎清理'
	String get careful => '谨慎清理';

	/// zh: '未使用的媒体'
	String get unusedMedia => '未使用的媒体';

	/// zh: '旧版数据库备份'
	String get legacy => '旧版数据库备份';

	/// zh: '删除后无法恢复'
	String get irreversible => '删除后无法恢复';

	/// zh: '统计中'
	String get counting => '统计中';

	/// zh: '正在统计 · {area}'
	String scanning({required Object area}) => '正在统计 · ${area}';

	/// zh: '(other) {{count} 个文件}'
	String fileCount({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '${count} 个文件',
	);

	/// zh: '统计完成'
	String get complete => '统计完成';

	/// zh: '可清理 {size}'
	String cleanable({required Object size}) => '可清理 ${size}';

	/// zh: '清理 {size}'
	String clean({required Object size}) => '清理 ${size}';

	/// zh: '未选择'
	String get nothingSelected => '未选择';

	/// zh: '无需清理'
	String get allClean => '无需清理';

	/// zh: '已释放 {size}'
	String freed({required Object size}) => '已释放 ${size}';

	/// zh: '(other) {清理 {count} 项？}'
	String confirmTitle({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '清理 ${count} 项？',
	);

	/// zh: '合计'
	String get total => '合计';

	/// zh: '{names}删除后无法恢复'
	String warning({required Object names}) => '${names}删除后无法恢复';

	/// zh: '取消'
	String get cancel => _root.common.cancel;

	/// zh: '清理'
	String get confirm => '清理';

	/// zh: '同步中'
	String get syncing => '同步中';

	/// zh: '统计失败'
	String get failed => '统计失败';

	/// zh: '重试'
	String get retry => _root.common.retry;

	/// zh: '清理失败，请重试'
	String get cleanFailed => '清理失败，请重试';

	/// zh: '、'
	String get listSeparator => _root.common.listSep;

	/// zh: '在访达中显示'
	String get showInFinder => '在访达中显示';

	/// zh: '在文件资源管理器中显示'
	String get showInExplorer => '在文件资源管理器中显示';

	/// zh: '数据目录：{path}'
	String dataDirectory({required Object path}) => '数据目录：${path}';

	/// zh: '已扫描 {count} 个文件'
	String scanFiles({required Object count}) => '已扫描 ${count} 个文件';

	/// zh: '正在扫描本机数据目录，完成后可选择清理项'
	String get scanPending => '正在扫描本机数据目录，完成后可选择清理项';

	/// zh: '正在核对媒体引用…'
	String get checkMedia => '正在核对媒体引用…';

	/// zh: '已选 {count} 项 · 预计释放 {size}'
	String selectedSummary({required Object count, required Object size}) => '已选 ${count} 项 · 预计释放 ${size}';
}

// Path: sync
class Translations$sync$zh {
	Translations$sync$zh.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// zh: '此云端需要更新版本'
	String get cloudUpdate => '此云端需要更新版本';

	/// zh: '此云端需要恢复密钥，请升级应用'
	String get cloudRecovery => '此云端需要恢复密钥，请升级应用';

	/// zh: '云端加密格式需要升级'
	String get cloudLegacy => '云端加密格式需要升级';

	/// zh: '另一台设备可能正在升级云端，停止后可接手续传。'
	String get cloudUpgrade => '另一台设备可能正在升级云端，停止后可接手续传。';

	/// zh: '(other) {云端重置未完成，剩余 {count} 个文件}'
	String cloudWipe({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '云端重置未完成，剩余 ${count} 个文件',
	);

	/// zh: '云端索引丢失，重置后由本机重新上传'
	String get cloudMissing => '云端索引丢失，重置后由本机重新上传';

	/// zh: '云端状态无法验证'
	String get cloudInvalid => '云端状态无法验证';

	/// zh: '加密状态不确定，请继续开启或完成关闭'
	String get cloudAmbiguous => '加密状态不确定，请继续开启或完成关闭';

	/// zh: '继续开启加密'
	String get cloudEnable => '继续开启加密';

	/// zh: '完成关闭加密'
	String get cloudDisable => '完成关闭加密';

	/// zh: '云端由另一把密钥加密，同步已暂停。'
	String get cloudConflictMessage => '云端由另一把密钥加密，同步已暂停。';

	/// zh: '云端缺少密钥文件，重置后由本机重新上传。'
	String get cloudMissingKeyMessage => '云端缺少密钥文件，重置后由本机重新上传。';

	/// zh: '本机已开启加密，但云端数据是明文。'
	String get cloudDowngradeMessage => '本机已开启加密，但云端数据是明文。';

	/// zh: '加密状态不确定'
	String get cloudAmbiguousTitle => '加密状态不确定';

	/// zh: '上次开启或关闭加密没有完成。'
	String get cloudAmbiguousMessage => '上次开启或关闭加密没有完成。';

	/// zh: '开启加密未完成'
	String get cloudEnableTitle => '开启加密未完成';

	/// zh: '部分文件仍是明文，同步已暂停。'
	String get cloudEnableMessage => '部分文件仍是明文，同步已暂停。';

	/// zh: '关闭加密未完成'
	String get cloudDisableTitle => '关闭加密未完成';

	/// zh: '部分文件仍是密文，同步已暂停。'
	String get cloudDisableMessage => '部分文件仍是密文，同步已暂停。';

	/// zh: '请先输入加密密码解锁。'
	String get cloudUnlockFirst => '请先输入加密密码解锁。';

	/// zh: '升级后才能继续同步。'
	String get cloudLegacyMessage => '升级后才能继续同步。';

	/// zh: '输入加密密码后即可升级。'
	String get cloudLegacyUnlock => '输入加密密码后即可升级。';

	/// zh: '重置后由本机重新上传。'
	String get cloudUploadAgain => '重置后由本机重新上传。';

	/// zh: '升级未完成'
	String get cloudUpgradeTitle => '升级未完成';

	/// zh: '云端重置未完成'
	String get cloudWipeTitle => '云端重置未完成';

	/// zh: '剩余 {count} 个文件未清空。'
	String cloudWipeRemaining({required Object count}) => '剩余 ${count} 个文件未清空。';

	/// zh: '云端索引丢失'
	String get cloudMissingTitle => '云端索引丢失';

	/// zh: '云端清单已损坏'
	String get cloudCorruptTitle => '云端清单已损坏';

	/// zh: '同步已中止以防数据丢失，重置后由本机重新上传。'
	String get cloudCorruptMessage => '同步已中止以防数据丢失，重置后由本机重新上传。';

	/// zh: '需要更新应用'
	String get cloudUpdateTitle => '需要更新应用';

	/// zh: '此云端由更新版本写入，请更新应用后再同步。'
	String get cloudUpdateMessage => '此云端由更新版本写入，请更新应用后再同步。';

	/// zh: '此云端需要恢复密钥，请更新应用。'
	String get cloudRecoveryMessage => '此云端需要恢复密钥，请更新应用。';

	/// zh: '其他设备解锁时需要这个密码。'
	String get cloudWrapMessage => '其他设备解锁时需要这个密码。';

	/// zh: '处理'
	String get cloudResolve => '处理';

	/// zh: '完成关闭'
	String get cloudFinishDisable => '完成关闭';

	/// zh: '继续开启'
	String get cloudResumeEnable => '继续开启';

	/// zh: '重置'
	String get cloudReset => _root.common.reset;

	/// zh: '设置'
	String get cloudSet => '设置';

	/// zh: '升级'
	String get cloudUpgradeAction => '升级';

	/// zh: '升级云端加密'
	String get cloudUpgradeIntro => '升级云端加密';

	/// zh: '{failed} 个文件处理失败，同步已暂停。'
	String cloudPartial({required Object failed}) => '${failed} 个文件处理失败，同步已暂停。';

	/// zh: '正在处理…'
	String get cloudBusy => '正在处理…';

	/// zh: '需要处理'
	String get cloudNeedsAction => '需要处理';

	/// zh: '清空后由本机重新上传，可更换密钥'
	String get cloudResetHint => '清空后由本机重新上传，可更换密钥';

	/// zh: '密码和密钥不变'
	String get cloudLocalHint => '密码和密钥不变';

	/// zh: '设置新密码，旧密码和旧密钥失效'
	String get cloudRotateHint => '设置新密码，旧密码和旧密钥失效';

	/// zh: '清除本机密钥，之后以明文同步'
	String get cloudResetPlainHint => '清除本机密钥，之后以明文同步';

	/// zh: '设置加密密码'
	String get keySetTitle => '设置加密密码';

	/// zh: '其他设备解锁时需要输入这个密码'
	String get keySetSubtitle => '其他设备解锁时需要输入这个密码';

	/// zh: '修改加密密码'
	String get keyChangeTitle => '修改加密密码';

	/// zh: '其他设备下次同步时需要输入新密码'
	String get keyChangeSubtitle => '其他设备下次同步时需要输入新密码';

	/// zh: '确认密码'
	String get keyConfirm => '确认密码';

	/// zh: '两次输入的密码不一致'
	String get keyMismatch => '两次输入的密码不一致';

	/// zh: '无法确认清理结果，可能仍有明文文件'
	String get cloudCleanup => '无法确认清理结果，可能仍有明文文件';

	/// zh: '请先检查所有云端配置'
	String get cloudOptions => '请先检查所有云端配置';

	/// zh: '(other) {有 {count} 项更改待关闭日记后同步}'
	String cloudDeferred({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '有 ${count} 项更改待关闭日记后同步',
	);

	/// zh: '请关闭日记后重新发送'
	String get cloudResend => '请关闭日记后重新发送';

	/// zh: '修改密码只会重新包裹密钥。怀疑密码泄露时，请用「重置云端」并选择更换密钥。'
	String get cloudPassword => '修改密码只会重新包裹密钥。怀疑密码泄露时，请用「重置云端」并选择更换密钥。';

	/// zh: '已设置加密密码'
	String get keySaved => '已设置加密密码';

	/// zh: '不再加密'
	String get cloudResetPlain => '不再加密';

	/// zh: '本机将清除密钥，云端数据保持明文。'
	String get keyLocalOffMessage => '本机将清除密钥，云端数据保持明文。';

	/// zh: '保留本机密钥'
	String get cloudLocal => '保留本机密钥';

	/// zh: '其他设备请更新到新版，否则将停止同步。'
	String get cloudOther => '其他设备请更新到新版，否则将停止同步。';

	/// zh: '(other) {升级会将文件与路径绑定，防止文件被替换。将下载并重新加密 {count} 个文件。建议连接 Wi-Fi、接上电源并保持应用在前台。}'
	String cloudGuide({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '升级会将文件与路径绑定，防止文件被替换。将下载并重新加密 ${count} 个文件。建议连接 Wi-Fi、接上电源并保持应用在前台。',
	);

	/// zh: '开始升级'
	String get cloudStart => '开始升级';

	/// zh: '稍后'
	String get cloudLater => '稍后';

	/// zh: '暂停'
	String get cloudPause => '暂停';

	/// zh: '升级完成'
	String get cloudDone => '升级完成';

	/// zh: '(other) {{count} 个云端文件未通过加密校验}'
	String cloudRejected({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '${count} 个云端文件未通过加密校验',
	);

	/// zh: '请在原设备重新保存，或重置云端。'
	String get cloudSource => '请在原设备重新保存，或重置云端。';

	/// zh: '云端加密状态未知'
	String get cloudUnknown => '云端加密状态未知';

	/// zh: '解锁并使用云端密钥'
	String get cloudAdopt => '解锁并使用云端密钥';

	/// zh: '为本机密钥设置密码'
	String get cloudWrap => '为本机密钥设置密码';

	/// zh: '更换密钥'
	String get cloudRotate => '更换密钥';

	/// zh: '云端数据已变更，请查看最新状态后重试。'
	String get cloudChanged => '云端数据已变更，请查看最新状态后重试。';

	/// zh: '更换密钥后，其他云端会出现密钥冲突。'
	String get cloudRotateWarning => '更换密钥后，其他云端会出现密钥冲突。';

	/// zh: 'WebDAV'
	String get backupSyncWebdav => 'WebDAV';

	/// zh: '未配置'
	String get backupSyncWebdavNoOption => _root.common.notConfigured;

	/// zh: '已配置'
	String get backupSyncWebdavOption => _root.common.configured;

	/// zh: '服务器地址'
	String get webdavOptionServer => '服务器地址';

	/// zh: '用户名'
	String get webdavOptionUsername => '用户名';

	/// zh: '密码'
	String get webdavOptionPassword => '密码';

	/// zh: 'S3 / MinIO'
	String get backupSyncS3 => 'S3 / MinIO';

	/// zh: 'Endpoint'
	String get s3OptionEndpoint => 'Endpoint';

	/// zh: 'Region'
	String get s3OptionRegion => 'Region';

	/// zh: 'Bucket'
	String get s3OptionBucket => 'Bucket';

	/// zh: 'Access Key'
	String get s3OptionAccessKey => 'Access Key';

	/// zh: 'Secret Key'
	String get s3OptionSecretKey => 'Secret Key';

	/// zh: '使用 HTTPS'
	String get s3OptionUseSsl => '使用 HTTPS';

	/// zh: '连接'
	String get sectionConnection => '连接';

	/// zh: '凭证'
	String get sectionCredentials => '凭证';

	/// zh: '选项'
	String get sectionOptions => '选项';

	/// zh: '清除配置'
	String get configClear => '清除配置';

	/// zh: '清除配置？'
	String get configClearConfirmTitle => '清除配置？';

	/// zh: '清除后将停止与该后端同步，本地日记不受影响。'
	String get configClearConfirmMessage => '清除后将停止与该后端同步，本地日记不受影响。';

	/// zh: '已清除配置'
	String get configCleared => '已清除配置';

	/// zh: '{field: String}不能为空'
	String fieldRequired({required String field}) => '${field}不能为空';

	/// zh: '可留空'
	String get fieldOptional => '可留空';

	/// zh: '地址格式不正确'
	String get fieldInvalidUrl => '地址格式不正确';

	/// zh: '备份与同步'
	String get pageTitle => '备份与同步';

	/// zh: '云端同步'
	String get cloudSection => '云端同步';

	/// zh: '同步方式'
	String get method => '同步方式';

	/// zh: '{name} 配置'
	String methodConfig({required Object name}) => '${name} 配置';

	/// zh: '未配置（点击设置）'
	String get notConfiguredTap => '未配置（点击设置）';

	/// zh: '测试连接'
	String get testConnection => '测试连接';

	/// zh: '测试'
	String get test => '测试';

	/// zh: '连接成功'
	String get connectOk => '连接成功';

	/// zh: '连接失败：{error}'
	String connectFailed({required Object error}) => '连接失败：${error}';

	/// zh: '完成：{message}'
	String doneToast({required Object message}) => '完成：${message}';

	/// zh: '失败：{message}'
	String failedToast({required Object message}) => '失败：${message}';

	/// zh: '正在停止…'
	String get stopping => '正在停止…';

	/// zh: '停止同步'
	String get stop => '停止同步';

	/// zh: '等待当前条目完成后收尾'
	String get stoppingSubtitle => '等待当前条目完成后收尾';

	/// zh: '正在后台同步，点击停止'
	String get stopSubtitle => '正在后台同步，点击停止';

	/// zh: '将在当前条目完成后停止'
	String get willStop => '将在当前条目完成后停止';

	/// zh: '立即同步'
	String get syncNow => '立即同步';

	/// zh: '上次同步：{time}'
	String lastSync({required Object time}) => '上次同步：${time}';

	/// zh: '尚未同步'
	String get neverSynced => '尚未同步';

	/// zh: '同步日志'
	String get logEntry => '同步日志';

	/// zh: '按日期查看同步事件'
	String get logEntrySubtitle => '按日期查看同步事件';

	/// zh: '局域网同步'
	String get lanSection => '局域网同步';

	/// zh: '发送'
	String get lanSend => '发送';

	/// zh: '发送日记到同一 Wi-Fi 下的设备'
	String get lanSendSubtitle => '发送日记到同一 Wi-Fi 下的设备';

	/// zh: '接收'
	String get lanReceive => '接收';

	/// zh: '等待其他设备发送到本机'
	String get lanReceiveSubtitle => '等待其他设备发送到本机';

	/// zh: '加密'
	String get encryptionSection => '加密';

	/// zh: '自动同步'
	String get autoSection => '自动同步';

	/// zh: '自动同步'
	String get autoSync => '自动同步';

	/// zh: '修改后自动上传，并定时检查其他设备的变更'
	String get autoSyncSubtitle => '修改后自动上传，并定时检查其他设备的变更';

	/// zh: '检查间隔'
	String get pollInterval => '检查间隔';

	/// zh: '每隔此时间在后台拉取其他设备的变更'
	String get pollIntervalSubtitle => '每隔此时间在后台拉取其他设备的变更';

	/// zh: '每隔此时间在后台跑一次双向同步。间隔越短，与其他设备的变更同步越及时；但每次轮询都会抢占远端锁、读取清单并发起网络请求 —— 间隔过短会显著增加流量与耗电，还可能触发 WebDAV / S3 服务端限流甚至临时封禁。建议不低于 30 秒。'
	String get pollIntervalNote => '每隔此时间在后台跑一次双向同步。间隔越短，与其他设备的变更同步越及时；但每次轮询都会抢占远端锁、读取清单并发起网络请求 —— 间隔过短会显著增加流量与耗电，还可能触发 WebDAV / S3 服务端限流甚至临时封禁。建议不低于 30 秒。';

	/// zh: '网络'
	String get networkSection => '网络';

	/// zh: '并发请求数'
	String get concurrency => '并发请求数';

	/// zh: '(other) {{count} 个请求}'
	String requestCount({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '${count} 个请求',
	);

	/// zh: '同步时同时进行的网络请求上限，弱网或服务端限流时调小'
	String get concurrencySubtitle => '同步时同时进行的网络请求上限，弱网或服务端限流时调小';

	/// zh: '默认 8。值越大同步越快，但可能触发 WebDAV / S3 服务端限流或连接拒绝。'
	String get concurrencyNote => '默认 8。值越大同步越快，但可能触发 WebDAV / S3 服务端限流或连接拒绝。';

	/// zh: '{count} 秒'
	String seconds({required Object count}) => '${count} 秒';

	/// zh: '{count} 分钟'
	String minutes({required Object count}) => '${count} 分钟';

	/// zh: '{minutes} 分 {seconds} 秒'
	String minutesSeconds({required Object minutes, required Object seconds}) => '${minutes} 分 ${seconds} 秒';

	/// zh: '今天'
	String get logToday => _root.common.today;

	/// zh: '（今天）'
	String get logTodaySuffix => '（今天）';

	/// zh: '清空日志'
	String get logClear => '清空日志';

	/// zh: '将删除内存中的事件流和按天滚动的所有 jsonl 文件，操作不可恢复。'
	String get logClearMessage => '将删除内存中的事件流和按天滚动的所有 jsonl 文件，操作不可恢复。';

	/// zh: '(other) {{count} 条}'
	String logEventCount({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '${count} 条',
	);

	/// zh: '该日期暂无同步事件'
	String get logEmpty => '该日期暂无同步事件';

	/// zh: '{kind} · {count} 条'
	String logGroupCount({required Object kind, required Object count}) => '${kind} · ${count} 条';

	/// zh: '事件详情'
	String get logDetail => '事件详情';

	/// zh: '复制'
	String get logCopy => _root.common.copy;

	/// zh: '同步开始'
	String get kindSyncStart => '同步开始';

	/// zh: '同步结束'
	String get kindSyncEnd => '同步结束';

	/// zh: '读取清单'
	String get kindManifestRead => '读取清单';

	/// zh: '写回清单'
	String get kindManifestWrite => '写回清单';

	/// zh: '上传日记'
	String get kindDiaryUpload => '上传日记';

	/// zh: '下载日记'
	String get kindDiaryDownload => '下载日记';

	/// zh: '跳过日记'
	String get kindDiarySkip => '跳过日记';

	/// zh: '推送日记删除'
	String get kindDiaryTombstonePush => '推送日记删除';

	/// zh: '同步日记删除'
	String get kindDiaryTombstonePull => '同步日记删除';

	/// zh: '上传分类'
	String get kindCategoryUpload => '上传分类';

	/// zh: '上传标签'
	String get kindTagUpload => '上传标签';

	/// zh: '下载分类'
	String get kindCategoryDownload => '下载分类';

	/// zh: '下载标签'
	String get kindTagDownload => '下载标签';

	/// zh: '跳过分类'
	String get kindCategorySkip => '跳过分类';

	/// zh: '跳过标签'
	String get kindTagSkip => '跳过标签';

	/// zh: '推送分类删除'
	String get kindCategoryTombstonePush => '推送分类删除';

	/// zh: '同步分类删除'
	String get kindCategoryTombstonePull => '同步分类删除';

	/// zh: '上传地点'
	String get kindPlaceUpload => '上传地点';

	/// zh: '下载地点'
	String get kindPlaceDownload => '下载地点';

	/// zh: '跳过地点'
	String get kindPlaceSkip => '跳过地点';

	/// zh: '推送地点删除'
	String get kindPlaceTombstonePush => '推送地点删除';

	/// zh: '同步地点删除'
	String get kindPlaceTombstonePull => '同步地点删除';

	/// zh: '上传媒体'
	String get kindMediaUpload => '上传媒体';

	/// zh: '下载媒体'
	String get kindMediaDownload => '下载媒体';

	/// zh: '跳过媒体'
	String get kindMediaSkip => '跳过媒体';

	/// zh: '删除媒体'
	String get kindMediaDelete => '删除媒体';

	/// zh: '获取同步锁'
	String get kindLockAcquire => '获取同步锁';

	/// zh: '释放同步锁'
	String get kindLockRelease => '释放同步锁';

	/// zh: '上传密钥文件'
	String get kindKeyfileUpload => '上传密钥文件';

	/// zh: '云端密钥冲突'
	String get kindKeyConflict => '云端密钥冲突';

	/// zh: '重新加密'
	String get kindReCipher => '重新加密';

	/// zh: '错误'
	String get kindError => '错误';

	/// zh: '拉取'
	String get directionPull => '拉取';

	/// zh: '推送'
	String get directionPush => '推送';

	/// zh: '恢复'
	String get directionRestore => '恢复';

	/// zh: '重新加密'
	String get directionReCipher => '重新加密';

	/// zh: '已是最新'
	String get reasonUpToDate => '已是最新';

	/// zh: '远端有更新的编辑'
	String get reasonRemoteNewer => '远端有更新的编辑';

	/// zh: '本地有更新的编辑'
	String get reasonLocalNewer => '本地有更新的编辑';

	/// zh: '日记打开中'
	String get reasonOpenDiary => '日记打开中';

	/// zh: '本地文件缺失'
	String get reasonLocalMissing => '本地文件缺失';

	/// zh: '远端状态未知'
	String get reasonProbeFailed => '远端状态未知';

	/// zh: '远端已存在'
	String get reasonRemoteExists => '远端已存在';

	/// zh: '本地已存在'
	String get reasonLocalExists => '本地已存在';

	/// zh: '远端缺失'
	String get reasonRemoteMissing => '远端缺失';

	/// zh: '接管本机残留锁'
	String get reasonTakeover => '接管本机残留锁';

	/// zh: '清除过期锁'
	String get reasonExpiredLock => '清除过期锁';

	/// zh: '条件写已验证'
	String get reasonCasVerified => '条件写已验证';

	/// zh: '服务器不支持条件写'
	String get reasonCasUnsupported => '服务器不支持条件写';

	/// zh: '续租失败'
	String get reasonRenewFailed => '续租失败';

	/// zh: '释放失败'
	String get reasonReleaseFailed => '释放失败';

	/// zh: '远端对象格式异常'
	String get reasonDecodeFailed => '远端对象格式异常';

	/// zh: '无法识别的删除记录'
	String get reasonUnknownTombstone => '无法识别的删除记录';

	/// zh: '已停止'
	String get reasonStopped => '已停止';

	/// zh: '异常中止'
	String get reasonAborted => '异常中止';

	/// zh: '同步状态'
	String get statusTitle => '同步状态';

	/// zh: '已加密'
	String get encrypted => '已加密';

	/// zh: '未加密'
	String get notEncrypted => '未加密';

	/// zh: '同步失败'
	String get statusFailed => '同步失败';

	/// zh: '未配置同步后端'
	String get statusNoBackend => '未配置同步后端';

	/// zh: '去「备份与同步」填一个'
	String get statusNoBackendDetail => '去「备份与同步」填一个';

	/// zh: '已同步'
	String get statusSynced => '已同步';

	/// zh: '尚未同步'
	String get statusNever => '尚未同步';

	/// zh: '日记'
	String get rowDiary => '日记';

	/// zh: '分类'
	String get rowCategory => '分类';

	/// zh: '标签'
	String get rowTag => '标签';

	/// zh: '媒体'
	String get rowMedia => _root.common.media;

	/// zh: '正在同步'
	String get statusRunning => '正在同步';

	/// zh: '传输全程加密'
	String get lanTransferEncrypted => '传输全程加密';

	/// zh: '局域网发送'
	String get lanSendTitle => '局域网发送';

	/// zh: '只发送对方缺少的内容，按最后修改时间自动合并，重复发送不会产生重复数据。'
	String get lanSendIntro => '只发送对方缺少的内容，按最后修改时间自动合并，重复发送不会产生重复数据。';

	/// zh: '附近的设备'
	String get lanNearbyDevices => '附近的设备';

	/// zh: '版本不兼容 · 对方 {version}'
	String lanPeerIncompatible({required Object version}) => '版本不兼容 · 对方 ${version}';

	/// zh: '接收方地址'
	String get lanReceiverAddress => '接收方地址';

	/// zh: '选择上方设备后自动填写'
	String get lanAddressHint => '选择上方设备后自动填写';

	/// zh: '配对码'
	String get lanPin => '配对码';

	/// zh: '输入接收页显示的 6 位数字'
	String get lanPinHint => '输入接收页显示的 6 位数字';

	/// zh: '发送'
	String get lanSendAction => '发送';

	/// zh: '地址格式不正确'
	String get lanBadAddress => '地址格式不正确';

	/// zh: '正在搜索，请在接收设备上打开「接收」页'
	String get lanSearching => '正在搜索，请在接收设备上打开「接收」页';

	/// zh: '正在连接…'
	String get lanConnecting => '正在连接…';

	/// zh: '正在准备数据…'
	String get lanPacking => '正在准备数据…';

	/// zh: '正在发送'
	String get lanUploading => '正在发送';

	/// zh: '等待对方保存…'
	String get lanApplying => '等待对方保存…';

	/// zh: '对方已是最新，无需发送'
	String get lanSendUpToDate => '对方已是最新，无需发送';

	/// zh: '发送完成，对方已是最新'
	String get lanSendCompletedUpToDate => '发送完成，对方已是最新';

	/// zh: '发送完成：{diaries} · {categories} · {tags}'
	String lanSendCompleted({required Object diaries, required Object categories, required Object tags}) => '发送完成：${diaries} · ${categories} · ${tags}';

	/// zh: '(other) {日记 {count} 条}'
	String lanSentDiaries({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '日记 ${count} 条',
	);

	/// zh: '(other) {分类 {count} 条}'
	String lanSentCategories({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '分类 ${count} 条',
	);

	/// zh: '(other) {标签 {count} 条}'
	String lanSentTags({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '标签 ${count} 条',
	);

	/// zh: '；'
	String get lanSendDetailsSeparator => '；';

	/// zh: '{base}（{details}）'
	String lanSendCompletedWithDetails({required Object base, required Object details}) => '${base}（${details}）';

	/// zh: '局域网接收'
	String get lanReceiveTitle => '局域网接收';

	/// zh: '无法启动接收：{error}'
	String lanStartFailed({required Object error}) => '无法启动接收：${error}';

	/// zh: '配对码已复制'
	String get lanPinCopied => '配对码已复制';

	/// zh: '在发送设备上输入 · 轻点复制'
	String get lanPinHelp => '在发送设备上输入 · 轻点复制';

	/// zh: '地址已复制'
	String get lanAddressCopied => '地址已复制';

	/// zh: '内容已是最新，没有变更'
	String get lanUpToDate => '内容已是最新，没有变更';

	/// zh: '(other) {日记 {diary} 条}'
	String lanReceivedDiaries({required num diary}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(diary,
		other: '日记 ${diary} 条',
	);

	/// zh: '(other) {分类 {category} 条}'
	String lanReceivedCategories({required num category}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(category,
		other: '分类 ${category} 条',
	);

	/// zh: '(other) {标签 {tag} 条}'
	String lanReceivedTags({required num tag}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(tag,
		other: '标签 ${tag} 条',
	);

	/// zh: '(other) {日记 {diary} 条} · (other) {分类 {category} 条} · (other) {标签 {tag} 条}'
	String lanReceived({required num diary, required num category, required num tag}) => '${_root.sync.lanReceivedDiaries(diary: diary)} · ${_root.sync.lanReceivedCategories(category: category)} · ${_root.sync.lanReceivedTags(tag: tag)}';

	/// zh: '{base}（{failed} 条失败）'
	String lanReceivedFailed({required Object base, required Object failed}) => '${base}（${failed} 条失败）';

	/// zh: '等待发送方连接…'
	String get lanWaiting => '等待发送方连接…';

	/// zh: '正在接收'
	String get lanReceiving => '正在接收';

	/// zh: '正在保存…'
	String get lanSaving => '正在保存…';

	/// zh: '接收完成'
	String get lanDone => '接收完成';

	/// zh: '部分内容没有收全，请检查存储空间后重新接收；在确认齐全之前不要删除发送方的数据'
	String get lanDonePartialHint => '部分内容没有收全，请检查存储空间后重新接收；在确认齐全之前不要删除发送方的数据';

	/// zh: '可继续接收，配对码不变'
	String get lanDoneHint => '可继续接收，配对码不变';

	/// zh: '接收失败'
	String get lanFailed => '接收失败';

	/// zh: '配对码不变，对方可直接重试'
	String get lanFailedHint => '配对码不变，对方可直接重试';

	/// zh: '本机地址'
	String get lanLocalAddress => '本机地址';

	/// zh: '未连接 Wi-Fi，无法获取本机地址'
	String get lanNoWifi => '未连接 Wi-Fi，无法获取本机地址';

	/// zh: '云端数据已加密'
	String get keyGuardTitle => '云端数据已加密';

	/// zh: '本机密钥与云端不一致，请输入云端的加密密码。'
	String get keyGuardMessageMismatch => '本机密钥与云端不一致，请输入云端的加密密码。';

	/// zh: '输入加密密码以继续同步。'
	String get keyGuardMessage => '输入加密密码以继续同步。';

	/// zh: '加密密码'
	String get keyGuardHint => '加密密码';

	/// zh: '解锁'
	String get keyGuardConfirm => '解锁';

	/// zh: '请输入密码'
	String get keyNeedPassword => '请输入密码';

	/// zh: '已解锁'
	String get keyConfigured => '已解锁';

	/// zh: '端到端加密'
	String get e2eTitle => '端到端加密';

	/// zh: '新密码'
	String get keyNew => '新密码';

	/// zh: '密码已修改'
	String get keyChanged => '密码已修改';

	/// zh: '加密云端数据？'
	String get keyEncryptCloudTitle => '加密云端数据？';

	/// zh: '云端已有的日记、分类与媒体将被加密，密钥由你的密码保护。'
	String get keyEncryptCloudMessage => '云端已有的日记、分类与媒体将被加密，密钥由你的密码保护。';

	/// zh: '继续'
	String get keyContinue => '继续';

	/// zh: '密钥写入云端失败：{error}'
	String keyWriteFailed({required Object error}) => '密钥写入云端失败：${error}';

	/// zh: '加密已开启'
	String get keyEncryptionOn => '加密已开启';

	/// zh: '关闭加密？'
	String get keyDecryptTitle => '关闭加密？';

	/// zh: '云端数据将解密为明文，完成后本机将清除密钥。'
	String get keyDecryptMessage => '云端数据将解密为明文，完成后本机将清除密钥。';

	/// zh: '加密已关闭'
	String get keyEncryptionOff => '加密已关闭';

	/// zh: '正在处理云端数据'
	String get keyProcessing => '正在处理云端数据';

	/// zh: '准备'
	String get keyPreparing => '准备';

	/// zh: '修改密码'
	String get keyChangeAction => '修改密码';

	/// zh: '无法解密云端'
	String get keyMissingTitle => '无法解密云端';

	/// zh: '重置云端'
	String get keyResetAction => '重置云端';

	/// zh: '重置云端？'
	String get keyResetTitle => '重置云端？';

	/// zh: '云端文件将被清空，本机数据不受影响。'
	String get keyResetMessage => '云端文件将被清空，本机数据不受影响。';

	/// zh: '清空并重置'
	String get keyResetConfirm => '清空并重置';

	/// zh: '正在清空云端'
	String get keyWiping => '正在清空云端';

	/// zh: '(other) {已清空 {count} 个文件}'
	String keyWiped({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '已清空 ${count} 个文件',
	);

	/// zh: '(other) {{failed} 个文件未能删除，可稍后再次重置}'
	String keyWipePartial({required num failed}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(failed,
		other: '${failed} 个文件未能删除，可稍后再次重置',
	);

	/// zh: '云端未加密'
	String get keyRemoteDecryptedTitle => '云端未加密';

	/// zh: '重新加密云端'
	String get keyRemoteDecryptedEncrypt => '重新加密云端';

	/// zh: '本机也关闭加密'
	String get keyRemoteDecryptedTurnOff => '本机也关闭加密';

	/// zh: '云端由另一把密钥加密，本机密钥解不开，已中止同步以免覆盖云端密钥文件'
	String get errKeyConflict => '云端由另一把密钥加密，本机密钥解不开，已中止同步以免覆盖云端密钥文件';

	/// zh: '发送方通常会自动发现本机，也可手动输入上方地址。接收期间请保持本页打开。'
	String get lanReceiveHint => '发送方通常会自动发现本机，也可手动输入上方地址。接收期间请保持本页打开。';

	/// zh: '远端密钥文件已损坏（非 JSON 对象）'
	String get errKeyfileCorrupt => '远端密钥文件已损坏（非 JSON 对象）';

	/// zh: '备份格式版本不兼容：数据是 v{remote}，本机支持 v{local}。请用对应版本的客户端处理，不要用当前版本覆盖它'
	String errManifestVersion({required Object remote, required Object local}) => '备份格式版本不兼容：数据是 v${remote}，本机支持 v${local}。请用对应版本的客户端处理，不要用当前版本覆盖它';

	/// zh: '备份清单的 entries 字段已损坏（非对象），已中止以防丢失条目'
	String get errManifestEntriesCorrupt => '备份清单的 entries 字段已损坏（非对象），已中止以防丢失条目';

	/// zh: '文件解密失败：密钥可能不匹配'
	String get errDecryptFailed => '文件解密失败：密钥可能不匹配';

	/// zh: '远端 manifest 已损坏（非 JSON 对象），已中止同步以防丢失远端条目'
	String get errManifestCorrupt => '远端 manifest 已损坏（非 JSON 对象），已中止同步以防丢失远端条目';

	/// zh: 'manifest 写入被其他设备并发覆盖，已中止重新加密'
	String get errManifestRace => 'manifest 写入被其他设备并发覆盖，已中止重新加密';

	/// zh: 'manifest 写入被其他设备并发覆盖，已中止本次推送（本地与远端数据均未被破坏，请重试）'
	String get errManifestRacePush => 'manifest 写入被其他设备并发覆盖，已中止本次推送（本地与远端数据均未被破坏，请重试）';

	/// zh: '本机没有密钥文件（keys.json）缓存，无法初始化加密远端。请在备份与同步中设置加密密码后重试。'
	String get errKeyfileNoLocalCache => '本机没有密钥文件（keys.json）缓存，无法初始化加密远端。请在备份与同步中设置加密密码后重试。';

	/// zh: '媒体名不合法，已跳过该条目：{name}'
	String errMediaNameInvalid({required Object name}) => '媒体名不合法，已跳过该条目：${name}';

	/// zh: '不是有效的 Moodiary 备份文件'
	String get errNotBackup => '不是有效的 Moodiary 备份文件';

	/// zh: '这是 2.7.3 及更早版本的备份，2.10.0 无法导入。请用 2.7.3 导入后升级到 2.9.2 完成迁移。'
	String get errLegacyBackup => '这是 2.7.3 及更早版本的备份，2.10.0 无法导入。请用 2.7.3 导入后升级到 2.9.2 完成迁移。';

	/// zh: '备份文件解析失败：{error}'
	String errBackupParse({required Object error}) => '备份文件解析失败：${error}';

	/// zh: '对方不是 Moodiary 局域网接收端'
	String get errNotReceiver => '对方不是 Moodiary 局域网接收端';

	/// zh: '版本不兼容：发送方 {sender}，接收方 {receiver}。请将两台设备的 Moodiary 升级到同一版本'
	String errVersionMismatchDetail({required Object sender, required Object receiver}) => '版本不兼容：发送方 ${sender}，接收方 ${receiver}。请将两台设备的 Moodiary 升级到同一版本';

	/// zh: '对方设备未在接收，请确认已打开「局域网接收」'
	String get errReceiverOffline => '对方设备未在接收，请确认已打开「局域网接收」';

	/// zh: '请先完成 S3 配置'
	String get errS3Config => '请先完成 S3 配置';

	/// zh: '请先完成 WebDAV 配置'
	String get errWebdavConfig => '请先完成 WebDAV 配置';

	/// zh: '密码不正确，无法解开密钥文件'
	String get errWrongKeyPassword => '密码不正确，无法解开密钥文件';

	/// zh: '密钥派生失败：{error}'
	String errKdf({required Object error}) => '密钥派生失败：${error}';

	/// zh: '另一台设备正在同步，请稍后再试'
	String get errLocked => '另一台设备正在同步，请稍后再试';

	/// zh: '部分媒体文件上传失败，已跳过此日记'
	String get errMediaUpload => '部分媒体文件上传失败，已跳过此日记';

	/// zh: '远端文件已加密，但当前未配置用户密钥'
	String get errNoUserKey => '远端文件已加密，但当前未配置用户密钥';

	/// zh: '读取远端对象失败（{key}）：{error}'
	String errReadRemote({required Object key, required Object error}) => '读取远端对象失败（${key}）：${error}';

	/// zh: '条件创建远端对象失败（{key}）：{error}'
	String errCreateRemote({required Object key, required Object error}) => '条件创建远端对象失败（${key}）：${error}';

	/// zh: '尚未配置同步后端'
	String get errNoBackend => '尚未配置同步后端';

	/// zh: '上传 / 导出中：{backend}'
	String uploading({required Object backend}) => '上传 / 导出中：${backend}';

	/// zh: '下载 / 导入中：{backend}'
	String downloading({required Object backend}) => '下载 / 导入中：${backend}';

	/// zh: '同步中：{backend}'
	String syncing({required Object backend}) => '同步中：${backend}';

	/// zh: '云端同步中：{parts}'
	String pendingSummary({required Object parts}) => '云端同步中：${parts}';

	/// zh: '{count} 篇待下载'
	String pendingNew({required Object count}) => '${count} 篇待下载';

	/// zh: '{count} 篇待更新'
	String pendingUpdate({required Object count}) => '${count} 篇待更新';

	/// zh: '远端为空（尚未上传任何备份）'
	String get warnRemoteEmpty => '远端为空（尚未上传任何备份）';

	/// zh: '(other) {{count} 个条目同步失败已跳过}'
	String warnFailedSkipped({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '${count} 个条目同步失败已跳过',
	);

	/// zh: '(other) {有 {count} 个媒体文件没有下载成功，相关日记的图片/录音可能缺失}'
	String warnMediaFailed({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '有 ${count} 个媒体文件没有下载成功，相关日记的图片/录音可能缺失',
	);

	/// zh: '已手动停止，剩余条目将在下次同步继续'
	String get warnStopped => '已手动停止，剩余条目将在下次同步继续';

	/// zh: '{count} 条失败'
	String warnFailedCount({required Object count}) => '${count} 条失败';

	/// zh: '(other) {日记 {diary}}'
	String reCipherSummaryDiaries({required num diary}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(diary,
		other: '日记 ${diary}',
	);

	/// zh: '(other) {分类 {category}}'
	String reCipherSummaryCategories({required num category}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(category,
		other: '分类 ${category}',
	);

	/// zh: '(other) {标签 {tag}}'
	String reCipherSummaryTags({required num tag}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(tag,
		other: '标签 ${tag}',
	);

	/// zh: '(other) {媒体 {media}}'
	String reCipherSummaryMedia({required num media}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(media,
		other: '媒体 ${media}',
	);

	/// zh: '(other) {日记 {diary}} + (other) {分类 {category}} + (other) {标签 {tag}} + (other) {媒体 {media}}（耗时 {ms}ms）'
	String reCipherSummary({required Object ms, required num diary, required num category, required num tag, required num media}) => '${_root.sync.reCipherSummaryDiaries(diary: diary)} + ${_root.sync.reCipherSummaryCategories(category: category)} + ${_root.sync.reCipherSummaryTags(tag: tag)} + ${_root.sync.reCipherSummaryMedia(media: media)}（耗时 ${ms}ms）';

	/// zh: '(other) {{base} {failed} 个对象失败已跳过}'
	String reCipherFailedSuffix({required num failed, required Object base}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(failed,
		other: '${base}\n${failed} 个对象失败已跳过',
	);

	/// zh: '准备'
	String get stepPrepare => '准备';

	/// zh: '日记 {id}'
	String stepDiary({required Object id}) => '日记 ${id}';

	/// zh: '分类 {id}'
	String stepCategory({required Object id}) => '分类 ${id}';

	/// zh: '标签 {id}'
	String stepTag({required Object id}) => '标签 ${id}';

	/// zh: '地点 {id}'
	String stepPlace({required Object id}) => '地点 ${id}';

	/// zh: '媒体信息 {id}'
	String stepMediaInfo({required Object id}) => '媒体信息 ${id}';

	/// zh: '媒体 {ref}'
	String stepMedia({required Object ref}) => '媒体 ${ref}';

	/// zh: '写回 manifest'
	String get stepManifest => '写回 manifest';

	/// zh: '同步未完成'
	String get statusPartial => '同步未完成';

	/// zh: '没有需要同步的内容'
	String get summaryUpToDate => '没有需要同步的内容';

	/// zh: '(other) {上传 {count} 篇日记}'
	String summaryUploadedDiaries({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '上传 ${count} 篇日记',
	);

	/// zh: '(other) {上传 {count} 个分类}'
	String summaryUploadedCategories({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '上传 ${count} 个分类',
	);

	/// zh: '(other) {上传 {count} 个标签}'
	String summaryUploadedTags({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '上传 ${count} 个标签',
	);

	/// zh: '(other) {下载 {count} 篇日记}'
	String summaryDownloadedDiaries({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '下载 ${count} 篇日记',
	);

	/// zh: '(other) {下载 {count} 个分类}'
	String summaryDownloadedCategories({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '下载 ${count} 个分类',
	);

	/// zh: '(other) {下载 {count} 个标签}'
	String summaryDownloadedTags({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '下载 ${count} 个标签',
	);

	/// zh: '(other) {媒体 {count} 个}'
	String summaryMedia({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '媒体 ${count} 个',
	);

	/// zh: '配对码错误次数过多，本次接收已锁定，请重新开始接收以更换配对码'
	String get lanAuthLocked => '配对码错误次数过多，本次接收已锁定，请重新开始接收以更换配对码';

	/// zh: '写入远端对象失败（{key}）：{error}'
	String errWriteRemote({required Object key, required Object error}) => '写入远端对象失败（${key}）：${error}';

	/// zh: '删除远端对象失败（{key}）：{error}'
	String errDeleteRemote({required Object key, required Object error}) => '删除远端对象失败（${key}）：${error}';

	/// zh: '列出远端对象失败：{error}'
	String errListRemote({required Object error}) => '列出远端对象失败：${error}';

	/// zh: '查询远端对象失败（{key}）：{error}'
	String errStatRemote({required Object key, required Object error}) => '查询远端对象失败（${key}）：${error}';

	/// zh: 'Bucket「{bucket}」不存在'
	String errBucketMissing({required Object bucket}) => 'Bucket「${bucket}」不存在';

	/// zh: '{seconds} 秒'
	String elapsedSeconds({required Object seconds}) => '${seconds} 秒';

	/// zh: '(other) {本地 {count} 篇待上传}'
	String pendingLocal({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '本地 ${count} 篇待上传',
	);

	/// zh: '已连接'
	String get healthConnected => '已连接';

	/// zh: '无法连接到 {backend}'
	String healthUnreachable({required Object backend}) => '无法连接到 ${backend}';

	/// zh: '用户名或密码已失效'
	String get healthAuthFailed => '用户名或密码已失效';

	/// zh: '云端密钥与本机不一致'
	String get healthKeyConflict => '云端密钥与本机不一致';

	/// zh: '无法连接'
	String get healthUnreachableShort => '无法连接';

	/// zh: '凭据失效'
	String get healthAuthFailedShort => '凭据失效';

	/// zh: '密钥冲突'
	String get healthKeyConflictShort => '密钥冲突';

	/// zh: '自 {time} 起'
	String healthSince({required Object time}) => '自 ${time} 起';

	/// zh: '远端恢复可达'
	String get reasonRecovered => '远端恢复可达';

	/// zh: '仅问题'
	String get logFilterProblems => '仅问题';

	/// zh: '已中断'
	String get logRunInterrupted => '已中断';

	/// zh: '已停止'
	String get logRunStopped => '已停止';

	/// zh: '失败'
	String get logRunFailed => '失败';

	/// zh: '未完成'
	String get logRunPartial => '未完成';

	/// zh: '已是最新'
	String get logRunUpToDate => '已是最新';

	/// zh: '同步'
	String get directionSync => '同步';

	/// zh: '{ms} 毫秒'
	String elapsedMillis({required Object ms}) => '${ms} 毫秒';

	/// zh: '同步'
	String get consoleTitle => '同步';

	/// zh: '自动同步 · 每 {interval}'
	String autoSyncEvery({required Object interval}) => '自动同步 · 每 ${interval}';

	/// zh: '自动同步已关闭'
	String get autoSyncOff => '自动同步已关闭';

	/// zh: '{minutes} 分 {seconds} 秒后'
	String nextPollIn({required Object minutes, required Object seconds}) => '${minutes} 分 ${seconds} 秒后';

	/// zh: '{seconds} 秒后'
	String nextPollInSeconds({required Object seconds}) => '${seconds} 秒后';

	/// zh: '远端 {count}'
	String remoteCount({required Object count}) => '远端 ${count}';

	/// zh: '连接'
	String get logHealth => '连接';

	/// zh: '上次成功 {time}'
	String lastSuccess({required Object time}) => '上次成功 ${time}';

	/// zh: '下拉同步'
	String get pullToSync => '下拉同步';

	/// zh: '松开同步'
	String get releaseToSync => '松开同步';

	/// zh: '已是最新'
	String get pullUpToDate => '已是最新';

	/// zh: '同步完成'
	String get pullSynced => '同步完成';

	/// zh: '(other) {已同步 {count} 项}'
	String pullSyncedCount({required num count}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('zh'))(count,
		other: '已同步 ${count} 项',
	);

	/// zh: '部分同步失败'
	String get pullPartial => '部分同步失败';

	/// zh: '同步已停止'
	String get pullStopped => '同步已停止';

	/// zh: '同步失败'
	String get pullFailed => '同步失败';

	/// zh: '无法连接'
	String get pullUnreachable => '无法连接';

	/// zh: '同步进行中'
	String get pullBusy => '同步进行中';

	/// zh: '同步中…'
	String get statusSyncing => '同步中…';

	/// zh: '远端概览'
	String get remoteOverview => '远端概览';

	/// zh: '同步记录'
	String get eventHistory => '同步记录';

	/// zh: '同步完成后可修改加密设置'
	String get editKeyAfterSync => '同步完成后可修改加密设置';

	/// zh: '同步与备份设置…'
	String get openSettings => '同步与备份设置…';

	/// zh: '{time}检查'
	String checkedAt({required Object time}) => '${time}检查';

	/// zh: '查看实时日志'
	String get viewLiveLog => '查看实时日志';

	/// zh: '离线'
	String get statusOffline => '离线';

	/// zh: '日记保存在本机，网络恢复后将自动同步。'
	String get offlineHint => '日记保存在本机，网络恢复后将自动同步。';

	/// zh: '日记保存在本机。'
	String get localOnlyHint => '日记保存在本机。';

	/// zh: '重新检测连接'
	String get reconnectAction => '重新检测连接';

	/// zh: '使用局域网同步'
	String get useLanSync => '使用局域网同步';

	/// zh: '重试同步'
	String get retrySync => '重试同步';

	/// zh: '查看同步日志'
	String get viewSyncLog => '查看同步日志';

	/// zh: '检查服务器配置…'
	String get checkServerConfig => '检查服务器配置…';

	/// zh: '需处理'
	String get statusAttention => '需处理';

	/// zh: '前往加密与同步设置'
	String get openEncryptionSettings => '前往加密与同步设置';

	/// zh: '同步未开启'
	String get statusOff => '同步未开启';

	/// zh: '连接与配对'
	String get lanPairSection => '连接与配对';

	/// zh: '连接信息'
	String get lanInfoSection => '连接信息';

	/// zh: '复制地址'
	String get lanCopyAddress => '复制地址';

	/// zh: '复制配对码'
	String get lanCopyPin => '复制配对码';

	/// zh: '在发送方设备的「局域网发送」页面输入上方 6 位数字即可开始接收。'
	String get lanPairHint => '在发送方设备的「局域网发送」页面输入上方 6 位数字即可开始接收。';

	/// zh: '本地备份'
	String get localArchiveBackend => '本地备份';

	/// zh: '{status}（{time}）'
	String healthStatusSince({required Object status, required Object time}) => '${status}（${time}）';

	/// zh: '配对码不正确'
	String get errLanPinMismatch => '配对码不正确';

	/// zh: '对方正忙，请稍后再试'
	String get errLanPeerBusy => '对方正忙，请稍后再试';

	/// zh: '对方处理失败（{status}）'
	String errLanPeerFailedStatus({required Object status}) => '对方处理失败（${status}）';

	/// zh: '对方处理失败：{detail}'
	String errLanPeerFailedDetail({required Object detail}) => '对方处理失败：${detail}';

	/// zh: '传输中断，请确认对方仍停留在接收页后重试'
	String get errLanUploadInterrupted => '传输中断，请确认对方仍停留在接收页后重试';

	/// zh: '连接超时，请检查地址和网络'
	String get errLanTimeout => '连接超时，请检查地址和网络';

	/// zh: '无法连接对方设备，请确认两台设备连接同一 Wi-Fi'
	String get errLanUnreachable => '无法连接对方设备，请确认两台设备连接同一 Wi-Fi';

	/// zh: '网络异常：{message}'
	String errLanNetwork({required Object message}) => '网络异常：${message}';

	/// zh: '未知端点'
	String get errLanUnknownEndpoint => '未知端点';
}

// Path: ui
class Translations$ui$zh {
	Translations$ui$zh.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// zh: '保存到相册'
	String get imageBrowserSave => '保存到相册';

	/// zh: '已保存到相册'
	String get imageBrowserSaved => '已保存到相册';

	/// zh: '保存失败'
	String get imageBrowserSaveFailed => '保存失败';

	/// zh: '图片信息'
	String get imageBrowserInfo => '图片信息';

	/// zh: '链接'
	String get imageBrowserInfoUrl => '链接';

	/// zh: '分辨率'
	String get imageBrowserInfoResolution => '分辨率';

	/// zh: '大小'
	String get imageBrowserInfoSize => '大小';

	/// zh: '格式'
	String get imageBrowserInfoFormat => '格式';

	/// zh: '解码'
	String get imageBrowserInfoDecode => '解码';

	/// zh: '分块（按需解可见区域）'
	String get imageBrowserDecodeTiled => '分块（按需解可见区域）';

	/// zh: '分块（经 baseline 副本）'
	String get imageBrowserDecodeTiledBaseline => '分块（经 baseline 副本）';

	/// zh: '整图（最长边 4096 封顶）'
	String get imageBrowserDecodeWhole => '整图（最长边 4096 封顶）';

	/// zh: '整图（progressive JPEG，未超过 4096 不需要分块）'
	String get imageBrowserDecodeWholeProgressive => '整图（progressive JPEG，未超过 4096 不需要分块）';

	/// zh: '修改时间'
	String get imageBrowserInfoModified => '修改时间';

	/// zh: '视频加载失败'
	String get videoPlayerLoadFailed => '视频加载失败';

	/// zh: '播放'
	String get play => '播放';

	/// zh: '暂停'
	String get pause => '暂停';

	/// zh: '播放进度'
	String get playbackProgress => '播放进度';

	/// zh: '重播'
	String get videoPlayerReplay => '重播';

	/// zh: '亮度'
	String get videoPlayerBrightness => '亮度';

	/// zh: '音量'
	String get videoPlayerVolume => '音量';

	/// zh: '{speed: String}× 倍速播放中'
	String videoPlayerSpeedBoost({required String speed}) => '${speed}× 倍速播放中';
}

// Path: editor.toolbar
class Translations$editor$toolbar$zh {
	Translations$editor$toolbar$zh.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// zh: '插入'
	String get insert => '插入';

	/// zh: '格式'
	String get format => '格式';

	/// zh: '待办'
	String get task => '待办';

	/// zh: '图片'
	String get image => _root.common.image;

	/// zh: '链接'
	String get link => '链接';

	/// zh: '双链'
	String get diaryLink => '双链';

	/// zh: '切回键盘'
	String get showKeyboard => '切回键盘';

	/// zh: '收起键盘'
	String get hideKeyboard => '收起键盘';

	/// zh: '粗体'
	String get bold => '粗体';

	/// zh: '斜体'
	String get italic => '斜体';

	/// zh: '下划线'
	String get underline => '下划线';

	/// zh: '删除线'
	String get strike => '删除线';

	/// zh: '高亮'
	String get highlight => '高亮';

	/// zh: '行内代码'
	String get inlineCode => '行内代码';

	/// zh: '正文'
	String get paragraph => '正文';

	/// zh: '无序'
	String get bulletList => '无序';

	/// zh: '有序'
	String get orderedList => '有序';

	/// zh: '待办'
	String get taskList => '待办';

	/// zh: '取消缩进'
	String get outdent => '取消缩进';

	/// zh: '缩进'
	String get indent => '缩进';

	/// zh: '引用'
	String get quote => '引用';

	/// zh: '代码块'
	String get codeBlock => '代码块';

	/// zh: '清除格式'
	String get clearFormat => '清除格式';

	/// zh: '媒体与文件'
	String get mediaAndFiles => '媒体与文件';

	/// zh: '内容块'
	String get blocks => '内容块';

	/// zh: '相册'
	String get gallery => '相册';

	/// zh: '拍照'
	String get camera => '拍照';

	/// zh: '视频'
	String get video => _root.common.video;

	/// zh: '录音'
	String get record => '录音';

	/// zh: '音频'
	String get audio => _root.common.audio;

	/// zh: '附件'
	String get attachment => '附件';

	/// zh: '表格'
	String get table => '表格';

	/// zh: '分割线'
	String get divider => '分割线';

	/// zh: '查看'
	String get view => '查看';

	/// zh: '宽度'
	String get width => '宽度';

	/// zh: '原始大小'
	String get originalSize => '原始大小';

	/// zh: '原始'
	String get original => '原始';

	/// zh: '上移'
	String get moveUp => '上移';

	/// zh: '下移'
	String get moveDown => '下移';

	/// zh: '删除'
	String get delete => _root.common.delete;

	/// zh: '打开'
	String get open => '打开';

	/// zh: '重命名'
	String get rename => _root.common.rename;

	/// zh: '样式'
	String get style => '样式';

	/// zh: '实线'
	String get dividerSolid => '实线';

	/// zh: '虚线'
	String get dividerDashed => '虚线';

	/// zh: '点线'
	String get dividerDotted => '点线';

	/// zh: '双线'
	String get dividerDouble => '双线';

	/// zh: '波浪线'
	String get dividerWavy => '波浪线';

	/// zh: '文字分隔'
	String get dividerText => '文字分隔';

	/// zh: '分隔文字'
	String get dividerLabel => '分隔文字';

	/// zh: '加行'
	String get tableAddRow => '加行';

	/// zh: '删行'
	String get tableDeleteRow => '删行';

	/// zh: '加列'
	String get tableAddColumn => '加列';

	/// zh: '删列'
	String get tableDeleteColumn => '删列';

	/// zh: '表格'
	String get tableMenu => '表格';

	/// zh: '表头'
	String get tableHeaderRow => '表头';

	/// zh: '删除表格'
	String get tableDelete => '删除表格';

	/// zh: '复制代码'
	String get copyCode => '复制代码';

	/// zh: '跳出代码块'
	String get exitCode => '跳出代码块';

	/// zh: '已整理格式'
	String get pasteFormatted => '已整理格式';

	/// zh: '还原原文'
	String get restoreOriginal => '还原原文';

	/// zh: '已保留格式'
	String get pasteKeptFormat => '已保留格式';

	/// zh: '转为纯文本'
	String get pasteUsePlain => '转为纯文本';

	/// zh: '打开链接'
	String get openLink => '打开链接';

	/// zh: '复制链接'
	String get copyLink => '复制链接';

	/// zh: '编辑链接'
	String get editLink => '编辑链接';

	/// zh: '移除链接'
	String get removeLink => '移除链接';

	/// zh: '添加链接'
	String get addLinkTitle => '添加链接';

	/// zh: '编辑链接'
	String get editLinkTitle => '编辑链接';

	/// zh: '显示文字'
	String get linkText => '显示文字';

	/// zh: '链接地址'
	String get linkUrl => '链接地址';

	/// zh: '撤销'
	String get undo => _root.common.undo;

	/// zh: '重做'
	String get redo => '重做';

	/// zh: '查找'
	String get find => '查找';

	/// zh: '查找'
	String get findHint => '查找';

	/// zh: '替换为'
	String get replaceHint => '替换为';

	/// zh: '替换'
	String get replace => '替换';

	/// zh: '全部替换'
	String get replaceAll => '全部替换';

	/// zh: '替换'
	String get toggleReplace => '替换';

	/// zh: '上一个'
	String get previousMatch => '上一个';

	/// zh: '下一个'
	String get nextMatch => '下一个';

	/// zh: '关闭查找'
	String get closeFind => '关闭查找';

	/// zh: '{current}/{total}'
	String matchCount({required Object current, required Object total}) => '${current}/${total}';

	/// zh: '编辑器工具栏'
	String get settingsTitle => '编辑器工具栏';

	/// zh: '恢复默认'
	String get resetDefault => '恢复默认';

	/// zh: '预览'
	String get preview => '预览';

	/// zh: '工具栏'
	String get shownSection => '工具栏';

	/// zh: '可添加'
	String get availableSection => '可添加';

	/// zh: '移除工具'
	String get removeTools => '移除工具';

	/// zh: '已选 {count} 项'
	String selectedCount({required Object count}) => '已选 ${count} 项';

	/// zh: '移除'
	String get remove => '移除';

	/// zh: '加到工具栏'
	String get addToToolbar => '加到工具栏';

	/// zh: '附件保存失败'
	String get attachmentFailed => '附件保存失败';

	/// zh: '插入失败'
	String get insertFailed => '插入失败';
}

// Path: editor.content
class Translations$editor$content$zh {
	Translations$editor$content$zh.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// zh: '音频进度'
	String get audioProgress => '音频进度';

	/// zh: '视频进度'
	String get videoProgress => '视频进度';

	/// zh: '复制'
	String get codeCopy => _root.common.copy;

	/// zh: '已复制'
	String get codeCopied => '已复制';

	/// zh: '正文'
	String get bodyPlaceholder => '正文';

	/// zh: '自动识别'
	String get codeAutoDetect => '自动识别';

	/// zh: '纯文本'
	String get plainText => '纯文本';

	/// zh: '静音'
	String get mute => '静音';

	/// zh: '全屏播放'
	String get fullscreen => '全屏播放';
}

// Path: editor.meta
class Translations$editor$meta$zh {
	Translations$editor$meta$zh.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// zh: '心情'
	String get mood => '心情';

	/// zh: '天气'
	String get weather => '天气';

	/// zh: '位置'
	String get place => '位置';

	/// zh: '分类'
	String get category => _root.common.category;

	/// zh: '标签'
	String get tag => '标签';

	/// zh: '添加标签'
	String get addTag => '添加标签';

	/// zh: '删除标签'
	String get removeTag => '删除标签';

	/// zh: '未记录'
	String get moodUnset => _root.common.moodUnset;

	/// zh: '不记录心情'
	String get moodClear => '不记录心情';
}

// Path: reminder.copy
class Translations$reminder$copy$zh {
	Translations$reminder$copy$zh.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations
	late final Translations$reminder$copy$morning$zh morning = Translations$reminder$copy$morning$zh.internal(_root);
	late final Translations$reminder$copy$noon$zh noon = Translations$reminder$copy$noon$zh.internal(_root);
	late final Translations$reminder$copy$afternoon$zh afternoon = Translations$reminder$copy$afternoon$zh.internal(_root);
	late final Translations$reminder$copy$evening$zh evening = Translations$reminder$copy$evening$zh.internal(_root);
	late final Translations$reminder$copy$night$zh night = Translations$reminder$copy$night$zh.internal(_root);
}

// Path: reminder.copy.morning
class Translations$reminder$copy$morning$zh {
	Translations$reminder$copy$morning$zh.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// zh: '早上好'
	String get title => '早上好';

	/// zh: '写下今早的心情。'
	String get body => '写下今早的心情。';
}

// Path: reminder.copy.noon
class Translations$reminder$copy$noon$zh {
	Translations$reminder$copy$noon$zh.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// zh: '午间片刻'
	String get title => '午间片刻';

	/// zh: '记一件上午的小事。'
	String get body => '记一件上午的小事。';
}

// Path: reminder.copy.afternoon
class Translations$reminder$copy$afternoon$zh {
	Translations$reminder$copy$afternoon$zh.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// zh: '下午好'
	String get title => '下午好';

	/// zh: '写几句此刻的感受。'
	String get body => '写几句此刻的感受。';
}

// Path: reminder.copy.evening
class Translations$reminder$copy$evening$zh {
	Translations$reminder$copy$evening$zh.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// zh: '晚上好'
	String get title => '晚上好';

	/// zh: '记下今天的一刻。'
	String get body => '记下今天的一刻。';
}

// Path: reminder.copy.night
class Translations$reminder$copy$night$zh {
	Translations$reminder$copy$night$zh.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// zh: '睡前片刻'
	String get title => '睡前片刻';

	/// zh: '睡前写几句今天的事。'
	String get body => '睡前写几句今天的事。';
}
