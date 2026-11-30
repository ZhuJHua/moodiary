import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_assistant/moodiary_assistant.dart'
    show AssistantSessionListPage;
import 'package:moodiary_diary/moodiary_diary.dart'
    show CategoryDrawer, diarySelectionProvider, homeDiaryFilterProvider;
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_mobile/app/home/diary_home_page.dart'
    show DiaryHomePage;
import 'package:moodiary_mobile/app/me/me_page.dart' show MePage;
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:mui/mui.dart';

import 'mood_upgrade_notice.dart';

enum _ShellTab { diary, assistant, me }

MNavDestination _navDestination(BuildContext context, _ShellTab tab) {
  final l10n = context.l10n;
  return switch (tab) {
    .diary => MNavDestination(
      icon: const Icon(LucideIcons.bookText),
      label: l10n.app.homeNavigatorDiary,
    ),
    .assistant => MNavDestination(
      icon: const Icon(LucideIcons.astroid),
      label: l10n.app.homeNavigatorAssistant,
    ),
    .me => MNavDestination(
      icon: const Icon(LucideIcons.circleUser),
      label: l10n.app.homeNavigatorMe,
    ),
  };
}

class MobileRootShell extends ConsumerStatefulWidget {
  const MobileRootShell({super.key});

  @override
  ConsumerState<MobileRootShell> createState() => _MobileRootShellState();
}

class _MobileRootShellState extends ConsumerState<MobileRootShell> {
  _ShellTab _tab = .diary;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) showPendingMoodNotice(context);
    });
  }

  final _scaffoldKey = GlobalKey<ScaffoldState>();
  final _stackKey = GlobalKey();

  late final List<Widget> _pages = [
    DiaryHomePage(
      isActiveTab: () => _tab == .diary,
      onOpenDrawer: () => _scaffoldKey.currentState?.openDrawer(),
    ),
    const AssistantSessionListPage(),
    const MePage(),
  ];

  Future<void> _newDiary() async {
    final categoryId = _tab == .diary
        ? ref.read(homeDiaryFilterProvider).categoryId
        : null;
    await NewDiaryRoute(categoryId: categoryId).push(context);
  }

  MGlassNavAction _navAction(BuildContext context) {
    final l10n = context.l10n;
    return switch (_tab) {
      .diary => MGlassNavAction(
        icon: const Icon(LucideIcons.pencilLine),
        tooltip: l10n.app.homePageAddDiaryButton,
        onPressed: _newDiary,
      ),
      .assistant => MGlassNavAction(
        icon: const Icon(LucideIcons.messageCirclePlus),
        tooltip: l10n.assistant.newChat,
        onPressed: () => const AssistantConversationRoute().push(context),
      ),
      .me => MGlassNavAction(
        icon: const Icon(LucideIcons.settings),
        tooltip: l10n.app.settingsTitle,
        onPressed: () => const SettingRoute().push(context),
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final selecting = ref.watch(
      diarySelectionProvider.select((selection) => selection.isNotEmpty),
    );
    final enabled = ref.watch(kvValueProvider(MoodiaryKVs.assistantEnabled));
    final tabs = enabled
        ? _ShellTab.values
        : const [_ShellTab.diary, _ShellTab.me];
    if (!enabled && _tab == .assistant) _tab = .diary;
    final drawerUsable = _tab == .diary && !selecting;
    final window = MWindowClass.of(context);
    final stack = MLazyIndexedStack(
      key: _stackKey,
      index: _tab.index,
      children: _pages,
    );
    final compact = window == MWindowClass.compact;
    final destinations = [
      for (final tab in tabs) _navDestination(context, tab),
    ];
    final action = _navAction(context);
    final index = tabs.indexOf(_tab);
    void select(int index) => setState(() => _tab = tabs[index]);
    return Scaffold(
      key: _scaffoldKey,
      resizeToAvoidBottomInset: _tab == .assistant,
      extendBody: compact,
      drawer: drawerUsable ? const CategoryDrawer() : null,
      drawerEnableOpenDragGesture: drawerUsable,
      body: compact
          ? stack
          : Row(
              children: [
                SafeArea(
                  left: Directionality.of(context) == TextDirection.ltr,
                  right: Directionality.of(context) == TextDirection.rtl,
                  child: window.isAtLeast(MWindowClass.large)
                      ? MSidebar(
                          destinations: destinations,
                          selectedIndex: index,
                          onDestinationSelected: select,
                          newAction: action,
                        )
                      : MNavRail(
                          destinations: destinations,
                          selectedIndex: index,
                          onDestinationSelected: select,
                          newAction: action,
                        ),
                ),
                Expanded(child: stack),
              ],
            ),
      bottomNavigationBar: compact
          ? MGlassNavBar(
              selectedIndex: index,
              onDestinationSelected: select,
              destinations: [
                for (final item in destinations)
                  MGlassNavDestination(icon: item.icon, label: item.label),
              ],
              action: action,
            )
          : null,
    );
  }
}
