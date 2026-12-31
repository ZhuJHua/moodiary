///
/// Generated file. Do not edit.
///
// coverage:ignore-file
// ignore_for_file: type=lint, unused_import
// dart format off

part of 'strings.g.dart';

// Path: <root>
typedef DesktopTranslationsZh = DesktopTranslations; // ignore: unused_element
class DesktopTranslations with BaseTranslations<DesktopLocale, DesktopTranslations> {
	/// You can call this constructor and build your own translation instance of this locale.
	/// Constructing via the enum [DesktopLocale.build] is preferred.
	DesktopTranslations({Map<String, Node>? overrides, PluralResolver? cardinalResolver, PluralResolver? ordinalResolver, TranslationMetadata<DesktopLocale, DesktopTranslations>? meta})
		: assert(overrides == null, 'Set "translation_overrides: true" in order to enable this feature.'),
		  _meta = meta ?? TranslationMetadata(
		    locale: DesktopLocale.zh,
		    overrides: overrides ?? {},
		    cardinalResolver: cardinalResolver,
		    ordinalResolver: ordinalResolver,
		  );

	/// Metadata for the translations of <zh>.
	final TranslationMetadata<DesktopLocale, DesktopTranslations> _meta;
	@override TranslationMetadata<DesktopLocale, DesktopTranslations> get $meta => _meta;

	late final DesktopTranslations _root = this; // ignore: unused_field

	DesktopTranslations $copyWith({TranslationMetadata<DesktopLocale, DesktopTranslations>? meta}) => DesktopTranslations(meta: meta ?? this.$meta);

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
	String get fileMenu => '文件';

	/// zh: '编辑'
	String get editMenu => '编辑';
}
