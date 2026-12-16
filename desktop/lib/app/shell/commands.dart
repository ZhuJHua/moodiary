import 'dart:async';

import 'package:flutter/services.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:url_launcher/url_launcher.dart';

import 'navigation.dart';

part 'shortcuts.dart';

class DesktopCommands extends StatefulWidget {
  const DesktopCommands({
    super.key,
    required this.enabled,
    this.settingsOpen = false,
    this.dismissDrawer,
    required this.navigate,
    required this.search,
    this.find,
    required this.create,
    required this.settings,
    required this.toggleSidebar,
    required this.toggleMetadata,
    required this.theme,
    this.modalNavigator,
    this.settingsSheet,
    this.menuAnchor,
    this.lock,
    this.close,
    this.sync,
    this.restore,
    this.graph,
    this.editor,
    this.recycle,
    this.selectEntries,
    this.calendarToday,
    required this.child,
  });

  final VoidCallback? dismissDrawer,
      find,
      lock,
      close,
      sync,
      restore,
      graph,
      recycle,
      calendarToday;
  final bool Function()? selectEntries;
  final ValueChanged<DiaryCommand>? editor;
  final GlobalKey<NavigatorState>? modalNavigator;
  final GlobalKey? menuAnchor;
  final GlobalKey? settingsSheet;
  final bool enabled;
  final bool settingsOpen;
  final ValueChanged<DesktopSection> navigate;
  final VoidCallback search, create, toggleSidebar, toggleMetadata;
  final ValueChanged<String?> settings;
  final ValueChanged<MThemeMode> theme;
  final Widget child;

  @override
  State<DesktopCommands> createState() => _DesktopCommandsState();
}

