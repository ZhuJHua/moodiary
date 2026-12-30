import 'dart:async';

import 'package:flutter/services.dart';

import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:mui/mui.dart';

import '../editor/editor_widget.dart';
import 'toolbar_button.dart';

class EditorFindBar extends StatefulWidget {
  final MoodiaryEditorController controller;
  final bool editable;
  final Object? tapGroup;

  const EditorFindBar({
    super.key,
    required this.controller,
    required this.editable,
    this.tapGroup,
  });

  @override
  State<EditorFindBar> createState() => _EditorFindBarState();
}

class _EditorFindBarState extends State<EditorFindBar> {
  final _queryFocus = FocusNode();
  final _replaceFocus = FocusNode();
  final _query = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _queryFocus.requestFocus();
    });
  }

  final _replacement = TextEditingController();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _queryFocus.dispose();
    _replaceFocus.dispose();
    _query.dispose();
    _replacement.dispose();
    super.dispose();
  }

  void _onQuery(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 200), () {
      widget.controller.exec(.search, {'query': value});
    });
  }

  bool _composing(TextEditingController controller) {
    final range = controller.value.composing;
    return range.isValid && !range.isCollapsed;
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: widget.controller.replaceOpen,
    builder: (context, replacing, _) => _bar(context, replacing),
  );

  Widget _bar(BuildContext context, bool replacing) {
    final t = context.l10n.editor.toolbar;
    final theme = context.theme;
    final colors = theme.colors;
    final pointer = theme.density.mode == .pointer;
    final c = widget.controller;
    return Focus(
      onKeyEvent: (_, event) {
        final keyboard = HardwareKeyboard.instance;
        final enterKey =
            !keyboard.isMetaPressed &&
            !keyboard.isControlPressed &&
            !keyboard.isAltPressed &&
            (event.logicalKey == LogicalKeyboardKey.enter ||
                event.logicalKey == LogicalKeyboardKey.numpadEnter);
        if (enterKey && _queryFocus.hasFocus && !_composing(_query)) {
          if (event is KeyDownEvent || event is KeyRepeatEvent) {
            c.exec(keyboard.isShiftPressed ? .searchPrev : .searchNext);
          }
          return KeyEventResult.handled;
        }
        if (enterKey &&
            !keyboard.isShiftPressed &&
            _replaceFocus.hasFocus &&
            !_composing(_replacement)) {
          if (event is KeyDownEvent || event is KeyRepeatEvent) {
            c.exec(.replace, {'text': _replacement.text});
          }
          return KeyEventResult.handled;
        }
        final next =
            event.logicalKey == LogicalKeyboardKey.f3 ||
            (event.logicalKey == LogicalKeyboardKey.keyG &&
                (keyboard.isMetaPressed || keyboard.isControlPressed));
        if (event.logicalKey != LogicalKeyboardKey.escape && !next) {
          return KeyEventResult.ignored;
        }
        if (event is KeyDownEvent) {
          if (next) {
            c.exec(keyboard.isShiftPressed ? .searchPrev : .searchNext);
          } else {
            c.closeSearch();
          }
        }
        return KeyEventResult.handled;
      },
      child: Container(
        padding: pointer
            ? const .fromLTRB(12, 6, 8, 6)
            : const .fromLTRB(12, 4, 4, 8),
        decoration: BoxDecoration(
          color: colors.background,
          border: Border(bottom: BorderSide(color: colors.divider, width: 1)),
        ),
        child: Column(
          mainAxisSize: .min,
          spacing: pointer ? 6 : 8,
          children: [
            Row(
              spacing: pointer ? 4 : 0,
              children: [
                Expanded(
                  child: MField(
                    groupId: widget.tapGroup,
                    controller: _query,
                    focusNode: _queryFocus,
                    hintText: t.findHint,
                    autofocus: true,
                    minHeight: pointer ? 30 : null,
                    leading: pointer
                        ? const Icon(LucideIcons.search, size: 14)
                        : null,
                    textInputAction: .search,
                    onChanged: _onQuery,
                    onSubmitted: (_) => c.exec(.searchNext),
                  ),
                ),
                ValueListenableBuilder(
                  valueListenable: c.search,
                  builder: (context, search, _) {
                    final total = search?.total ?? 0;
                    return Row(
                      mainAxisSize: .min,
                      children: [
                        if (search != null && search.query.isNotEmpty)
                          Padding(
                            padding: const .symmetric(horizontal: 8),
                            child: Text(
                              t.matchCount(
                                current: search.current,
                                total: total,
                              ),
                              style: theme
                                  .typography
                                  .labelMedium
                                  .textMuted
                                  .tabular,
                            ),
                          ),
                        ToolbarIconButton(
                          icon: LucideIcons.chevronUp,
                          tooltip: t.previousMatch,
                          onTap: total > 0 ? () => c.exec(.searchPrev) : null,
                        ),
                        ToolbarIconButton(
                          icon: LucideIcons.chevronDown,
                          tooltip: t.nextMatch,
                          onTap: total > 0 ? () => c.exec(.searchNext) : null,
                        ),
                      ],
                    );
                  },
                ),
                if (widget.editable)
                  ToolbarIconButton(
                    icon: LucideIcons.replace,
                    tooltip: t.toggleReplace,
                    tone: replacing ? .on : .plain,
                    onTap: c.toggleReplace,
                  ),
                ToolbarIconButton(
                  icon: LucideIcons.x,
                  tooltip: t.closeFind,
                  onTap: c.closeSearch,
                ),
              ],
            ),
            if (replacing && widget.editable)
              Row(
                spacing: 4,
                children: [
                  Expanded(
                    child: MField(
                      groupId: widget.tapGroup,
                      controller: _replacement,
                      focusNode: _replaceFocus,
                      hintText: t.replaceHint,
                      minHeight: pointer ? 30 : null,
                      textInputAction: .done,
                      onSubmitted: (_) =>
                          c.exec(.replace, {'text': _replacement.text}),
                    ),
                  ),
                  MButton(
                    variant: pointer ? .neutral : .plain,
                    size: pointer ? .sm : .md,
                    label: t.replace,
                    onPressed: () =>
                        c.exec(.replace, {'text': _replacement.text}),
                  ),
                  MButton(
                    variant: pointer ? .neutral : .plain,
                    size: pointer ? .sm : .md,
                    label: t.replaceAll,
                    onPressed: () =>
                        c.exec(.replaceAll, {'text': _replacement.text}),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
