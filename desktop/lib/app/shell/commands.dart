import 'package:flutter/services.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:mui/mui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'navigation.dart';

class DesktopCommands extends StatelessWidget {
  const DesktopCommands({
    super.key,
    required this.enabled,
    this.settingsOpen = false,
    required this.navigate,
    required this.search,
    required this.create,
    required this.settings,
    required this.toggleSidebar,
    required this.toggleMetadata,
    required this.theme,
    required this.child,
  });
  final bool enabled;
  final bool settingsOpen;
  final ValueChanged<DesktopSection> navigate;
  final VoidCallback search, create, toggleSidebar, toggleMetadata;
  final ValueChanged<String?> settings;
  final ValueChanged<MThemeMode> theme;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final platform = context.theme.platform;
    SingleActivator key(LogicalKeyboardKey k, {bool shift = false}) =>
        MKeys.primary(k, shift: shift, platform: platform);
    final shortcuts = <ShortcutActivator, VoidCallback>{};
    PlatformMenuItem item(
      String label,
      VoidCallback action, [
      SingleActivator? shortcut,
      bool inSettings = false,
    ]) {
      final available = enabled && (!settingsOpen || inSettings);
      if (shortcut != null && available) shortcuts[shortcut] = action;
      return PlatformMenuItem(
        label: label,
        onSelected: available ? action : null,
        shortcut: shortcut,
      );
    }

    PlatformMenuItem edit(
      String label,
      LogicalKeyboardKey k,
      Intent fallback, {
      bool shift = false,
    }) {
      final chord = key(k, shift: shift);
      return PlatformMenuItem(
        label: label,
        shortcut: chord,
        onSelected: !enabled
            ? null
            : () {
                final focus = FocusManager.instance.primaryFocus?.context;
                if (focus == null) return;
                // Use the focused editor's shortcut intent, including Tiptap's own
                // selection/clipboard commands. Standard fields use Flutter intents.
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

    const keyboard = SelectionChangedCause.keyboard;
    final menus = <PlatformMenuItem>[
      PlatformMenu(
        label: t.common.appName,
        menus: [
          item(t.app.about, () => settings(AboutRoute.path), null, true),
          item(
            t.desktop.preferences,
            () => settings(null),
            key(LogicalKeyboardKey.comma),
            true,
          ),
          const PlatformProvidedMenuItem(type: .servicesSubmenu),
          const PlatformProvidedMenuItem(type: .hide),
          const PlatformProvidedMenuItem(type: .hideOtherApplications),
          const PlatformProvidedMenuItem(type: .showAllApplications),
          const PlatformProvidedMenuItem(type: .quit),
        ],
      ),
      PlatformMenu(
        label: t.media.typeFile,
        menus: [
          item(
            t.app.homePageAddDiaryButton,
            create,
            key(LogicalKeyboardKey.keyN),
          ),
          item(
            t.export.pageTitle,
            () => settings(ExportRoute.path),
            key(LogicalKeyboardKey.keyE, shift: true),
            true,
          ),
        ],
      ),
      PlatformMenu(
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
            t.export.selectAll,
            LogicalKeyboardKey.keyA,
            const SelectAllTextIntent(keyboard),
          ),
          item(t.diary.search, search, key(LogicalKeyboardKey.keyF)),
        ],
      ),
      PlatformMenu(
        label: t.diary.viewModeTitle,
        menus: [
          item(
            t.desktop.sidebar,
            toggleSidebar,
            key(LogicalKeyboardKey.keyB, shift: true),
          ),
          item(
            t.desktop.toggleMetadata,
            toggleMetadata,
            key(LogicalKeyboardKey.keyI, shift: true),
          ),
          PlatformMenu(
            label: t.app.themeMode,
            menus: [
              item(t.app.themeModeSystem, () => theme(.system)),
              item(t.app.themeModeLight, () => theme(.light)),
              item(t.app.themeModeDark, () => theme(.dark)),
            ],
          ),
          PlatformMenuItemGroup(
            members: [
              for (final section in DesktopSection.values.take(
                DesktopSection.keys.length,
              ))
                item(
                  section.label(t),
                  () => navigate(section),
                  key(DesktopSection.keys[section.index]),
                ),
            ],
          ),
        ],
      ),
      PlatformMenu(
        label: t.desktop.window,
        menus: const [
          PlatformProvidedMenuItem(type: .minimizeWindow),
          PlatformProvidedMenuItem(type: .zoomWindow),
          PlatformProvidedMenuItem(type: .toggleFullScreen),
          PlatformProvidedMenuItem(type: .arrangeWindowsInFront),
        ],
      ),
      PlatformMenu(
        label: t.desktop.help,
        menus: [
          item(
            t.desktop.help,
            () => launchUrl(Uri.parse('https://docs.moodiary.net/')),
            const SingleActivator(LogicalKeyboardKey.f1),
          ),
        ],
      ),
    ];
    if (enabled && !settingsOpen) {
      shortcuts[key(LogicalKeyboardKey.keyK)] = search;
    }
    final commands = _WindowShortcuts(bindings: shortcuts, child: child);
    return PlatformProvidedMenuItem.hasMenu(.quit)
        ? PlatformMenuBar(menus: menus, child: commands)
        : commands;
  }
}

/// Reserve the window commands before focused controls handle their own
/// bindings (for example the editor also binds primary+K and primary+F).
class _WindowShortcuts extends StatefulWidget {
  const _WindowShortcuts({required this.bindings, required this.child});

  final Map<ShortcutActivator, VoidCallback> bindings;
  final Widget child;

  @override
  State<_WindowShortcuts> createState() => _WindowShortcutsState();
}

class _WindowShortcutsState extends State<_WindowShortcuts> {
  @override
  void initState() {
    super.initState();
    FocusManager.instance.addEarlyKeyEventHandler(_dispatch);
  }

  KeyEventResult _dispatch(KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    for (final entry in widget.bindings.entries) {
      if (entry.key.accepts(event, HardwareKeyboard.instance)) {
        Actions.invoke(context, VoidCallbackIntent(entry.value));
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  @override
  void dispose() {
    FocusManager.instance.removeEarlyKeyEventHandler(_dispatch);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
