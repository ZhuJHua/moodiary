import 'package:mui/mui.dart';
import 'package:mui_example/kit.dart';

class Lists extends StatefulWidget {
  const Lists({super.key});

  @override
  State<Lists> createState() => _ListsState();
}

class _ListsState extends State<Lists> {
  var _selected = 0;
  var _check = true;
  var _switch = false;
  final _order = [for (var index = 0; index < 4; index++) index];

  List<MMenuEntry<Object?>> _menu(int index) => [
    MMenuEntry(
      value: 'star',
      label: '收藏',
      icon: LucideIcons.star,
      onSelected: () => say('收藏 $index'),
    ),
    MMenuEntry(
      value: 'rename',
      label: '重命名',
      icon: LucideIcons.squarePen,
      onSelected: () => say('重命名 $index'),
    ),
    const MMenuDivider(),
    MMenuEntry(
      value: 'delete',
      label: '删除',
      icon: LucideIcons.trash2,
      isDestructive: true,
      onSelected: () => say('删除 $index'),
    ),
  ];

  @override
  Widget build(BuildContext context) => DemoPage(
    sections: [
      Section(
        'MListTile（右键或长按出菜单，悬停出操作）',
        children: [
          Column(
            children: [
              for (var index = 0; index < 4; index++)
                MListTile(
                  leading: const Icon(LucideIcons.fileText),
                  title: '日记 $index',
                  subtitle: '12 月 3 日',
                  isFirst: index == 0,
                  isLast: index == 3,
                  selected: _selected == index,
                  onTap: () => setState(() => _selected = index),
                  contextMenu: _menu(index),
                  hoverActions: [
                    MIconButton(
                      tooltip: '收藏',
                      icon: const Icon(LucideIcons.star),
                      onPressed: () => say('收藏 $index'),
                    ),
                  ],
                  trailing: const Icon(LucideIcons.chevronRight),
                ),
            ],
          ),
        ],
      ),
      Section(
        '开关行与复选行',
        children: [
          Column(
            children: [
              MListTile.switchTile(
                leading: const Icon(LucideIcons.bell),
                title: '写日记提醒',
                subtitle: '每天 21:00',
                isFirst: true,
                value: _switch,
                onChanged: (next) => setState(() => _switch = next),
              ),
              MListTile.checkbox(
                title: '包含附件',
                isLast: true,
                value: _check,
                onChanged: (next) => setState(() => _check = next),
              ),
            ],
          ),
        ],
      ),
      Section(
        '设置分组',
        children: [
          CustomScrollView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            slivers: [
              MSliverSettingGroup(
                title: '显示',
                children: [
                  MListTile(
                    leading: const Icon(LucideIcons.palette),
                    title: '强调色',
                    trailing: const Text('默认'),
                    onTap: () => say('强调色'),
                  ),
                  MListTile(
                    leading: const Icon(LucideIcons.key),
                    title: 'API Key',
                    subtitle: '未配置',
                    trailing: MIconButton(
                      tone: .filled,
                      tooltip: '编辑',
                      icon: const Icon(LucideIcons.squarePen),
                      onPressed: () => say('API Key'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      Section(
        'MReorderableList（拖手柄，或聚焦后用 ⌥↑ ⌥↓）',
        children: [
          SizedBox(
            height: 260,
            child: MReorderableList(
              padding: EdgeInsets.zero,
              itemIds: _order,
              onReorderItem: (from, to) =>
                  setState(() => _order.insert(to, _order.removeAt(from))),
              itemBuilder: (context, index) => MListTile(
                key: ValueKey(_order[index]),
                title: '分类 ${_order[index]}',
                isFirst: index == 0,
                isLast: index == _order.length - 1,
                trailing: MReorderHandle(
                  index: index,
                  child: const Icon(LucideIcons.gripVertical),
                ),
              ),
            ),
          ),
        ],
      ),
      Section(
        'MRefresh（下拉刷新）',
        children: [
          Stage(
            height: 220,
            child: MRefresh(
              onRefresh: () async {
                await Future<void>.delayed(const Duration(seconds: 1));
                return const MRefreshOutcome(
                  status: MRefreshStatus.success,
                  message: '已是最新',
                );
              },
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  for (var index = 0; index < 3; index++)
                    MListTile(title: '条目 $index'),
                ],
              ),
            ),
          ),
        ],
      ),
    ],
  );
}
