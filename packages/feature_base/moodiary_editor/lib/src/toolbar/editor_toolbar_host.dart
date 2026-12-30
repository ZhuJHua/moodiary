import 'dart:async';

import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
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
import 'mobile_editor_canvas.dart';
import 'mobile_editor_toolbar.dart';
import 'mobile_format_panel.dart';
import 'mobile_insert_panel.dart';
import 'mobile_photo_panel.dart';
import 'mobile_photo_pending.dart';
import 'mobile_record_panel.dart';
import 'recording_status.dart';
import 'toolbar_button.dart';
import 'toolbar_tools.dart';

class EditorToolbarHost extends StatefulWidget {
  final MoodiaryEditorController controller;
  final bool editable;
  final bool canTakePhoto;
  final Future<void> Function(InsertItem item) onInsertMedia;
  final PhotoLibrary? library;
  final ValueChanged<List<PhotoAsset>>? onInsertPhotos;
  final MobilePhotoCamera? camera;
  final Widget child;
  final bool showBottomToolbar;

  const EditorToolbarHost({
    super.key,
    required this.controller,
    required this.editable,
    this.canTakePhoto = true,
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

class _EditorToolbarHostState extends State<EditorToolbarHost>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  late List<ToolbarTool> _tools = ToolbarPrefs.load();
  ToolbarPopover? _popover;
  MobilePhotoSource? _photos;
  final _photoPortal = OverlayPortalController();
  MobilePhotoSource? _leaving;
  late final AnimationController _exit;
  bool _slideOut = false;
  var _album = GlobalKey<MobilePhotoPanelState>();

  void _leaveAlbum(MobilePhotoSource source) {
    if (MediaQuery.disableAnimationsOf(context)) return;
    final frozen = _leaving = source.snapshot();
    _slideOut = _album.currentState?.expanded ?? false;
    final motion = context.theme.motion;
    // The keyboard covers the grid as it rises, so let it fade no faster.
    _exit.duration = _panel.type == .keyboard && !_slideOut
        ? motion.enter
        : motion.exit;
    unawaited(
      _exit.forward(from: 0).then((_) {
        if (!mounted || _leaving != frozen) return;
        setState(() => _leaving = null);
        frozen.dispose();
      }),
    );
  }

  bool _picking = false;
  bool _fromInsert = false;
  bool _recovered = false;
  void _panelChanged() {
    final panel = _panel.panel;
    if (panel == .photo) return;
    if (_panel.keepPanelOnBlur && _photos != null) {
      _leaveAlbum(_photos!);
      if (panel == .insert) _photos!.closeAlbum();
    }
    _panel.keepPanelOnBlur = false;
    if (panel == .insert && widget.library != null) {
      if (_picking) return;
      _picking = true;
      final source = _source();
      unawaited(source.start());
      if (!_recovered && widget.camera != null) {
        _recovered = true;
        unawaited(_recover(source));
      }
    } else if (_picking) {
      _picking = false;
      _photos?.leave();
    }
  }

  MobilePhotoSource _source() =>
      _photos ??= MobilePhotoSource(widget.library!, camera: widget.camera);

  Future<void> _recover(MobilePhotoSource source) async {
    try {
      final shot = await widget.camera!.recover();
      if (shot != null && mounted && _picking && _photos == source) {
        source.selection.add([shot]);
        await source.refresh();
      }
    } catch (_) {
      if (mounted) toast.error(message: context.l10n.picker.captureFailed);
    }
  }

  Future<void> _takePhoto() async {
    final source = _photos!;
    final selection = source.selection;
    if (selection.count == selection.limit) {
      toast.info(message: context.l10n.picker.limit(count: selection.limit));
      return;
    }
    try {
      await _c.recording.pause(.capture);
      if (!mounted || _panel.panel != .photo || _photos != source) return;
      final shot = await widget.camera!.capture(video: false);
      if (!mounted ||
          _panel.panel != .photo ||
          _photos != source ||
          shot == null) {
        return;
      }
      selection.add([shot]);
      await source.refresh();
    } catch (_) {
      if (mounted) toast.error(message: context.l10n.picker.captureFailed);
    }
  }

  void _openPhotos() {
    _exit.stop();
    _leaving?.dispose();
    _leaving = null;
    _album = GlobalKey<MobilePhotoPanelState>();
    final source = _source();
    _fromInsert = _panel.panel == .insert;
    if (!_picking) {
      _picking = true;
      unawaited(source.start(albumOpen: true));
    } else {
      unawaited(source.openAlbum());
    }
    _photoPortal.show();
    _panel.keepPanelOnBlur = true;
    _panel.showPanel(.photo);
  }

  void _closePhotos() {
    if (_fromInsert) {
      _panel.showPanel(.insert);
    } else {
      unawaited(_onKeyboardToggle());
    }
  }

  void _insertPhotos() {
    final assets = _photos!.selection.items;
    if (assets.isEmpty || !_editable) return;
    widget.onInsertPhotos!(assets);
    unawaited(_onKeyboardToggle());
  }

  MoodiaryEditorController get _c => widget.controller;
  ImePanelController<EditorPanel> get _panel => _c.panel;
  EditorState get _state => _c.state.value;
  bool get _editable => widget.editable && !_state.contentError;

  @override
  void initState() {
    super.initState();
    _exit = AnimationController(vsync: this);
    WidgetsBinding.instance.addObserver(this);
    _panel.addListener(_panelChanged);
    _c.recording.addListener(_recordChanged);
    _c.dismissTransient = _dismissTransient;
    _c.insertItem = _onInsert;
    _c.state.addListener(_onState);
    _c.focusTarget.addListener(_onState);
  }

  @override
  void didUpdateWidget(covariant EditorToolbarHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller ||
        oldWidget.library != widget.library) {
      _photos?.dispose();
      _photos = null;
      _picking = false;
      if (_panel.panel == .insert || _panel.panel == .photo) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _panel.hide();
        });
      }
    }
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.panel.removeListener(_panelChanged);
      _panel.addListener(_panelChanged);
      _dismissUndo?.call();
      oldWidget.controller.recording.removeListener(_recordChanged);
      _c.recording.addListener(_recordChanged);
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
    _exit.dispose();
    _leaving?.dispose();
    WidgetsBinding.instance.removeObserver(this);
    _panel.removeListener(_panelChanged);
    _photos?.dispose();
    _c.recording.removeListener(_recordChanged);
    _dismissUndo?.call();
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
    // A block selected while typing keeps the keyboard, so the next key still
    // acts on it.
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
    final editor = _c;
    if (_state.selection == .node) await editor.exec(.caretAfterNode);
    if (!mounted || _c != editor || !_editable) return;
    _panel.showKeyboard();
    if (_c.focusTarget.value != .editor) await _c.focus();
  }

  bool _dismissTransient() {
    if (_panel.panel == .photo) {
      if (!(_album.currentState?.collapse() ?? false)) _closePhotos();
      return true;
    }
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

  final _paperFeedback = GlobalKey();
  VoidCallback? _dismissUndo;

  void _recordChanged() {
    final record = _c.recording;
    if (record.pendingDiscard == null) {
      _dismissUndo?.call();
      _dismissUndo = null;
    }
    if (record.phase == .idle &&
        _panel.panel == .record &&
        record.pendingDiscard == null &&
        _c.canRecord?.call() == false) {
      _panel.showPanel(.insert);
    }
    if (_panel.panel != .record &&
        record.phase == .paused &&
        record.reason != .user) {
      toast.info(message: recordingStatus(context.l10n, record));
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!widget.showBottomToolbar || !_editable) return;
    if (state == .hidden || state == .paused) {
      unawaited(_c.pauseRecording(.background));
    } else if (state == .resumed &&
        _panel.panel == .record &&
        _c.recording.phase == .denied) {
      unawaited(_openRecording(request: false));
    }
  }

  Future<void> _openRecording({bool request = true}) async {
    if (!_editable || _c.canRecord?.call() == false) return;
    final editor = _c;
    _panel.showPanel(.record);
    if (editor.recording.active) return;
    try {
      await editor.recording.start(
        request: request,
        beforeStart: editor.pauseMedia,
      );
    } catch (_) {
      if (!mounted || _c != editor) return;
      if (_panel.panel == .record) _panel.showPanel(.insert);
      toast.error(message: context.l10n.editor.recording.failed);
    }
  }

  Future<void> _toggleRecording() async {
    final record = _c.recording;
    try {
      if (record.canResume) {
        await record.resume(beforeResume: _c.pauseMedia);
      } else {
        await record.pause(.user);
      }
    } catch (_) {
      if (mounted) toast.error(message: context.l10n.editor.recording.failed);
    }
  }

  Future<void> _discardRecording() async {
    final record = _c.recording;
    try {
      final token = await record.discard();
      if (token == null || record.pendingDiscard != token) return;
      final paper = _paperFeedback.currentContext;
      if (!mounted ||
          _c.recording != record ||
          !_editable ||
          paper == null ||
          !paper.mounted) {
        await record.commitDiscard(token);
        return;
      }
      _panel.showPanel(.insert);
      _dismissUndo = MSnackbar.show(
        paper,
        bottom: 16,
        message: context.l10n.editor.recording.discarded,
        action: MSnackbarAction(
          label: context.l10n.common.undo,
          onPressed: () {
            if (mounted && _editable && record.undoDiscard(token)) {
              _panel.showPanel(.record);
            }
          },
        ),
        onDismissed: () => record.commitDiscard(token).ignore(),
      );
    } catch (_) {
      if (mounted) toast.error(message: context.l10n.editor.recording.failed);
    }
  }

  Future<void> _doneRecording() async {
    final editor = _c;
    if (!editor.recording.active || editor.recording.phase == .finishing) {
      return;
    }
    if (!await editor.finishRecording()) return;
    if (mounted && editor == _c && _editable && _panel.panel == .record) {
      await _onKeyboardToggle();
    }
  }

  void _onInsert(InsertItem item) {
    if (widget.showBottomToolbar &&
        item == .gallery &&
        widget.library != null) {
      if (_panel.panel == .photo) {
        unawaited(_onKeyboardToggle());
        return;
      }
      _openPhotos();
      return;
    }
    if (widget.showBottomToolbar && item == .record) {
      unawaited(_openRecording());
      return;
    }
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
    if (tool.command case final command?) return _exec(command);
    if (tool.media case final item?) {
      _onInsert(item);
      return;
    }
    switch (tool) {
      case .insert:
        _togglePanel(.insert);
      case .format:
        _togglePanel(.format);
      case .link:
        unawaited(_editLink());
      default:
        break;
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
    final on = switch (tool) {
      .insert => _panel.panel == .insert,
      .format => _panel.panel == .format,
      .image => _panel.panel == .photo,
      _ => false,
    };
    if (on) return .on;
    return _state.isToolActive(tool) ? .active : .plain;
  }

  bool _enabledOf(ToolbarTool tool) => _state.isToolEnabled(tool);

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

  Widget _buildPanel(BuildContext context, EditorPanel panel) {
    if (panel == .block) return const SizedBox.shrink();
    return _PanelSwitcher(
      child: switch (panel) {
        .photo => const SizedBox.shrink(),
        .record => MobileRecordPanel(
          controller: _c.recording,
          onToggle: _toggleRecording,
          onDone: _doneRecording,
          onDiscard: _discardRecording,
        ),
        .insert => MobileInsertPanel(
          photos: _photos,
          recording: _c.recording,
          inTable: _state.inTable,
          canTakePhoto: widget.canTakePhoto,
          onInsert: _onInsert,
        ),
        _ => MobileFormatPanel(state: _state, exec: _exec),
      },
    );
  }

  Widget _controls(BuildContext context) {
    final toolbarContext = buildToolbarContext(
      context,
      state: _state,
      exec: _exec,
      popover: _popover,
      onTogglePopover: _togglePopover,
      onRenameMedia: () => unawaited(_renameMedia()),
    );
    return Column(
      mainAxisSize: .min,
      children: [
        MobileEditorToolbar(
          photos: _photos?.selection,
          onInsertPhotos: _insertPhotos,
          recordingPanel: _panel.panel == .record,
          contextKind: toolbarContext.kind,
          blockType: _state.nodeType,
          contextItems: toolbarContext.items,
          tools: switch (toolbarContext.kind) {
            .text => ToolbarTool.selection,
            .block => const [],
            _ => [
              for (final tool in _tools)
                if (tool != .insert &&
                    (widget.canTakePhoto || tool != .camera) &&
                    !(_state.inCodeBlock && _markTools.contains(tool)))
                  tool,
            ],
          },
          toneOf: _toneOf,
          enabledOf: _enabledOf,
          onTool: _onTool,
          keyboardShown: _panel.type == .keyboard,
          onKeyboardToggle: () => unawaited(_onKeyboardToggle()),
        ),
        OverlayPortal.overlayChildLayoutBuilder(
          controller: _photoPortal,
          overlayChildBuilder: _albumOverlay,
          child: ImePanelContainer<EditorPanel>(
            controller: _panel,
            target: _c.imeTarget,
            compact: (panel) => panel == .block,
            raised: (panel) => panel == .photo,
            panelBuilder: _buildPanel,
            backgroundColor: context.theme.colors.blocks.canvas,
          ),
        ),
      ],
    );
  }

  // Sits above the panel area and follows its height as it animates.
  Widget _albumOverlay(BuildContext context, OverlayChildLayoutInfo info) {
    final leaving = _leaving != null;
    final source = _leaving ?? _photos;
    if (!_editable || source == null || !leaving && _panel.panel != .photo) {
      return const SizedBox.shrink();
    }
    return Positioned.fill(
      child: IgnorePointer(
        ignoring: leaving,
        child: ExcludeSemantics(
          excluding: leaving,
          child: AnimatedBuilder(
            animation: _exit,
            builder: (_, child) {
              final progress = leaving
                  ? context.theme.motion.exitCurve.transform(_exit.value)
                  : 0.0;
              return FractionalTranslation(
                translation: Offset(0, _slideOut ? progress : 0),
                child: Opacity(opacity: 1 - progress, child: child),
              );
            },
            child: TextFieldTapRegion(
              groupId: _c,
              child: ExcludeFocus(
                child: TweenAnimationBuilder<double>(
                  key: ObjectKey(_album),
                  tween: Tween(begin: 0, end: 1),
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : _panelEnter(context.theme.motion).$1,
                  curve: _panelEnter(context.theme.motion).$2,
                  builder: (_, value, child) =>
                      Opacity(opacity: value, child: child),
                  child: MobilePhotoPanel(
                    key: _album,
                    source: source,
                    onCapture: widget.canTakePhoto && widget.camera != null
                        ? _takePhoto
                        : null,
                    visibleHeight: info.childSize.height,
                    collapsedHeight: _panel.heightOf(.photo),
                    onInsert: _insertPhotos,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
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
        if (widget.showBottomToolbar && _editable && widget.library != null)
          Positioned(
            left: 0,
            right: 0,
            bottom: 10,
            child: TextFieldTapRegion(
              groupId: _c,
              child: MobilePhotoPending(
                queue: _c.photos,
                library: widget.library!,
              ),
            ),
          ),
        // Keep Undo inside the moving paper without changing the editor's overlay.
        if (widget.showBottomToolbar && _editable)
          Positioned.fill(
            key: const ValueKey('recordingUndo'),
            child: MSnackbarHost(child: SizedBox.expand(key: _paperFeedback)),
          ),
      ],
    );
    if (!widget.showBottomToolbar) return document;
    return MobileEditorCanvas(
      editing: _editable,
      document: document,
      controls: _controls(context),
      tapGroup: _c,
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

// Lets the outgoing panel fade first, so the two never read as one.
(Duration, Curve) _panelEnter(MuiMotion motion) {
  final delay = motion.exit ~/ 2;
  final total = delay + motion.enter;
  return (
    total,
    Interval(
      delay.inMicroseconds / total.inMicroseconds,
      1,
      curve: motion.enterCurve,
    ),
  );
}

class _PanelSwitcher extends StatelessWidget {
  const _PanelSwitcher({required this.child});

  final Widget child;

  // Leave the transition unkeyed so AnimatedSwitcher assigns a unique key per entry.
  static Widget _transition(Widget child, Animation<double> animation) =>
      FadeTransition(
        opacity: animation,
        child: child is MobileRecordPanel
            ? ScaleTransition(
                alignment: const Alignment(-.6, .18),
                scale: Tween(begin: .95, end: 1.0).animate(animation),
                child: child,
              )
            : child,
      );

  @override
  Widget build(BuildContext context) {
    final motion = context.theme.motion;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final (total, enterCurve) = _panelEnter(motion);
    return AnimatedSwitcher(
      duration: reduce ? Duration.zero : total,
      reverseDuration: reduce ? Duration.zero : motion.exit,
      switchOutCurve: motion.exitCurve.flipped,
      switchInCurve: enterCurve,
      transitionBuilder: _transition,
      layoutBuilder: mobileToolbarTransitionLayout,
      child: child,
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
