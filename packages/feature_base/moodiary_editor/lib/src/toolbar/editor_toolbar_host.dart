import 'dart:async';

import 'package:mui/mui.dart';
import 'package:path/path.dart' as p;

import '../ime/ime_panel.dart';
import '../moodiary_editor.dart';
import 'context_items.dart';
import 'divider_picker.dart';
import 'editor_command.dart';
import 'editor_state.dart';
import 'editor_toolbar.dart';
import 'find_bar.dart';
import 'floating_bars.dart';
import 'format_panel.dart';
import 'insert_panel.dart';
import 'link_sheet.dart';
import 'toolbar_button.dart';
import 'toolbar_tools.dart';

class EditorToolbarHost extends StatefulWidget {
  final MoodiaryEditorController controller;
  final bool editable;
  final bool canTakePhoto;
  final Future<void> Function(InsertItem item) onInsertMedia;
  final Widget child;
  final Widget? statusBar;
  final bool showBottomToolbar;

  const EditorToolbarHost({
    super.key,
    required this.controller,
    required this.editable,
    this.canTakePhoto = true,
    required this.onInsertMedia,
    required this.child,
    this.statusBar,
    this.showBottomToolbar = true,
  });

  @override
  State<EditorToolbarHost> createState() => _EditorToolbarHostState();
}

class _EditorToolbarHostState extends State<EditorToolbarHost> {
  late List<ToolbarTool> _tools = ToolbarPrefs.load();
  ToolbarPopover? _popover;

  MoodiaryEditorController get _c => widget.controller;
  ImePanelController<EditorPanel> get _panel => _c.panel;
  EditorState get _state => _c.state.value;
  bool get _editable => widget.editable && !_state.contentError;

  @override
  void initState() {
    super.initState();
    _c.dismissTransient = _dismissTransient;
    _c.insertItem = _onInsert;
    _c.state.addListener(_onState);
    _c.focusTarget.addListener(_onState);
  }

