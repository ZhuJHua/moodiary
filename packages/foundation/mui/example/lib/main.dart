import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:mui/mui.dart';
import 'package:mui_example/kit.dart';
import 'package:mui_example/pages/buttons.dart';
import 'package:mui_example/pages/data.dart';
import 'package:mui_example/pages/feedback.dart';
import 'package:mui_example/pages/foundations.dart';
import 'package:mui_example/pages/inputs.dart';
import 'package:mui_example/pages/layout.dart';
import 'package:mui_example/pages/lists.dart';
import 'package:mui_example/pages/overlays.dart';
import 'package:mui_example/pages/selection.dart';
import 'package:mui_example/settings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await MGlassApp.initialize();
  runApp(const MGlassApp(child: Demo()));
}

typedef DemoEntry = ({String title, IconData icon, WidgetBuilder builder});

final entries = <DemoEntry>[
  (title: '基础', icon: LucideIcons.palette, builder: (_) => const Foundations()),
  (
    title: '按钮',
    icon: LucideIcons.mousePointerClick,
    builder: (_) => const Buttons(),
  ),
  (
    title: '选择',
    icon: LucideIcons.toggleLeft,
    builder: (_) => const Selection(),
  ),
  (
    title: '输入',
    icon: LucideIcons.textCursorInput,
    builder: (_) => const Inputs(),
  ),
  (title: '列表', icon: LucideIcons.list, builder: (_) => const Lists()),
  (title: '弹层', icon: LucideIcons.layers, builder: (_) => const Overlays()),
  (title: '反馈', icon: LucideIcons.bell, builder: (_) => const Feedbacks()),
  (
    title: '数据',
    icon: LucideIcons.chartLine,
    builder: (_) => const DataDisplay(),
  ),
  (title: '布局', icon: LucideIcons.columns2, builder: (_) => const Layouts()),
];

class Demo extends StatefulWidget {
  const Demo({super.key});

  @override
  State<Demo> createState() => _DemoState();
}

class _DemoState extends State<Demo> {
  var _density = switch (defaultTargetPlatform) {
    TargetPlatform.macOS ||
    TargetPlatform.windows ||
    TargetPlatform.linux => const MuiDensity.pointer(),
    _ => const MuiDensity.touch(),
  };

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: settings,
    builder: (context, value, _) => MuiApp(
      navigatorKey: rootNavigator,
      debugShowCheckedModeBanner: false,
      locale: const Locale('zh'),
      supportedLocales: const [Locale('zh'), Locale('en')],
      theme: buildMuiTheme(
        brightness:
            value.brightness ?? MediaQuery.platformBrightnessOf(context),
        accent: value.accent,
        density: value.density ?? _density,
      ),
      builder: (context, child) => MediaQuery.withClampedTextScaling(
        minScaleFactor: value.textScale,
        maxScaleFactor: value.textScale,
        child: MAdaptiveRoot(
          onDensityChanged: (density) => setState(() => _density = density),
          child: MToastHost(navigatorKey: rootNavigator, child: child!),
        ),
      ),
      home: const Home(),
    ),
  );
}

class Home extends StatelessWidget {
  const Home({super.key});

  @override
  Widget build(BuildContext context) =>
      MWindowClass.of(context) == MWindowClass.compact
      ? const _CompactHome()
      : const _WideHome();
}

class _CompactHome extends StatelessWidget {
  const _CompactHome();

  @override
  Widget build(BuildContext context) => MScaffold(
    appBar: MAppBar(
      title: const Text('mui'),
      actions: [
        MIconButton(
          tooltip: '外观',
          icon: const Icon(LucideIcons.slidersHorizontal),
          onPressed: () => showDemoSettings(context),
        ),
      ],
    ),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final (index, entry) in entries.indexed)
          MListTile(
            leading: Icon(entry.icon),
            title: entry.title,
            isFirst: index == 0,
            isLast: index == entries.length - 1,
            trailing: const Icon(LucideIcons.chevronRight),
            onTap: () => Navigator.of(context).push(
              MPageRoute<void>(
                builder: (context) => MScaffold(
                  appBar: MAppBar(
                    title: Text(entry.title),
                    actions: [
                      MIconButton(
                        tooltip: '外观',
                        icon: const Icon(LucideIcons.slidersHorizontal),
                        onPressed: () => showDemoSettings(context),
                      ),
                    ],
                  ),
                  body: entry.builder(context),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class _WideHome extends StatefulWidget {
  const _WideHome();

  @override
  State<_WideHome> createState() => _WideHomeState();
}

class _WideHomeState extends State<_WideHome> {
  static const _digits = [
    LogicalKeyboardKey.digit1,
    LogicalKeyboardKey.digit2,
    LogicalKeyboardKey.digit3,
    LogicalKeyboardKey.digit4,
    LogicalKeyboardKey.digit5,
    LogicalKeyboardKey.digit6,
    LogicalKeyboardKey.digit7,
    LogicalKeyboardKey.digit8,
    LogicalKeyboardKey.digit9,
  ];
  var _page = 0;
  var _collapsed = false;

  void _toggle() => setState(() => _collapsed = !_collapsed);

  ShortcutRegistryEntry? _entry;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _entry?.dispose();
    _entry = ModalRoute.isCurrentOf(context) == true
        ? ShortcutRegistry.of(context).addAll({
            MKeys.primary(LogicalKeyboardKey.keyB): VoidCallbackIntent(_toggle),
            MKeys.primary(LogicalKeyboardKey.comma): VoidCallbackIntent(
              () => showDemoSettings(context),
            ),
            for (var index = 0; index < entries.length; index++)
              MKeys.primary(_digits[index]): VoidCallbackIntent(
                () => _select(index),
              ),
          })
        : null;
  }

  void _select(int index) => setState(() => _page = index);

  @override
  void dispose() {
    _entry?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final destinations = [
      for (final (index, entry) in entries.indexed)
        MNavDestination(
          icon: Icon(entry.icon),
          label: entry.title,
          shortcut: MKeys.primary(_digits[index]),
        ),
    ];
    return MScaffold(
      body: Column(
        children: [
          MWindowBar(
            leftInset: 8,
            rightInset: 8,
            leading: MIconButton(
              tooltip: '收起侧栏',
              shortcut: MKeys.primary(LogicalKeyboardKey.keyB),
              icon: const Icon(LucideIcons.panelLeft),
              onPressed: _toggle,
            ),
            title: ValueListenableBuilder(
              valueListenable: lastEvent,
              builder: (_, event, _) => Text(
                event.isEmpty ? entries[_page].title : event,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            actions: [
              MIconButton(
                tooltip: '外观',
                shortcut: MKeys.primary(LogicalKeyboardKey.comma),
                icon: const Icon(LucideIcons.slidersHorizontal),
                onPressed: () => showDemoSettings(context),
              ),
            ],
          ),
          Expanded(
            child: Row(
              children: [
                MSidebar(
                  collapsed: _collapsed,
                  destinations: destinations,
                  groupHeadings: const {0: '组件', 8: '结构'},
                  selectedIndex: _page,
                  onDestinationSelected: _select,
                ),
                Expanded(
                  child: KeyedSubtree(
                    key: ValueKey(_page),
                    child: entries[_page].builder(context),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
