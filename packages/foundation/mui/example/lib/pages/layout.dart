import 'package:mui/mui.dart';
import 'package:mui_example/kit.dart';

class Layouts extends StatefulWidget {
  const Layouts({super.key});

  @override
  State<Layouts> createState() => _LayoutsState();
}

class _LayoutsState extends State<Layouts> {
  var _row = 0;
  var _rail = 0;
  var _glass = 0;

  static const _destinations = [
    MNavDestination(icon: Icon(LucideIcons.bookText), label: '日记'),
    MNavDestination(
      icon: Icon(LucideIcons.sparkles),
      label: '助手',
      badge: Text('3'),
    ),
    MNavDestination(icon: Icon(LucideIcons.circleUser), label: '我的'),
  ];

  @override
  Widget build(BuildContext context) => DemoPage(
    sections: [
      Section(
        'MListDetail（窗口够宽时两栏，可拖分隔条，双击还原）',
        children: [
          Stage(
            height: 320,
            child: MListDetail(
              list: ListView(
                children: [
                  for (var index = 0; index < 12; index++)
                    MListTile(
                      title: '日记 $index',
                      subtitle: '12 月 3 日',
                      selected: index == _row,
                      onTap: () => setState(() => _row = index),
                    ),
                ],
              ),
              detail: Center(child: Text('日记 $_row 的内容')),
            ),
          ),
        ],
      ),
      Section(
        'MNavRail',
        children: [
          Stage(
            height: 320,
            child: Row(
              children: [
                MNavRail(
                  destinations: _destinations,
                  selectedIndex: _rail,
                  onDestinationSelected: (next) => setState(() => _rail = next),
                  newAction: MNavAction(
                    icon: const Icon(LucideIcons.squarePen),
                    tooltip: '写日记',
                    onPressed: () => say('写日记'),
                  ),
                ),
                Expanded(
                  child: Center(child: Text(_destinations[_rail].label)),
                ),
              ],
            ),
          ),
        ],
      ),
      Section(
        'MScaffold、MAppBar 与侧面板',
        children: [
          Stage(
            height: 360,
            child: MScaffold(
              appBar: MAppBar(
                automaticallyImplyLeading: false,
                leading: Builder(
                  builder: (context) => MIconButton(
                    tooltip: '目录',
                    icon: const Icon(LucideIcons.menu),
                    onPressed: () =>
                        MScaffold.maybeOf(context)?.openStartPanel(),
                  ),
                ),
                title: const Text('标题'),
                actions: [
                  MIconButton(
                    tooltip: '搜索',
                    icon: const Icon(LucideIcons.search),
                    onPressed: () => say('搜索'),
                  ),
                ],
              ),
              startPanel: const MSidePanel(
                width: 240,
                semanticLabel: '目录',
                child: Center(child: Text('侧面板')),
              ),
              fab: MFab(
                heroTag: null,
                icon: const Icon(LucideIcons.plus),
                onPressed: () => say('fab'),
              ),
              body: const Center(child: Text('内容')),
            ),
          ),
        ],
      ),
      Section(
        '玻璃导航栏',
        children: [
          Stage(
            height: 200,
            child: Stack(
              children: [
                ListView(
                  children: [
                    for (var index = 0; index < 8; index++)
                      MListTile(title: '条目 $index'),
                  ],
                ),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: MGlassNavBar(
                    destinations: const [
                      MGlassNavDestination(
                        icon: Icon(LucideIcons.bookText),
                        label: '日记',
                      ),
                      MGlassNavDestination(
                        icon: Icon(LucideIcons.sparkles),
                        label: '助手',
                      ),
                      MGlassNavDestination(
                        icon: Icon(LucideIcons.circleUser),
                        label: '我的',
                      ),
                    ],
                    selectedIndex: _glass,
                    onDestinationSelected: (next) =>
                        setState(() => _glass = next),
                    action: MNavAction(
                      icon: const Icon(LucideIcons.squarePen),
                      tooltip: '写日记',
                      onPressed: () => say('写日记'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      Section(
        'MSidePanel（侧滑抽屉，随 LTR / RTL 镜像）',
        children: [
          Stage(
            height: 220,
            child: MScaffold(
              startPanel: MSidePanel(
                child: SafeArea(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const MListTile(title: '全部日记', selected: true),
                      const MListTile(title: '旅行'),
                      const MListTile(title: '阅读'),
                      const Spacer(),
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Builder(
                          builder: (context) => MButton(
                            label: '关闭抽屉',
                            variant: MButtonVariant.tonal,
                            onPressed: () => MSidePanel.close(context),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              body: Center(
                child: Builder(
                  builder: (context) => MButton(
                    label: '打开侧滑抽屉',
                    variant: MButtonVariant.tonal,
                    onPressed: () => MScaffold.of(context).openStartPanel(),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ],
  );
}
