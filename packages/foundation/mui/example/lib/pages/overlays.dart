import 'package:flutter/services.dart';
import 'package:mui/mui.dart';
import 'package:mui_example/kit.dart';

class Overlays extends StatelessWidget {
  const Overlays({super.key});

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

  @override
  Widget build(BuildContext context) => DemoPage(
    sections: [
      Section(
        '菜单与浮层',
        children: [
          Specimens([
            Opener('菜单', (anchor) => MMenu.show(anchor, entries: _entries)),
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
              '三个动作',
              (c) => MAlert.show<String>(
                c,
                title: '有未保存的修改',
                actions: const [
                  MAction(
                    label: '保存',
                    value: '保存',
                    role: .confirm,
                    isPrimary: true,
                  ),
                  MAction(label: '不保存', value: '不保存', isDestructive: true),
                  MAction(label: '取消', role: .cancel),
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
              '选项',
              (c) => MSheet.picker<int>(
                c,
                title: '排序',
                icon: LucideIcons.arrowUpDown,
                selected: 0,
                options: const [
                  MSheetOption(
                    value: 0,
                    label: '最新在前',
                    subtitle: '按记录时间',
                    icon: LucideIcons.arrowDown,
                  ),
                  MSheetOption(
                    value: 1,
                    label: '最早在前',
                    icon: LucideIcons.arrowUp,
                  ),
                  MSheetOption(value: 2, label: '禁用', enabled: false),
                ],
              ),
            ),
            Opener(
              '操作',
              (c) => MSheet.actions<String>(
                c,
                title: '分享为',
                icon: LucideIcons.share2,
                options: const [
                  MSheetOption(
                    value: 'image',
                    label: '图片',
                    icon: LucideIcons.image,
                  ),
                  MSheetOption(
                    value: 'pdf',
                    label: 'PDF',
                    icon: LucideIcons.fileText,
                  ),
                ],
              ),
            ),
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
            Opener(
              '颜色',
              (c) => MColorPicker.show(c, initialColor: kColorSwatches[7]),
            ),
          ]),
        ],
      ),
    ],
  );
}
