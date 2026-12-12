import 'package:flutter/services.dart';
import 'package:mui/mui.dart';
import 'package:mui_example/kit.dart';

class Overlays extends StatefulWidget {
  const Overlays({super.key});

  @override
  State<Overlays> createState() => _OverlaysState();
}

class _OverlaysState extends State<Overlays> {
  String _theme = 'system';
  String _sort = 'newest';
  String _mic = 'default';

  static final _entries = <MMenuEntry<String>>[
    MMenuEntry(
      value: '打开',
      label: '打开',
      icon: LucideIcons.bookOpen,
      shortcut: MKeys.primary(LogicalKeyboardKey.keyO),
    ),
    const MMenuEntry(
      value: '禁用',
      label: '禁用项',
      icon: LucideIcons.ban,
      enabled: false,
    ),
    const MMenuEntry(
      value: '移动到',
      label: '移动到',
      icon: LucideIcons.folder,
      submenu: [
        MMenuEntry(value: '日常', label: '日常'),
        MMenuEntry(value: '工作', label: '工作'),
        MMenuEntry(value: '旅行', label: '旅行'),
      ],
    ),
    const MMenuDivider(),
    const MMenuEntry(
      value: '删除',
      label: '删除',
      icon: LucideIcons.trash2,
      isDestructive: true,
    ),
  ];

  static const _shareEntries = <MMenuEntry<String>>[
    MMenuEntry(
      value: '长图',
      label: '长图',
      subtitle: '适合朋友圈与社交分享',
      icon: LucideIcons.image,
    ),
    MMenuEntry(
      value: 'Markdown',
      label: 'Markdown',
      subtitle: '纯文本便携格式',
      icon: LucideIcons.fileCode,
    ),
    MMenuEntry(
      value: 'PDF',
      label: 'PDF 文档',
      subtitle: '保留排版，适合打印存档',
      icon: LucideIcons.fileText,
    ),
  ];

  static const _themeOptions = <MSelectOption<String>>[
    MSelectOption(value: 'system', label: '系统'),
    MSelectOption(value: 'light', label: '浅色'),
    MSelectOption(value: 'dark', label: '深色'),
  ];

  static const _sortOptions = <MSelectOption<String>>[
    MSelectOption(value: 'newest', label: '最新在前', subtitle: '按记录时间倒序'),
    MSelectOption(value: 'oldest', label: '最早在前', subtitle: '按记录时间正序'),
    MSelectOption(value: 'edited', label: '最近编辑'),
    MSelectOption(
      value: 'custom',
      label: '自定义顺序',
      subtitle: '当前视图不可用',
      enabled: false,
    ),
  ];

  static const _micOptions = <MSelectOption<String>>[
    MSelectOption(value: 'default', label: '系统默认'),
    MSelectOption(value: 'usb', label: 'USB 桌面麦克风'),
    MSelectOption(value: 'builtin', label: '内置麦克风'),
  ];