class _DesktopCommandsState extends State<DesktopCommands> {
  late SingleActivator _lockShortcut;
  Map<SingleActivator, VoidCallback> _bindings = {};
  List<MMenuEntry<String>> _windows = [];
  BuildContext? _help;
  bool _alt = false;
  bool _menuOpen = false;
  FocusNode? _menuFocus;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addEarlyKeyEventHandler(_dispatch);
  }

  @override
  void dispose() {
    FocusManager.instance.removeEarlyKeyEventHandler(_dispatch);
    super.dispose();
  }

  bool get _covered {
    if (widget.settingsOpen) {
      final sheet = widget.settingsSheet?.currentContext;
      return sheet == null || ModalRoute.of(sheet)?.isCurrent != true;
    }
    return widget.modalNavigator?.currentState?.canPop() ?? false;
  }

  KeyEventResult _dispatch(KeyEvent event) {
    if (!widget.enabled) return .ignored;
    if (event.logicalKey == LogicalKeyboardKey.altLeft &&
        widget.menuAnchor != null) {
      if (event is KeyDownEvent) _alt = !widget.settingsOpen && !_covered;
      if (event is KeyUpEvent && _alt) {
        _alt = false;
        _openMenu();
        return .handled;
      }
      return .ignored;
    }
    if (event is! KeyDownEvent) return .ignored;
    _alt = false;
    if (widget.lock != null &&
        _lockShortcut.accepts(event, HardwareKeyboard.instance)) {
      widget.lock!();
      return .handled;
    }
    if (_help != null) {
      if (MKeys.primary(
        LogicalKeyboardKey.slash,
        platform: context.theme.platform,
      ).accepts(event, HardwareKeyboard.instance)) {
        _closeHelp();
        return .handled;
      }
      return .ignored;
    }
    if (_covered || _menuOpen) return .ignored;
    // Keep text editing and find-next local to the focused field.
    if (const [
          LogicalKeyboardKey.keyT,
          LogicalKeyboardKey.keyG,
        ].contains(event.logicalKey) &&
        FocusManager.instance.primaryFocus?.context
                ?.findAncestorWidgetOfExactType<MField>() !=
            null) {
      return .ignored;
    }
    for (final entry in _bindings.entries) {
      if (entry.key.accepts(event, HardwareKeyboard.instance)) {
        entry.value();
        return .handled;
      }
    }
    return .ignored;
  }

  Future<void> _openMenu() async {
    final anchor = widget.menuAnchor?.currentContext;
    if (anchor == null || _menuOpen || !widget.enabled || _covered) return;
    _menuOpen = true;
    _menuFocus = FocusManager.instance.primaryFocus;
    try {
      await MMenu.show<String>(anchor, entries: _windows);
    } finally {
      _menuOpen = false;
      _menuFocus = null;
    }
  }

  void _closeHelp() {
    final sheet = _help;
    if (sheet != null &&
        sheet.mounted &&
        ModalRoute.of(sheet)?.isCurrent == true) {
      Navigator.of(sheet).pop();
    }
  }

  Future<void> _toggleHelp(List<_ShortcutGroup> groups) async {
    if (_help != null) return _closeHelp();
    final anchor =
        widget.modalNavigator?.currentState?.overlay?.context ?? context;
    await MSheet.show<void>(
      anchor,
      width: MSheet.wideWidth,
      height: 760,
      builder: (sheet) {
        _help = sheet;
        return _ShortcutSheet(groups: groups, close: _closeHelp);
      },
    );
    _help = null;
  }

  Future<void> _launch(Uri uri) async {
    try {
      if (await launchUrl(uri)) return;
    } catch (_) {}
    if (mounted) toast.error(message: context.l10n.common.openFailed);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final platform = context.theme.platform;
    final mac = platform == TargetPlatform.macOS;
    final narrow = MediaQuery.sizeOf(context).width < sidebarBreakpoint;
    SingleActivator key(
      LogicalKeyboardKey k, {
      bool shift = false,
      bool alt = false,
    }) => MKeys.primary(k, shift: shift, alt: alt, platform: platform);
    _bindings = {
      if (!widget.settingsOpen && widget.dismissDrawer != null)
        const SingleActivator(LogicalKeyboardKey.escape): widget.dismissDrawer!,
    };
    final general = _ShortcutGroup(t.desktop.generalWindow);
    final navigation = _ShortcutGroup(t.desktop.navigationLayout);
    final diary = _ShortcutGroup(t.desktop.diaryList);
    final editing = _ShortcutGroup(t.desktop.editingFormat);
    final groups = [general, navigation, diary, editing];

    PlatformMenuItem item(
      String label,
      VoidCallback? action, {
      SingleActivator? shortcut,
      _ShortcutGroup? group,
      bool inSettings = false,
      bool early = true,
      bool toggleHelp = false,
      bool throughModal = false,
    }) {
      final available = widget.enabled && (!widget.settingsOpen || inSettings);
      void invoke() {
        if (mounted &&
            widget.enabled &&
            (throughModal || !_covered || _help != null && toggleHelp)) {
          action?.call();
        }
      }

      if (shortcut != null) {
        group?.add(toggleHelp ? t.desktop.openShortcuts : label, shortcut);
        if (available && action != null && early) _bindings[shortcut] = invoke;
      }
      return PlatformMenuItem(
        label: label,
        onSelected: available && action != null ? invoke : null,
        shortcut: shortcut,
      );
    }

    PlatformMenuItem edit(
      String label,
      LogicalKeyboardKey k,
      Intent fallback, {
      bool shift = false,
      _ShortcutGroup? group,
    }) {
      final chord = key(k, shift: shift);
      group?.add(label, chord);
      return PlatformMenuItem(
        label: label,
        shortcut: chord,
        onSelected: !widget.enabled
            ? null
            : () {
                final focus =
                    (_menuFocus ?? FocusManager.instance.primaryFocus)?.context;
                if (k == LogicalKeyboardKey.keyA &&
                    !widget.settingsOpen &&
                    !_covered &&
                    widget.selectEntries?.call() == true) {
                  return;
                }
                if (focus == null || !focus.mounted) return;
                final bindings = focus
                    .findAncestorWidgetOfExactType<Shortcuts>()
                    ?.shortcuts;
                final command = bindings?.entries
                    .where((e) {
                      final s = e.key;
                      return s is SingleActivator &&
                          s.trigger == k &&
                          s.shift == shift &&
                          s.meta == chord.meta &&
                          s.control == chord.control &&
                          !s.alt;
                    })
                    .firstOrNull
                    ?.value;
                Actions.maybeInvoke(focus, command ?? fallback);
              },
      );
    }

    VoidCallback? editor(DiaryCommand command) =>
        widget.editor == null ? null : () => widget.editor?.call(command);
    const keyboard = SelectionChangedCause.keyboard;
    final search = item(
      t.desktop.searchDiaries,
      widget.search,
      shortcut: key(LogicalKeyboardKey.keyK),
      group: general,
    );
    final create = item(
      t.app.homePageAddDiaryButton,
      widget.create,
      shortcut: key(LogicalKeyboardKey.keyN),
      group: general,
    );
    // The focused editor gets first use of primary+shift+S for strikethrough.
    final sync = item(
      t.sync.syncNow,
      widget.sync,
      shortcut: key(LogicalKeyboardKey.keyS, shift: true),
      group: general,
      early: false,
    );
    final settings = item(
      t.desktop.settingsMenu,
      () => widget.settings(null),
      shortcut: key(LogicalKeyboardKey.comma),
      group: general,
      inSettings: true,
    );
    _lockShortcut = key(LogicalKeyboardKey.keyL, shift: true);
    final lock = item(
      t.desktop.lockNow,
      widget.lock,
      shortcut: _lockShortcut,
      throughModal: true,
      early: false,
      group: general,
      inSettings: true,
    );
    final transfer = item(
      t.export.pageTitle,
      () => widget.settings(ExportRoute.path),
      shortcut: key(LogicalKeyboardKey.keyE, shift: true),
      group: general,
      inSettings: true,
    );
    final close = item(
      t.desktop.closeWindow,
      widget.close,
      shortcut: key(LogicalKeyboardKey.keyW),
      group: general,
    );
    final help = item(
      t.desktop.shortcuts,
      () => _toggleHelp(groups),
      toggleHelp: true,
      shortcut: key(LogicalKeyboardKey.slash),
      group: general,
    );
    final app = PlatformMenu(
      label: t.common.appName,
      menus: [
        item(
          t.app.about,
          () => widget.settings(AboutRoute.path),
          inSettings: true,
        ),
        settings,
        lock,
        const PlatformProvidedMenuItem(type: .servicesSubmenu),
        const PlatformProvidedMenuItem(type: .hide),
        const PlatformProvidedMenuItem(type: .hideOtherApplications),
        const PlatformProvidedMenuItem(type: .showAllApplications),
        const PlatformProvidedMenuItem(type: .quit),
      ],
    );
    final file = PlatformMenu(
      label: t.media.typeFile,
      menus: [
        create,
        sync,
        PlatformMenu(
          label: t.sync.lanSection,
          menus: [
            item(t.sync.lanSendTitle, () async {
              final anchor =
                  widget.modalNavigator?.currentState?.overlay?.context ??
                  context;
              if (await AppAuth.verify(anchor, .lanSend) &&
                  mounted &&
                  widget.enabled &&
                  anchor.mounted) {
                widget.settings(LanSendRoute.path);
              }
            }),
            item(
              t.sync.lanReceiveTitle,
              () => widget.settings(LanReceiveRoute.path),
            ),
          ],
        ),
        PlatformMenuItemGroup(
          members: [
            item(
              t.export.importMarkdown,
              () => widget.settings(ImportMarkdownRoute.path),
            ),
            item(t.export.restoreFromBackup, widget.restore),
            transfer,
          ],
        ),
        close,
      ],
    );
    final editMenu = PlatformMenu(
      label: t.diary.edit,
      menus: [
        edit(
          t.common.undo,
          LogicalKeyboardKey.keyZ,
          const UndoTextIntent(keyboard),
        ),
        edit(
          t.editor.toolbar.redo,
          LogicalKeyboardKey.keyZ,
          const RedoTextIntent(keyboard),
          shift: true,
        ),
        PlatformMenuItemGroup(
          members: [
            edit(
              t.desktop.cut,
              LogicalKeyboardKey.keyX,
              const CopySelectionTextIntent.cut(keyboard),
            ),
            edit(
              t.editor.content.codeCopy,
              LogicalKeyboardKey.keyC,
              CopySelectionTextIntent.copy,
            ),
            edit(
              t.desktop.paste,
              LogicalKeyboardKey.keyV,
              const PasteTextIntent(keyboard),
            ),
            edit(
              t.desktop.pastePlain,
              LogicalKeyboardKey.keyV,
              const PasteTextIntent(keyboard),
              shift: true,
              group: editing,
            ),
            edit(
              t.export.selectAll,
              LogicalKeyboardKey.keyA,
              const SelectAllTextIntent(keyboard),
            ),
          ],
        ),
        item(
          t.desktop.findPage,
          widget.find ?? editor(.find) ?? widget.search,
          shortcut: key(LogicalKeyboardKey.keyF),
          group: editing,
        ),
        item(
          t.desktop.findReplace,
          editor(.replace),
          shortcut: mac
              ? key(LogicalKeyboardKey.keyF, alt: true)
              : key(LogicalKeyboardKey.keyH),
          group: editing,
        ),
        search,
      ],
    );
    final view = PlatformMenu(
      label: t.desktop.viewMenu,
      menus: [
        item(
          t.desktop.sidebar,
          widget.toggleSidebar,
          shortcut: narrow
              ? key(LogicalKeyboardKey.keyB, shift: true)
              : mac
              ? const SingleActivator(
                  LogicalKeyboardKey.keyS,
                  control: true,
                  meta: true,
                )
              : key(LogicalKeyboardKey.backslash),
          group: navigation,
        ),
        item(
          t.desktop.toggleMetadata,
          widget.toggleMetadata,
          shortcut: key(LogicalKeyboardKey.keyI, shift: true),
          group: navigation,
        ),
        item(
          t.diary.knowledgeGraph,
          widget.graph,
          shortcut: key(LogicalKeyboardKey.keyG),
          group: navigation,
        ),
        PlatformMenu(
          label: t.app.themeMode,
          menus: [
            item(t.app.themeModeSystem, () => widget.theme(.system)),
            item(t.app.themeModeLight, () => widget.theme(.light)),
            item(t.app.themeModeDark, () => widget.theme(.dark)),
          ],
        ),
        PlatformMenuItemGroup(
          members: [
            for (final section in DesktopSection.values)
              item(
                section.label(t),
                () => widget.navigate(section),
                shortcut: key(DesktopSection.keys[section.index]),
              ),
          ],
        ),
      ],
    );
    for (final (start, end) in const [(0, 2), (3, 4), (5, 7)]) {
      final sections = DesktopSection.values.sublist(start, end + 1);
      String chord(int index) =>
          MKeys.label(key(DesktopSection.keys[index]), platform: platform);
      navigation.rows.add((
        sections.map((section) => section.label(t)).join(' / '),
        '${chord(start)} – ${chord(end)}',
        const [],
      ));
    }
    navigation.add(
      DesktopSection.recycle.label(t),
      key(DesktopSection.keys.last),
    );
    const today = SingleActivator(LogicalKeyboardKey.keyT);
    navigation.add('${t.app.meCalendar} · ${t.insights.today}', today);
    if (widget.enabled &&
        !widget.settingsOpen &&
        widget.calendarToday != null) {
      _bindings[today] = widget.calendarToday!;
    }
    diary.add(
      t.desktop.previousNext,
      const SingleActivator(LogicalKeyboardKey.arrowUp),
      const SingleActivator(LogicalKeyboardKey.arrowDown),
    );
    const linkTrigger = '[[';
    final link = item(t.desktop.insertLink, editor(.link));
    final entries = PlatformMenu(
      label: t.desktop.diaries,
      menus: [
        item(
          t.desktop.insertImage,
          editor(.image),
          shortcut: key(LogicalKeyboardKey.keyP, shift: true),
          group: editing,
        ),
        item(t.desktop.recordAudio, editor(.record)),
        link,
        PlatformMenuItemGroup(
          members: [
            item(t.desktop.moodWeather, editor(.metadata)),
            item(
              t.desktop.addTag,
              editor(.tags),
              shortcut: key(LogicalKeyboardKey.keyT, shift: true),
              group: diary,
            ),
          ],
        ),
        item(t.desktop.copyDiaryText, editor(.copy)),
        item(t.desktop.exportCurrent, editor(.export)),
        // The native menu must leave text deletion shortcuts to the editor.
        item(t.desktop.recycleDiary, widget.recycle),
      ],
    );
    diary.add(
      t.desktop.recycleDiary,
      key(mac ? LogicalKeyboardKey.backspace : LogicalKeyboardKey.delete),
    );
    diary.add(t.desktop.undoRecycle, key(LogicalKeyboardKey.keyZ));
    editing.rows.add((t.desktop.recordAudio, null, const []));
    editing.rows.add((link.label, linkTrigger, const []));
    final toolbar = t.editor.toolbar;
    for (final (label, k, shift) in [
      (toolbar.bold, LogicalKeyboardKey.keyB, false),
      (toolbar.italic, LogicalKeyboardKey.keyI, false),
      (toolbar.underline, LogicalKeyboardKey.keyU, false),
      (toolbar.highlight, LogicalKeyboardKey.keyH, true),
      if (!narrow) (toolbar.quote, LogicalKeyboardKey.keyB, true),
    ]) {
      editing.add(label, key(k, shift: shift));
    }
    final window = PlatformMenu(
      label: t.desktop.window,
      menus: const [
        PlatformProvidedMenuItem(type: .minimizeWindow),
        PlatformProvidedMenuItem(type: .zoomWindow),
        PlatformProvidedMenuItem(type: .toggleFullScreen),
        PlatformProvidedMenuItem(type: .arrangeWindowsInFront),
      ],
    );
    const repo = 'https://github.com/ZhuJHua/moodiary';
    final support = PlatformMenu(
      label: t.desktop.help,
      menus: [
        help,
        item(
          t.desktop.documentation,
          () => _launch(Uri.parse('https://docs.moodiary.net/')),
          shortcut: const SingleActivator(LogicalKeyboardKey.f1),
        ),
        item(
          mac ? t.desktop.showDataFinder : t.desktop.showDataExplorer,
          () => _launch(
            Uri.directory(PlatformService.get().applicationSupportPath),
          ),
        ),
        item(t.sync.logEntry, () => widget.settings(SyncLogRoute.path)),
        item(t.desktop.repository, () => _launch(Uri.parse(repo))),
        item(t.desktop.feedback, () => _launch(Uri.parse('$repo/issues/new'))),
      ],
    );
    final menus = [app, file, editMenu, view, entries, window, support];
    if (mac && PlatformProvidedMenuItem.hasMenu(.quit)) {
      return PlatformMenuBar(menus: menus, child: widget.child);
    }
    _windows = [
      for (final menu in [file, editMenu, view]) _submenu(menu),
      _submenu(entries, hints: {link: linkTrigger}),
      const MMenuDivider(),
      _leaf(settings),
      _leaf(help),
      _leaf(lock),
      _submenu(
        PlatformMenu(
          label: support.label,
          menus: [app.menus.first, ...support.menus.skip(1)],
        ),
      ),
      const MMenuDivider(),
      _leaf(
        item(
          t.desktop.quit,
          widget.close,
          shortcut: const SingleActivator(LogicalKeyboardKey.f4, alt: true),
          early: false,
        ),
      ),
    ];
    return _MenuScope(open: _openMenu, child: widget.child);
  }
}