  @override
  void didUpdateWidget(covariant EditorToolbarHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.dismissTransient = null;
      oldWidget.controller.insertItem = null;
      widget.controller.dismissTransient = _dismissTransient;
      widget.controller.insertItem = _onInsert;
      oldWidget.controller.state.removeListener(_onState);
      oldWidget.controller.focusTarget.removeListener(_onState);
      widget.controller.state.addListener(_onState);
      widget.controller.focusTarget.addListener(_onState);
    }
    if (!oldWidget.editable && widget.editable) _tools = ToolbarPrefs.load();
  }

  @override
  void dispose() {
    _c.dismissTransient = null;
    _c.insertItem = null;
    _c.state.removeListener(_onState);
    _c.focusTarget.removeListener(_onState);
    super.dispose();
  }

  void _exec(EditorCommand command, [Map<String, Object?>? args]) {
    unawaited(_c.exec(command, args));
  }

  void _onState() {
    final s = _state;
    final focused = _c.focusTarget.value == .editor;
    // A block selected while typing (e.g. Backspace onto an image) keeps the
    // keyboard, so the next key deletes it or types after it. Only with the
    // keyboard down does the block panel take its place.
    if (s.selection == .node) {
      if (_panel.type == .none) _panel.showPanel(.block);
    } else if (_panel.panel == .block) {
      focused ? _panel.showKeyboard() : _panel.hide();
    }
    final popover = switch (_popover) {
      .width when s.nodeType == .image || s.nodeType == .video => _popover,
      .divider when s.nodeType == .horizontalRule => _popover,
      .table when s.inTable => _popover,
      _ => null,
    };
    if (popover != _popover) setState(() => _popover = popover);
  }

  bool get _editing =>
      _c.focusTarget.value == .editor || _panel.type == .custom;

  void _togglePanel(EditorPanel panel) {
    if (_panel.panel == panel) {
      _panel.showKeyboard();
    } else {
      _panel.showPanel(panel);
    }
  }

  void _togglePopover(ToolbarPopover popover) =>
      setState(() => _popover = _popover == popover ? null : popover);

  Future<void> _onKeyboardToggle() async {
    if (_panel.type == .keyboard) {
      _panel.hide();
      return;
    }
    if (_state.selection == .node) await _c.exec(.caretAfterNode);
    _panel.showKeyboard();
    if (_c.focusTarget.value != .editor) await _c.focus();
  }

  bool _dismissTransient() {
    if (_popover == null) return false;
    setState(() => _popover = null);
    return true;
  }

  Future<void> _editLink() => _c.editLink(context);

  Future<T> _suspendForBlock<T>(Future<T> Function() open) async {
    final unfocused = _c.focusTarget.value != .editor;
    try {
      return await _c.withInputSuspended(open);
    } finally {
      if (unfocused && mounted) _onState();
    }
  }

  Future<void> _pickDividerStyle(HorizontalRuleVariant variant) async {
    String? label;
    if (variant == .text) {
      label = await _suspendForBlock(
        () async => mounted
            ? showDividerLabelSheet(
                context,
                _state.node?.attrs['label'] as String?,
              )
            : null,
      );
      if (label == null || !mounted) return;
    }
    await _c.exec(.setHorizontalRule, {
      'variant': variant.name,
      'label': label,
    });
  }

  Future<void> _renameMedia() async {
    final node = _state.node;
    if (node == null) return;
    final current = node.attrs['name'] as String?;
    final attachment = node.type == .attachment;
    final (stem, ext) = attachment
        ? splitAttachmentName(current ?? '', node.attrs['src'] as String? ?? '')
        : (current, '');
    final input = await _suspendForBlock(
      () async => mounted
          ? showMediaNameSheet(
              context,
              stem,
              required: attachment,
              suffix: ext.isEmpty ? null : ext,
            )
          : null,
    );
    if (input == null || !mounted) return;
    final name = input.isEmpty ? null : '$input$ext';
    if (name == current) return;
    await _c.exec(.setMediaName, {'name': name});
  }

  void _onInsert(InsertItem item) {
    if (item.media) {
      unawaited(widget.onInsertMedia(item));
      return;
    }
    switch (item) {
      case .table:
        _exec(.insertTable);
      case .divider:
        _exec(.insertHorizontalRule);
      case .quote:
        _exec(.insertBlockquote);
      case .codeBlock:
        _exec(.insertCodeBlock);
      case .task:
        _exec(.insertTaskList);
      case .diaryLink:
        _exec(.insertDiaryLink);
      default:
    }
    _panel.showKeyboard();
  }

  void _onTool(ToolbarTool tool) {
    switch (tool) {
      case .insert:
        _togglePanel(.insert);
      case .format:
        _togglePanel(.format);
      case .task:
        _exec(.toggleTaskList);
      case .image:
        unawaited(widget.onInsertMedia(.gallery));
      case .link:
        unawaited(_editLink());
      case .diaryLink:
        _exec(.insertDiaryLink);
      case .bold:
        _exec(.toggleBold);
      case .italic:
        _exec(.toggleItalic);
      case .underline:
        _exec(.toggleUnderline);
      case .strike:
        _exec(.toggleStrike);
      case .highlight:
        _exec(.toggleHighlight);
      case .inlineCode:
        _exec(.toggleCode);
      case .bulletList:
        _exec(.toggleBulletList);
      case .orderedList:
        _exec(.toggleOrderedList);
      case .quote:
        _exec(.toggleBlockquote);
      case .codeBlock:
        _exec(.toggleCodeBlock);
      case .table:
        _exec(.insertTable);
      case .divider:
        _exec(.insertHorizontalRule);
      case .camera:
        unawaited(widget.onInsertMedia(.camera));
      case .video:
        unawaited(widget.onInsertMedia(.video));
      case .record:
        unawaited(widget.onInsertMedia(.record));
      case .audio:
        unawaited(widget.onInsertMedia(.audio));
      case .attachment:
        unawaited(widget.onInsertMedia(.attachment));
      case .clearFormat:
        _exec(.clearFormatting);
    }
  }

  static const _markTools = {
    ToolbarTool.bold,
    ToolbarTool.italic,
    ToolbarTool.underline,
    ToolbarTool.strike,
    ToolbarTool.highlight,
    ToolbarTool.inlineCode,
  };

  ToolbarButtonTone _toneOf(ToolbarTool tool) {
    final s = _state;
    final on = switch (tool) {
      .insert => _panel.panel == .insert,
      .format => _panel.panel == .format,
      _ => false,
    };
    if (on) return .on;
    final active = switch (tool) {
      .task => s.list == .task,
      .link => s.link != null,
      .bold => s.has(.bold),
      .italic => s.has(.italic),
      .underline => s.has(.underline),
      .strike => s.has(.strike),
      .highlight => s.has(.highlight),
      .inlineCode => s.has(.code),
      .bulletList => s.list == .bullet,
      .orderedList => s.list == .ordered,
      .quote => s.block == .blockquote,
      .codeBlock => s.block == .codeBlock,
      _ => false,
    };
    return active ? .active : .plain;
  }

  bool _enabledOf(ToolbarTool tool) => switch (tool) {
    .table => !_state.inTable,
    _ => true,
  };

  Widget? _floating() {
    final s = _state;
    final link = s.link;
    if (link != null &&
        s.selection == .caret &&
        _panel.type != .custom &&
        _c.focusTarget.value == .editor) {
      return LinkBar(
        href: link.href,
        onOpen: () => _exec(.openLink),
        onCopy: () => _exec(.copyLink),
        onEdit: () => unawaited(_editLink()),
        onRemove: () => _exec(.unsetLink),
      );
    }
    switch (_popover) {
      case .width:
        final percent = s.node?.attrs['widthPercent'];
        return WidthPicker(
          current: percent is num ? percent.toInt() : null,
          onPreview: (p) => _exec(.previewMediaWidth, {'percent': p}),
          onPick: (p) => _exec(.setMediaWidth, {'percent': p}),
        );
      case .divider:
        return DividerPicker(
          current: HorizontalRuleVariant.values
              .asNameMap()[s.node?.attrs['variant']],
          onPick: (v) => unawaited(_pickDividerStyle(v)),
        );
      case .table:
        return Center(
          child: TableMenuBar(
            onToggleHeader: () => _exec(.tableToggleHeaderRow),
            onDelete: () => _exec(.tableDelete),
          ),
        );
      case null:
        return null;
    }
  }

  Widget _buildPanel(BuildContext context, EditorPanel panel) {
    final colors = context.theme.colors;
    final s = _state;
    Widget sheet(Widget child) =>
        ColoredBox(color: colors.fillSubtle, child: child);
    return switch (panel) {
      .block => const SizedBox.shrink(),
      .insert => sheet(
        InsertPanel(
          inTable: s.inTable,
          canTakePhoto: widget.canTakePhoto,
          onInsert: _onInsert,
        ),
      ),
      .format => sheet(
        ValueListenableBuilder(
          valueListenable: _c.state,
          builder: (_, state, _) => FormatPanel(state: state, exec: _exec),
        ),
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final changes = Listenable.merge([_c.state, _c.focusTarget, _panel]);
    return Column(
      children: [
        ValueListenableBuilder(
          valueListenable: _c.searchOpen,
          builder: (_, open, _) => open
              ? ValueListenableBuilder(
                  valueListenable: _c.state,
                  builder: (_, _, _) =>
                      EditorFindBar(controller: _c, editable: _editable),
                )
              : const SizedBox.shrink(),
        ),
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(child: widget.child),
              Positioned(
                left: 10,
                right: 10,
                bottom: 8,
                child: ListenableBuilder(
                  listenable: changes,
                  builder: (_, _) => _editable
                      ? _floating() ?? const SizedBox.shrink()
                      : const SizedBox.shrink(),
                ),
              ),
            ],
          ),
        ),
        if (widget.showBottomToolbar)
          ListenableBuilder(
            listenable: changes,
            builder: (context, _) {
              if (!_editable) return const SizedBox.shrink();
              final inCode = _state.inCodeBlock;
              final toolbarContext = buildToolbarContext(
                context,
                state: _state,
                exec: _exec,
                popover: _popover,
                onTogglePopover: _togglePopover,
                onRenameMedia: () => unawaited(_renameMedia()),
              );
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.statusBar case final status?)
                    Container(
                      height: 28,
                      padding: const .symmetric(horizontal: 16),
                      color: colors.background,
                      child: status,
                    ),
                  if (_editing)
                    EditorToolbar(
                      contextKind: toolbarContext.kind,
                      contextItems: toolbarContext.items,
                      tools: switch (toolbarContext.kind) {
                        .text => ToolbarTool.selection,
                        .block => const [],
                        _ => [
                          for (final tool in _tools)
                            if ((widget.canTakePhoto || tool != .camera) &&
                                !(inCode && _markTools.contains(tool)))
                              tool,
                        ],
                      },
                      toneOf: _toneOf,
                      enabledOf: _enabledOf,
                      onTool: _onTool,
                      keyboardShown: _panel.type == .keyboard,
                      onKeyboardToggle: () => unawaited(_onKeyboardToggle()),
                    ),
                  ImePanelContainer<EditorPanel>(
                    controller: _panel,
                    target: _c.imeTarget,
                    compact: (panel) => panel == .block,
                    panelBuilder: _buildPanel,
                    backgroundColor: _c.panelOpen
                        ? colors.fillSubtle
                        : colors.background,
                  ),
                ],
              );
            },
          ),
      ],
    );
  }
}

// 扩展名跟着实际文件走；存盘时不安全的扩展名被换成 .bin，那时只能信名称里的
@visibleForTesting
(String, String) splitAttachmentName(String name, String src) {
  final real = p.extension(src);
  final own = p.extension(name);
  final ext = real.isEmpty || real == '.bin' || own.toLowerCase() == real
      ? own
      : real;
  final stem = own.isNotEmpty && own == ext
      ? name.substring(0, name.length - own.length)
      : name;
  return (stem, ext);
}
