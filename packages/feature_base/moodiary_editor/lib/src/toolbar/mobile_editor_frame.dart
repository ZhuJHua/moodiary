import 'dart:async';

import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';

import '../editor/editor_widget.dart';
import '../ime/ime_panel.dart';
import 'context_items.dart';
import 'editor_command.dart';
import 'editor_state.dart';
import 'insert_item.dart';
import 'mobile_editor_canvas.dart';
import 'mobile_editor_toolbar.dart';
import 'mobile_format_panel.dart';
import 'mobile_insert_panel.dart';
import 'mobile_photo_panel.dart';
import 'mobile_photo_pending.dart';
import 'mobile_record_panel.dart';
import 'recording_status.dart';
import 'toolbar_tools.dart';

/// The floating toolbar and the panels that take the keyboard's place.
class MobileEditorFrame extends StatefulWidget {
  const MobileEditorFrame({
    super.key,
    required this.controller,
    required this.editable,
    required this.onInsert,
    required this.toolbar,
    required this.document,
    this.library,
    this.camera,
    this.onInsertPhotos,
  });

  final MoodiaryEditorController controller;
  final bool editable;
  final ValueChanged<InsertItem> onInsert;
  final ToolbarContext toolbar;
  final Widget document;
  final PhotoLibrary? library;
  final PhotoCamera? camera;
  final ValueChanged<List<PhotoAsset>>? onInsertPhotos;

  @override
  State<MobileEditorFrame> createState() => MobileEditorFrameState();
}