  @override
  Widget build(BuildContext context) => DemoPage(
    sections: [
      Section(
        'MSelect 单选',
        children: [
          MListGroup(
            children: [
              MListTile.select<String>(
                leading: const Icon(LucideIcons.moon),
                title: '主题',
                value: _theme,
                options: _themeOptions,
                onChanged: (value) => setState(() => _theme = value),
              ),
              MListTile.select<String>(
                leading: const Icon(LucideIcons.arrowUpDown),
                title: '排序方式',
                subtitle: '支持带说明的菜单项与禁用项',
                value: _sort,
                options: _sortOptions,
                onChanged: (value) => setState(() => _sort = value),
              ),
              MListTile.select<String>(
                leading: const Icon(LucideIcons.mic),
                title: '麦克风',
                subtitle: '语音听写与输入设备',
                value: _mic,
                options: _micOptions,
                onChanged: (value) => setState(() => _mic = value),
              ),
            ],
          ),
          Specimens([
            MSelect<String>(
              value: _theme,
              options: _themeOptions,
              onChanged: (value) => setState(() => _theme = value),
            ),
            MSelect<String>.inline(
              value: _sort,
              options: _sortOptions,
              onChanged: (value) => setState(() => _sort = value),
            ),
          ]),
        ],
      ),
      Section(
        '菜单与浮层',
        children: [
          Specimens([
            Opener('菜单', (anchor) => MMenu.show(anchor, entries: _entries)),
            Opener(
              '操作菜单（带说明）',
              (anchor) => MMenu.show(anchor, entries: _shareEntries),
            ),
            Opener(
              '单选菜单',
              (anchor) => MMenu.show(
                anchor,
                selected: 2,
                entries: [
                  for (var index = 0; index < 5; index++)
                    MMenuEntry(value: index, label: '选项 $index'),
                ],
              ),
            ),
            Opener(
              'MPopover',
              (anchor) => MPopover.show<void>(
                anchor,
                anchor: .widget(anchor),
                builder: (_) => const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('浮层内容'),
                ),
              ),
            ),
            MTooltip(
              message: '悬停或长按出现',
              shortcut: MKeys.primary(LogicalKeyboardKey.keyK),
              child: const Text('MTooltip'),
            ),
          ]),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Builder(
                builder: (anchor) => MIconButton(
                  icon: const Icon(LucideIcons.listFilter),
                  tooltip: '左侧锚点菜单',
                  onPressed: () => MMenu.show(anchor, entries: _shareEntries),
                ),
              ),
              Builder(
                builder: (anchor) => MIconButton(
                  icon: const Icon(LucideIcons.ellipsisVertical),
                  tooltip: '右侧锚点菜单',
                  onPressed: () =>
                      MMenu.show(anchor, entries: _entries, alignEnd: true),
                ),
              ),
            ],
          ),
        ],
      ),
      Section(
        'MAlert',
        children: [
          Specimens([
            Opener(
              '确认',
              (c) => MAlert.confirm(c, title: '保存修改？', message: '离开前保存当前内容。'),
            ),
            Opener(
              '危险确认',
              (c) => MAlert.confirm(
                c,
                title: '删除所选日记？',
                message: '已选 1 篇，将移入回收站，可在回收站恢复。',
                icon: LucideIcons.triangleAlert,
                isDestructive: true,
                confirmLabel: '删除',
              ),
            ),
            Opener(
              '需勾选',
              (c) => MAlert.confirm(
                c,
                title: '清空回收站？',
                message: '清空后无法恢复。',
                isDestructive: true,
                acknowledgeLabel: '我知道无法恢复',
              ),
            ),
            Opener(
              '提示',
              (c) => MAlert.notice(c, title: '同步完成', message: '共更新 3 篇日记。'),
            ),
            Opener(
              '输入',
              (c) => MAlert.prompt(
                c,
                title: '重命名',
                hintText: '名称',
                maxLength: 20,
                validator: (value) => value.isEmpty ? '名称不能为空' : null,
              ),
            ),
            Opener(
              '双选 + 关闭',
              (c) => MAlert.show<String>(
                c,
                title: '有未保存的修改',
                showCloseButton: true,
                actions: const [
                  MAction(label: '不保存', value: '不保存', isDestructive: true),
                  MAction(
                    label: '保存',
                    value: '保存',
                    role: .confirm,
                    isPrimary: true,
                  ),
                ],
              ),
            ),
            Opener('进度', (c) async {
              final handle = MAlert.progress<void>(c, title: '正在导出');
              await Future<void>.delayed(const Duration(seconds: 2));
              handle.close();
              return '完成';
            }),
          ]),
        ],
      ),
      Section(
        'MSheet',
        children: [
          Specimens([
            Opener(
              '表单',
              (c) => MSheet.show<String>(
                c,
                builder: (_) => const MSheetScaffold<String>(
                  title: '添加链接',
                  actions: [
                    MAction(label: '取消', role: .cancel),
                    MAction(
                      label: '确认',
                      value: '确认',
                      role: .confirm,
                      isPrimary: true,
                    ),
                  ],
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 12,
                    children: [
                      MField(label: '显示文字'),
                      MField(label: '链接地址', autofocus: true),
                    ],
                  ),
                ),
              ),
            ),
            Opener(
              '长内容',
              (c) => MSheet.show<void>(
                c,
                builder: (_) => MSheetScaffold<void>(
                  title: '更新说明',
                  subtitle: '2.11.0',
                  icon: LucideIcons.sparkles,
                  actions: const [MAction(label: '知道了', isPrimary: true)],
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 8,
                    children: [
                      for (var index = 1; index <= 30; index++)
                        Text('$index. 这里是一条更新内容。'),
                    ],
                  ),
                ),
              ),
            ),
            Opener(
              '说明',
              (c) => MSheet.notice<bool>(
                c,
                title: '开启提醒',
                icon: LucideIcons.bell,
                items: const [
                  MNoticeItem(
                    icon: LucideIcons.clock,
                    title: '每天一次',
                    body: '在你设定的时间提醒。',
                  ),
                  MNoticeItem(icon: LucideIcons.bellOff, title: '随时关闭'),
                ],
                actions: const [
                  MAction(label: '以后再说', value: false, role: .cancel),
                  MAction(
                    label: '开启',
                    value: true,
                    role: .confirm,
                    isPrimary: true,
                  ),
                ],
              ),
            ),
          ]),
        ],
      ),
      Section(
        '选择器',
        children: [
          Specimens([
            Opener(
              '日期',
              (anchor) => MDatePicker.show(
                anchor,
                anchor: .widget(anchor),
                initial: DateTime(2026, 12, 3),
                first: DateTime(2020),
                last: DateTime(2030),
              ),
            ),
            Opener(
              '日期范围',
              (anchor) async => (await MDateRangePicker.show(
                anchor,
                anchor: .widget(anchor),
                first: DateTime(2020),
                last: DateTime(2030),
              ))?.range,
            ),
            Opener(
              '时间',
              (anchor) => MTimePicker.show(
                anchor,
                anchor: .widget(anchor),
                hour: 21,
                minute: 18,
              ),
            ),
          ]),
        ],
      ),
    ],
  );
}
