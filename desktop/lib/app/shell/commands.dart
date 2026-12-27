import 'dart:async';

import 'package:flutter/services.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_diary/moodiary_diary.dart';
import 'package:moodiary_editor/moodiary_editor.dart';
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
    this.toggleList,
    required this.toggleMetadata,
    this.toggleFullScreen,
    required this.theme,
    this.modalNavigator,
    this.settingsSheet,
    this.lock,
    this.close,
    this.quit,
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
      quit,
      sync,
      restore,
      graph,
      recycle,
      calendarToday,
      toggleList,
      toggleFullScreen;
  final bool Function()? selectEntries;
  final ValueChanged<DiaryCommand>? editor;
  final GlobalKey<NavigatorState>? modalNavigator;
  final GlobalKey? settingsSheet;
  final bool enabled;
  final bool settingsOpen;
  final ValueChanged<DesktopSection> navigate;
  final VoidCallback search, create, toggleSidebar, toggleMetadata;
  final ValueChanged<String?> settings;
  final ValueChanged<MThemeMode> theme;
  final Widget child;

  @override
  State<DesktopCommands> createState() => DesktopCommandsState();
}

class DesktopCommandsState extends State<DesktopCommands> {
  late SingleActivator _lockShortcut;
  bool _hasPlatformMenu = false;
  Map<SingleActivator, VoidCallback> _bindings = {};
  List<PlatformMenuItem> _appMenu = const [];
  BuildContext? _help;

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

  bool _isEditableFocused() {
    final focus = FocusManager.instance.primaryFocus?.context;
    if (focus == null || !focus.mounted) return false;
    return focus.findAncestorWidgetOfExactType<MField>() != null ||
        focus.findAncestorStateOfType<EditableTextState>() != null ||
        focus.findAncestorWidgetOfExactType<MoodiaryEditor>() != null;
  }