class MobileEditorFrameState extends State<MobileEditorFrame>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  MoodiaryEditorController get _c => widget.controller;
  ImePanelController<EditorPanel> get _panel => _c.panel;
  EditorState get _state => _c.state.value;
  bool get _editable => widget.editable && !_state.contentError;

  late List<ToolbarTool> _tools = ToolbarPrefs.load();
  MobilePhotoSource? _photos;
  final _photoPortal = OverlayPortalController();
  MobilePhotoSource? _leaving;
  late final AnimationController _exit;
  bool _slideOut = false;
  var _album = GlobalKey<MobilePhotoPanelState>();

  void _leaveAlbum(MobilePhotoSource source) {
    if (MediaQuery.disableAnimationsOf(context)) {
      _photoPortal.hide();
      return;
    }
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
        _photoPortal.hide();
        _leaving = null;
        frozen.dispose();
      }),
    );
  }

  bool get _picking => _photos?.active ?? false;
  bool _fromInsert = false;
  bool _recovered = false;

  void _panelChanged() {
    final panel = _panel.panel;
    if (panel == .photo) return;
    if (_photoPortal.isShowing && _leaving == null) {
      if (_photos case final source?) {
        _leaveAlbum(source);
        if (panel == .insert) source.closeAlbum();
      } else {
        _photoPortal.hide();
      }
    }
    if (panel == .insert && widget.library != null) {
      if (_picking) return;
      final source = _source();
      unawaited(source.start());
      if (!_recovered) {
        _recovered = true;
        unawaited(_recover(source));
      }
    } else if (_picking) {
      _photos!.leave();
    }
  }

  MobilePhotoSource _source() => _photos ??= MobilePhotoSource(widget.library!);

  Future<void> _recover(MobilePhotoSource source) async {
    try {
      final shot = await widget.camera?.recover();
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
      selection.showLimit(context);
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
    unawaited(_picking ? source.openAlbum() : source.start(albumOpen: true));
    _photoPortal.show();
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

  @override
  void initState() {
    super.initState();
    _exit = AnimationController(vsync: this);
    WidgetsBinding.instance.addObserver(this);
    _attach(_c);
  }

  void _attach(MoodiaryEditorController editor) {
    editor
      ..panel.addListener(_panelChanged)
      ..recording.addListener(_recordChanged)
      ..state.addListener(syncPanel)
      ..focusTarget.addListener(syncPanel);
  }

  void _detach(MoodiaryEditorController editor) {
    _dismissUndo?.call();
    editor
      ..panel.removeListener(_panelChanged)
      ..recording.removeListener(_recordChanged)
      ..state.removeListener(syncPanel)
      ..focusTarget.removeListener(syncPanel);
  }

  @override
  void didUpdateWidget(covariant MobileEditorFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller ||
        oldWidget.library != widget.library) {
      _photos?.dispose();
      _photos = null;
      if (_panel.panel == .insert || _panel.panel == .photo) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _panel.hide();
        });
      }
    }
    if (oldWidget.controller != widget.controller) {
      _detach(oldWidget.controller);
      _attach(_c);
    }
    if (!oldWidget.editable && widget.editable) _tools = ToolbarPrefs.load();
  }

  @override
  void dispose() {
    _exit.dispose();
    _leaving?.dispose();
    WidgetsBinding.instance.removeObserver(this);
    _detach(_c);
    _photos?.dispose();
    super.dispose();
  }

  void _exec(EditorCommand command, [Map<String, Object?>? args]) {
    unawaited(_c.exec(command, args));
  }

  void syncPanel() {
    final s = _state;
    final focused = _c.focusTarget.value == .editor;
    // A block selected while typing keeps the keyboard, so the next key still
    // acts on it.
    if (s.selection == .node) {
      if (_panel.type == .none) _panel.showPanel(.block);
    } else if (_panel.panel == .block) {
      focused ? _panel.showKeyboard() : _panel.hide();
    }
  }

  void _togglePanel(EditorPanel panel) {
    if (_panel.panel == panel) {
      _panel.showKeyboard();
    } else {
      _panel.showPanel(panel);
    }
  }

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

  bool dismissAlbum() {
    if (_panel.panel != .photo) return false;
    if (!(_album.currentState?.collapse() ?? false)) _closePhotos();
    return true;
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
    if (!_editable) return;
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

  Future<void> _openSettings() async {
    try {
      await widget.library?.openSettings();
    } catch (_) {
      if (mounted) toast.error(message: context.l10n.common.openFailed);
    }
  }

  void insert(InsertItem item) {
    switch (item) {
      case .gallery when widget.library != null:
        _panel.panel == .photo ? unawaited(_onKeyboardToggle()) : _openPhotos();
      case .record:
        unawaited(_openRecording());
      default:
        widget.onInsert(item);
    }
  }

  void _onTool(ToolbarTool tool) {
    if (tool.command case final command?) return _exec(command);
    if (tool.media case final item?) {
      insert(item);
      return;
    }
    switch (tool) {
      case .insert:
        _togglePanel(.insert);
      case .format:
        _togglePanel(.format);
      case .link:
        unawaited(_c.editLink(context));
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

  bool _selectedOf(ToolbarTool tool) => switch (tool) {
    .insert => _panel.panel == .insert,
    .format => _panel.panel == .format,
    .image => _panel.panel == .photo,
    _ => _state.isToolActive(tool),
  };

  bool _enabledOf(ToolbarTool tool) => _state.isToolEnabled(tool);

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
          onOpenSettings: _openSettings,
        ),
        .insert => MobileInsertPanel(
          photos: _photos,
          recording: _c.recording,
          inTable: _state.inTable,
          onInsert: insert,
        ),
        _ => MobileFormatPanel(state: _state, exec: _exec),
      },
    );
  }

  Widget _controls(BuildContext context) {
    final toolbar = widget.toolbar;
    return Column(
      mainAxisSize: .min,
      children: [
        MobileEditorToolbar(
          photos: _photos?.selection,
          onInsertPhotos: _insertPhotos,
          recordingPanel: _panel.panel == .record,
          contextKind: toolbar.kind,
          blockType: _state.nodeType,
          contextItems: toolbar.items,
          tools: switch (toolbar.kind) {
            .text => ToolbarTool.selection,
            .block => const [],
            _ => [
              for (final tool in _tools)
                if (!(_state.inCodeBlock && _markTools.contains(tool))) tool,
            ],
          },
          selectedOf: _selectedOf,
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

  Widget _albumOverlay(BuildContext context, OverlayChildLayoutInfo info) {
    final leaving = _leaving != null;
    final (enterDuration, enterCurve) = _panelEnter(context.theme.motion);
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
                  duration: context.motion(enterDuration),
                  curve: enterCurve,
                  builder: (_, value, child) =>
                      Opacity(opacity: value, child: child),
                  child: MobilePhotoPanel(
                    key: _album,
                    source: source,
                    onCapture: _takePhoto,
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

  @override
  Widget build(BuildContext context) => MobileEditorCanvas(
    editing: _editable,
    tapGroup: _c,
    controls: _controls(context),
    document: Stack(
      children: [
        Positioned.fill(child: widget.document),
        if (_editable) ...[
          if (widget.library case final library?)
            Positioned(
              left: 0,
              right: 0,
              bottom: 10,
              child: TextFieldTapRegion(
                groupId: _c,
                child: MobilePhotoPending(queue: _c.photos, library: library),
              ),
            ),
          // Hosts Undo inside the paper, so it moves with the panel.
          Positioned.fill(
            key: const ValueKey('recordingUndo'),
            child: MSnackbarHost(child: SizedBox.expand(key: _paperFeedback)),
          ),
        ],
      ],
    ),
  );
}

// Lets the outgoing panel fade first.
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

  // Unkeyed, so AnimatedSwitcher gives each entry its own key.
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
    final (total, enterCurve) = _panelEnter(motion);
    return AnimatedSwitcher(
      duration: context.motion(total),
      reverseDuration: context.motion(motion.exit),
      switchOutCurve: motion.exitCurve.flipped,
      switchInCurve: enterCurve,
      transitionBuilder: _transition,
      layoutBuilder: mobileToolbarTransitionLayout,
      child: child,
    );
  }
}