// MMenu supports one cascading level. Expand nested LAN and theme commands
// under headers in the Windows submenu.
MMenuEntry<String> _submenu(
  PlatformMenu menu, {
  Map<PlatformMenuItem, String> hints = const {},
}) {
  List<MMenuEntry<String>> entries(List<PlatformMenuItem> items) => [
    for (final item in items)
      if (item is PlatformMenuItemGroup) ...[
        const MMenuDivider(),
        ...entries(item.members),
        const MMenuDivider(),
      ] else if (item is PlatformMenu) ...[
        MMenuHeader(item.label),
        ...entries(item.menus),
      ] else
        _leaf(item, hint: hints[item]),
  ];
  return MMenuEntry(
    value: menu.label,
    label: menu.label,
    submenu: entries(menu.menus),
  );
}

MMenuEntry<String> _leaf(PlatformMenuItem item, {String? hint}) => MMenuEntry(
  trailingText: hint,
  value: item.label,
  label: item.label,
  enabled: item.onSelected != null,
  onSelected: item.onSelected,
  shortcut: item.shortcut as SingleActivator?,
);

class _MenuScope extends InheritedWidget {
  const _MenuScope({required this.open, required super.child});
  final VoidCallback open;
  @override
  bool updateShouldNotify(_MenuScope oldWidget) => open != oldWidget.open;
}

class DesktopMenuButton extends StatelessWidget {
  const DesktopMenuButton({super.key});

  @override
  Widget build(BuildContext context) => MIconButton(
    icon: const Icon(LucideIcons.menu),
    tooltip: context.l10n.desktop.appMenu,
    onPressed: context.dependOnInheritedWidgetOfExactType<_MenuScope>()?.open,
  );
}