  KeyEventResult _dispatch(KeyEvent event) {
    if (!widget.enabled || event is! KeyDownEvent) return .ignored;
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
    if (_covered) return .ignored;
    if (!_hasPlatformMenu &&
        MKeys.primary(
          LogicalKeyboardKey.keyA,
          platform: context.theme.platform,
        ).accepts(event, HardwareKeyboard.instance)) {
      if (!widget.settingsOpen &&
          !_isEditableFocused() &&
          widget.selectEntries?.call() == true) {
        return .handled;
      }
      return .ignored;
    }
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

  void _closeHelp() {
    final sheet = _help;
    if (sheet != null &&
        sheet.mounted &&
        ModalRoute.of(sheet)?.isCurrent == true) {
      Navigator.of(sheet).pop();
    }
  }

  /// Shows the menu bar's commands as one menu on platforms without a menu bar.
  Future<void> showAppMenu(BuildContext anchor) async {
    final command = await MMenu.show<VoidCallback?>(
      anchor,
      entries: _menuEntries(_appMenu),
    );
    command?.call();
  }

  // MMenu nests one level, so deeper submenus become titled groups.
  static List<MMenuEntry<VoidCallback?>> _menuEntries(
    List<PlatformMenuItem> items, {
    bool nested = false,
  }) => [
    for (final item in items)
      ...switch (item) {
        PlatformMenuItemGroup(:final members) => [
          const MMenuDivider(),
          ..._menuEntries(members, nested: nested),
          const MMenuDivider(),
        ],
        PlatformMenu(:final label, :final menus) when nested => [
          const MMenuDivider(),
          MMenuHeader(label),
          ..._menuEntries(menus, nested: true),
          const MMenuDivider(),
        ],
        PlatformMenu(:final label, :final menus) => [
          MMenuEntry(
            value: null,
            label: label,
            submenu: _menuEntries(menus, nested: true),
          ),
        ],
        PlatformMenuItem(:final label, :final onSelected, :final shortcut) => [
          MMenuEntry(
            value: onSelected,
            label: label,
            shortcut: shortcut as SingleActivator?,
            enabled: onSelected != null,
          ),
        ],
      },
  ];

  Future<void> _openLanSend() async {
    final anchor =
        widget.modalNavigator?.currentState?.overlay?.context ?? context;
    if (await AppAuth.verify(anchor, .lanSend) &&
        mounted &&
        widget.enabled &&
        anchor.mounted) {
      widget.settings(LanSendRoute.path);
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
    final platform = context.theme.platform;
    final isWindows = platform == TargetPlatform.windows;
    final hasPlatformMenu =
        platform == TargetPlatform.macOS &&
        PlatformProvidedMenuItem.hasMenu(.quit);
    _hasPlatformMenu = hasPlatformMenu;
    SingleActivator key(
      LogicalKeyboardKey k, {
      bool shift = false,
      bool alt = false,
    }) => MKeys.primary(k, shift: shift, alt: alt, platform: platform);
    _bindings = {
      if (!widget.settingsOpen && widget.dismissDrawer != null)
        const SingleActivator(LogicalKeyboardKey.escape): widget.dismissDrawer!,
    };
    final general = _ShortcutGroup(context.l10n.desktop.generalWindow);
    final navigation = _ShortcutGroup(context.l10n.desktop.navigationLayout);
    final diary = _ShortcutGroup(context.l10n.desktop.diaryList);
    final editing = _ShortcutGroup(context.l10n.desktop.editingFormat);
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
        group?.add(
          toggleHelp ? context.l10n.desktop.openShortcuts : label,
          shortcut,
        );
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
      bool earlyWithoutMenu = false,
      _ShortcutGroup? group,
    }) {
      final chord = key(k, shift: shift);
      group?.add(label, chord);
      void invoke() {
        final focus = FocusManager.instance.primaryFocus?.context;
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
      }

      if (!hasPlatformMenu && earlyWithoutMenu && widget.enabled) {
        _bindings[chord] = invoke;
      }
      return PlatformMenuItem(
        label: label,
        shortcut: chord,
        onSelected: !widget.enabled ? null : invoke,
      );
    }

    VoidCallback? editor(DiaryCommand command) =>
        widget.editor == null ? null : () => widget.editor?.call(command);
    const keyboard = SelectionChangedCause.keyboard;
    final search = item(
      context.l10n.desktop.searchDiaries,
      widget.search,
      shortcut: key(LogicalKeyboardKey.keyK),
      group: general,
    );
    final create = item(
      context.l10n.app.homePageAddDiaryButton,
      widget.create,
      shortcut: key(LogicalKeyboardKey.keyN),
      group: general,
    );
    // The focused editor gets first use of primary+shift+S for strikethrough.
    final sync = item(
      context.l10n.sync.syncNow,
      widget.sync,
      shortcut: key(LogicalKeyboardKey.keyS, shift: true),
      group: general,
      early: false,
    );
    final settings = item(
      context.l10n.desktop.settingsMenu,
      () => widget.settings(null),
      shortcut: key(LogicalKeyboardKey.comma),
      group: general,
      inSettings: true,
    );
    _lockShortcut = key(LogicalKeyboardKey.keyL, shift: true);
    final lock = item(
      context.l10n.desktop.lockNow,
      widget.lock,
      shortcut: _lockShortcut,
      throughModal: true,
      early: false,
      group: general,
      inSettings: true,
    );
    final transfer = item(
      context.l10n.export.pageTitle,
      () => widget.settings(ExportRoute.path),
      shortcut: key(LogicalKeyboardKey.keyE, shift: true),
      group: general,
      inSettings: true,
    );
    final close = item(
      context.l10n.desktop.closeWindow,
      widget.close,
      shortcut: key(LogicalKeyboardKey.keyW),
      group: general,
    );
    final help = item(
      context.l10n.desktop.shortcuts,
      () => _toggleHelp(groups),
      toggleHelp: true,
      shortcut: key(LogicalKeyboardKey.slash),
      group: general,
    );
    final app = PlatformMenu(
      label: context.l10n.common.appName,
      menus: [
        item(
          context.l10n.app.about,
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
      label: context.l10n.media.typeFile,
      menus: [
        create,
        sync,
        PlatformMenu(
          label: context.l10n.sync.lanSection,
          menus: [
            item(context.l10n.sync.lanSendTitle, _openLanSend),
            item(
              context.l10n.sync.lanReceiveTitle,
              () => widget.settings(LanReceiveRoute.path),
            ),
          ],
        ),
        PlatformMenuItemGroup(
          members: [
            item(
              context.l10n.export.importMarkdown,
              () => widget.settings(ImportMarkdownRoute.path),
            ),
            item(context.l10n.export.restoreFromBackup, widget.restore),
            transfer,
          ],
        ),
        close,
      ],
    );
    final editMenu = PlatformMenu(
      label: context.l10n.diary.edit,
      menus: [
        edit(
          context.l10n.common.undo,
          LogicalKeyboardKey.keyZ,
          const UndoTextIntent(keyboard),
        ),
        edit(
          context.l10n.editor.toolbar.redo,
          LogicalKeyboardKey.keyZ,
          const RedoTextIntent(keyboard),
          shift: true,
        ),
        PlatformMenuItemGroup(
          members: [
            edit(
              context.l10n.desktop.cut,
              LogicalKeyboardKey.keyX,
              const CopySelectionTextIntent.cut(keyboard),
            ),
            edit(
              context.l10n.editor.content.codeCopy,
              LogicalKeyboardKey.keyC,
              CopySelectionTextIntent.copy,
            ),
            edit(
              context.l10n.desktop.paste,
              LogicalKeyboardKey.keyV,
              const PasteTextIntent(keyboard),
            ),
            edit(
              context.l10n.desktop.pastePlain,
              LogicalKeyboardKey.keyV,
              const PasteTextIntent(keyboard),
              shift: true,
              earlyWithoutMenu: true,
              group: editing,
            ),
            edit(
              context.l10n.export.selectAll,
              LogicalKeyboardKey.keyA,
              const SelectAllTextIntent(keyboard),
            ),
          ],
        ),
        item(
          context.l10n.desktop.findPage,
          widget.find ?? editor(.find) ?? widget.search,
          shortcut: key(LogicalKeyboardKey.keyF),
          group: editing,
        ),
        item(
          context.l10n.desktop.findReplace,
          editor(.replace),
          shortcut: key(LogicalKeyboardKey.keyF, alt: true),
          group: isWindows ? null : editing,
        ),
        search,
      ],
    );
    if (isWindows) {
      final ctrlH = key(LogicalKeyboardKey.keyH);
      item(context.l10n.desktop.findReplace, editor(.replace), shortcut: ctrlH);
      editing.add(
        context.l10n.desktop.findReplace,
        ctrlH,
        key(LogicalKeyboardKey.keyF, alt: true),
      );
      editing.add(
        context.l10n.editor.toolbar.redo,
        key(LogicalKeyboardKey.keyY),
        key(LogicalKeyboardKey.keyZ, shift: true),
      );
    }
    final view = PlatformMenu(
      label: context.l10n.desktop.viewMenu,
      menus: [
        item(
          context.l10n.desktop.sidebar,
          widget.toggleSidebar,
          shortcut: key(LogicalKeyboardKey.keyB, shift: true),
          group: navigation,
        ),
        item(
          context.l10n.desktop.toggleList,
          widget.toggleList,
          shortcut: key(LogicalKeyboardKey.backslash),
          group: navigation,
        ),
        item(
          context.l10n.desktop.toggleMetadata,
          widget.toggleMetadata,
          shortcut: key(LogicalKeyboardKey.keyI, shift: true),
          group: navigation,
        ),
        item(
          context.l10n.diary.knowledgeGraph,
          widget.graph,
          shortcut: key(LogicalKeyboardKey.keyG),
          group: navigation,
        ),
        PlatformMenu(
          label: context.l10n.app.themeMode,
          menus: [
            item(context.l10n.app.themeModeSystem, () => widget.theme(.system)),
            item(context.l10n.app.themeModeLight, () => widget.theme(.light)),
            item(context.l10n.app.themeModeDark, () => widget.theme(.dark)),
          ],
        ),
        PlatformMenuItemGroup(
          members: [
            for (final section in DesktopSection.values)
              item(
                section.label(context),
                () => widget.navigate(section),
                shortcut: key(DesktopSection.keys[section.index]),
              ),
          ],
        ),
        if (isWindows)
          item(
            context.l10n.desktop.toggleFullScreen,
            widget.toggleFullScreen,
            shortcut: const SingleActivator(LogicalKeyboardKey.f11),
            group: general,
          ),
      ],
    );
    for (final (start, end) in const [(0, 2), (3, 4), (5, 7)]) {
      final sections = DesktopSection.values.sublist(start, end + 1);
      String chord(int index) =>
          MKeys.label(key(DesktopSection.keys[index]), platform: platform);
      navigation.rows.add((
        sections.map((section) => section.label(context)).join(' / '),
        '${chord(start)} – ${chord(end)}',
        const [],
      ));
    }
    navigation.add(
      DesktopSection.recycle.label(context),
      key(DesktopSection.keys.last),
    );
    const today = SingleActivator(LogicalKeyboardKey.keyT);
    navigation.add(
      '${context.l10n.app.meCalendar} · ${context.l10n.insights.today}',
      today,
    );
    if (widget.enabled &&
        !widget.settingsOpen &&
        widget.calendarToday != null) {
      _bindings[today] = widget.calendarToday!;
    }
    diary.add(
      context.l10n.desktop.previousNext,
      const SingleActivator(LogicalKeyboardKey.arrowUp),
      const SingleActivator(LogicalKeyboardKey.arrowDown),
    );
    const linkTrigger = '[[';
    final link = item(context.l10n.desktop.insertLink, editor(.link));
    final entries = PlatformMenu(
      label: context.l10n.diary.diaries,
      menus: [
        item(
          context.l10n.desktop.insertImage,
          editor(.image),
          shortcut: key(LogicalKeyboardKey.keyP, shift: true),
          group: editing,
        ),
        item(context.l10n.desktop.recordAudio, editor(.record)),
        link,
        PlatformMenuItemGroup(
          members: [
            item(context.l10n.desktop.moodWeather, editor(.metadata)),
            item(
              context.l10n.desktop.addTag,
              editor(.tags),
              shortcut: key(LogicalKeyboardKey.keyT, shift: true),
              group: diary,
            ),
          ],
        ),
        item(context.l10n.desktop.copyDiaryText, editor(.copy)),
        item(context.l10n.desktop.exportCurrent, editor(.export)),
        // The native menu must leave text deletion shortcuts to the editor.
        item(context.l10n.diary.recycleDiary, widget.recycle),
      ],
    );
    diary.add(
      context.l10n.diary.recycleDiary,
      MKeys.delete(platform: platform),
    );
    diary.add(context.l10n.desktop.undoRecycle, key(LogicalKeyboardKey.keyZ));
    editing.rows.add((context.l10n.desktop.recordAudio, null, const []));
    editing.rows.add((link.label, linkTrigger, const []));
    final toolbar = context.l10n.editor.toolbar;
    for (final (label, k, shift, alt) in [
      (toolbar.bold, LogicalKeyboardKey.keyB, false, false),
      (toolbar.italic, LogicalKeyboardKey.keyI, false, false),
      (toolbar.underline, LogicalKeyboardKey.keyU, false, false),
      (toolbar.highlight, LogicalKeyboardKey.keyH, true, false),
      (toolbar.inlineCode, LogicalKeyboardKey.keyE, false, false),
      (toolbar.codeBlock, LogicalKeyboardKey.keyC, false, true),
      (toolbar.orderedList, LogicalKeyboardKey.digit7, true, false),
      (toolbar.bulletList, LogicalKeyboardKey.digit8, true, false),
      (toolbar.task, LogicalKeyboardKey.digit9, true, false),
    ]) {
      editing.add(label, key(k, shift: shift, alt: alt));
    }
    final window = PlatformMenu(
      label: context.l10n.desktop.window,
      menus: const [
        PlatformProvidedMenuItem(type: .minimizeWindow),
        PlatformProvidedMenuItem(type: .zoomWindow),
        PlatformProvidedMenuItem(type: .toggleFullScreen),
        PlatformProvidedMenuItem(type: .arrangeWindowsInFront),
      ],
    );
    const repo = 'https://github.com/ZhuJHua/moodiary';
    final support = PlatformMenu(
      label: context.l10n.desktop.help,
      menus: [
        help,
        item(
          context.l10n.desktop.documentation,
          () => _launch(Uri.parse('https://docs.moodiary.net/')),
          shortcut: const SingleActivator(LogicalKeyboardKey.f1),
        ),
        item(
          isWindows
              ? context.l10n.desktop.showDataExplorer
              : context.l10n.desktop.showDataFinder,
          () => _launch(
            Uri.directory(PlatformService.get().applicationSupportPath),
          ),
        ),
        item(
          context.l10n.sync.logEntry,
          () => widget.settings(SyncLogRoute.path),
        ),
        item(context.l10n.desktop.repository, () => _launch(Uri.parse(repo))),
        item(
          context.l10n.desktop.feedback,
          () => _launch(Uri.parse('$repo/issues/new')),
        ),
      ],
    );
    _appMenu = [
      file,
      view,
      support,
      PlatformMenuItemGroup(members: [settings, if (widget.lock != null) lock]),
      item(context.l10n.desktop.trayQuit, widget.quit),
    ];
    final menus = [app, file, editMenu, view, entries, window, support];
    if (hasPlatformMenu) {
      return PlatformMenuBar(menus: menus, child: widget.child);
    }
    return widget.child;
  }
}
