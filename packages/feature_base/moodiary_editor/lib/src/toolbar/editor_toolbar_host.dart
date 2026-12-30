import 'dart:async';

import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:path/path.dart' as p;

import '../editor/editor_widget.dart';
import '../ime/ime_panel.dart';
import 'context_items.dart';
import 'divider_picker.dart';
import 'editor_command.dart';
import 'editor_state.dart';
import 'find_bar.dart';
import 'floating_bars.dart';
import 'insert_item.dart';
import 'link_sheet.dart';
import 'mobile_editor_frame.dart';

class EditorToolbarHost extends StatefulWidget {
  final MoodiaryEditorController controller;
  final bool editable;
  final Future<void> Function(InsertItem item) onInsertMedia;
  final PhotoLibrary? library;
  final ValueChanged<List<PhotoAsset>>? onInsertPhotos;
  final PhotoCamera? camera;
  final Widget child;
  final bool showBottomToolbar;

  const EditorToolbarHost({
    super.key,
    required this.controller,
    required this.editable,
    this.library,
    this.onInsertPhotos,
    this.camera,
    required this.onInsertMedia,
    required this.child,
    this.showBottomToolbar = true,
  });

  @override
  State<EditorToolbarHost> createState() => _EditorToolbarHostState();
}

class _EditorToolbarHostState extends State<EditorToolbarHost> {
  final _mobile = GlobalKey<MobileEditorFrameState>();
  ToolbarPopover? _popover;
  MoodiaryEditorController get _c => widget.controller;
  ImePanelController<EditorPanel> get _panel => _c.panel;
  EditorState get _state => _c.state.value;
  bool get _editable => widget.editable && !_state.contentError;

  @override
  void initState() {
    super.initState();
    _attach(_c);
  }

  void _attach(MoodiaryEditorController editor) {
    editor
      ..state.addListener(_syncPopover)
      ..dismissTransient = _dismissTransient
      ..insertItem = _insertItem;
  }

  void _detach(MoodiaryEditorController editor) {
    editor
      ..state.removeListener(_syncPopover)
      ..dismissTransient = null
      ..insertItem = null;
  }

  @override
  void didUpdateWidget(covariant EditorToolbarHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _detach(oldWidget.controller);
      _attach(_c);
    }
  }

  @override
  void dispose() {
    _detach(_c);
    super.dispose();
  }

  void _exec(EditorCommand command, [Map<String, Object?>? args]) {
    unawaited(_c.exec(command, args));
  }

  void _syncPopover() {
    final s = _state;
    final popover = switch (_popover) {
      .width when s.nodeType == .image || s.nodeType == .video => _popover,
      .divider when s.nodeType == .horizontalRule => _popover,
      .table when s.inTable => _popover,
      _ => null,
    };
    if (popover != _popover) setState(() => _popover = popover);
  }

  void _togglePopover(ToolbarPopover popover) =>
      setState(() => _popover = _popover == popover ? null : popover);

  bool _dismissTransient() {
    if (_mobile.currentState?.dismissAlbum() ?? false) return true;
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
      if (unfocused && mounted) _mobile.currentState?.syncPanel();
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

  void _insertItem(InsertItem item) =>
      (_mobile.currentState?.insert ?? _onInsert)(item);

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
        final menu = TableMenuBar(
          onToggleHeader: () => _exec(.tableToggleHeaderRow),
          onDelete: () => _exec(.tableDelete),
        );
        return widget.showBottomToolbar
            ? FittedBox(fit: .scaleDown, child: menu)
            : Center(child: menu);
      case null:
        return null;
    }
  }

  Widget _document(BuildContext context, Widget? child) {
    final floating = _editable ? _floating() : null;
    final document = Stack(
      children: [
        Positioned.fill(child: child!),
        if (floating != null)
          if (widget.showBottomToolbar)
            Positioned.fill(
              child: Align(
                alignment: .bottomCenter,
                child: SingleChildScrollView(
                  primary: false,
                  padding: const .all(8),
                  child: floating,
                ),
              ),
            )
          else
            Positioned(left: 10, right: 10, bottom: 8, child: floating),
      ],
    );
    if (!widget.showBottomToolbar) return document;
    return MobileEditorFrame(
      key: _mobile,
      controller: _c,
      editable: widget.editable,
      library: widget.library,
      camera: widget.camera,
      onInsert: _onInsert,
      onInsertPhotos: widget.onInsertPhotos,
      toolbar: buildToolbarContext(
        context,
        state: _state,
        exec: _exec,
        popover: _popover,
        onTogglePopover: _togglePopover,
        onRenameMedia: () => unawaited(_renameMedia()),
      ),
      document: document,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        ValueListenableBuilder(
          valueListenable: _c.searchOpen,
          builder: (_, open, _) => open
              ? ValueListenableBuilder(
                  valueListenable: _c.state,
                  builder: (_, _, _) => EditorFindBar(
                    controller: _c,
                    editable: _editable,
                    tapGroup: widget.showBottomToolbar ? _c : null,
                  ),
                )
              : const SizedBox.shrink(),
        ),
        Expanded(
          child: ListenableBuilder(
            listenable: Listenable.merge([_c.state, _c.focusTarget, _panel]),
            builder: _document,
            child: widget.child,
          ),
        ),
      ],
    );
  }
}

// Unsafe extensions are stored as .bin; only then trust the name's.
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
