import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_assistant/src/application/assistant_settings.dart';
import 'package:moodiary_assistant/src/application/conversation_controller.dart';
import 'package:moodiary_assistant/src/application/model_selection.dart';
import 'package:moodiary_assistant/src/assistant_providers.dart';
import 'package:moodiary_assistant/src/presentation/chat/chat_list.dart';
import 'package:moodiary_assistant/src/presentation/chat/conversation_controls.dart';
import 'package:moodiary_assistant/src/presentation/chat/conversation_messages.dart';
import 'package:moodiary_assistant/src/presentation/chat/desktop_chat_model_picker.dart';
import 'package:moodiary_assistant/src/presentation/chat/desktop_diary_scope.dart';
import 'package:moodiary_assistant/src/presentation/chat/diary_citations.dart';
import 'package:moodiary_assistant/src/presentation/chat/session_history.dart';
import 'package:moodiary_assistant/src/presentation/chat/tool_approval_card.dart';
import 'package:moodiary_assistant/src/presentation/widget/permission_mode_sheet.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_native/moodiary_native.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_semantic/moodiary_semantic.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_utils/moodiary_utils.dart';

class DesktopAssistantPage extends ConsumerStatefulWidget {
  const DesktopAssistantPage({
    super.key,
    required this.openSettings,
    required this.openDiary,
    this.citation,
    this.session,
    this.settingsRevision = 0,
    this.active = true,
    this.collapsed,
    this.onToggleCollapsed,
  });

  final void Function(String path, {String? providerId}) openSettings;
  final ValueChanged<String> openDiary;
  final ({String id, int sequence})? citation, session;
  final int settingsRevision;
  final bool active;
  final bool? collapsed;
  final VoidCallback? onToggleCollapsed;

  @override
  ConsumerState<DesktopAssistantPage> createState() =>
      _DesktopAssistantPageState();
}

class _DesktopAssistantPageState extends ConsumerState<DesktopAssistantPage> {
  List<ChatSession>? _sessions;

  ChatSession? _initial;
  String? _citation;
  bool _collapsed = false;
  var _key = GlobalKey<_DesktopChatState>();

  @override
  void didUpdateWidget(DesktopAssistantPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.session != oldWidget.session && widget.session != null) {
      final session = _sessions
          ?.where((s) => s.id == widget.session!.id)
          .firstOrNull;
      if (session != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _key.currentState?._switch(session);
        });
      }
    }
    if (widget.citation != oldWidget.citation && widget.citation != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _key.currentState?._switch(null, citation: widget.citation?.id);
        }
      });
    }
  }

  void _select(ChatSession? session, String? citation) {
    setState(() {
      _initial = session;
      _citation = citation;
      _key = GlobalKey<_DesktopChatState>();
    });
  }

  @override
  Widget build(BuildContext context) {
    final list = ref.watch(assistantSessionsProvider).value;
    if (list == null) return const Center(child: MSpinner());
    if (_sessions == null) {
      _citation = widget.citation?.id;
      if (_citation == null) {
        _initial = widget.session == null
            ? list.firstOrNull
            : list.where((s) => s.id == widget.session!.id).firstOrNull;
      }
    }
    _sessions = list;
    final collapsed = widget.collapsed ?? _collapsed;
    return _DesktopChat(
      key: _key,
      host: widget,
      sessions: _sessions!,
      initialSessionId: _initial?.id,
      initialTitle: _initial?.title,
      citedDiaryId: _citation,
      collapsed: collapsed,
      toggle:
          widget.onToggleCollapsed ??
          () => setState(() => _collapsed = !_collapsed),
      select: _select,
    );
  }
}

// One state per selection ties stream, permissions and draft to its chat.
class _DesktopChat extends ConsumerStatefulWidget {
  final String? initialSessionId, initialTitle, citedDiaryId;
  const _DesktopChat({
    super.key,
    this.initialSessionId,
    this.initialTitle,
    this.citedDiaryId,
    required this.host,
    required this.sessions,
    required this.collapsed,
    required this.toggle,
    required this.select,
  });
  final DesktopAssistantPage host;
  final List<ChatSession> sessions;
  final bool collapsed;
  final VoidCallback toggle;
  final void Function(ChatSession?, String?) select;

  @override
  ConsumerState<_DesktopChat> createState() => _DesktopChatState();
}

class _DesktopChatState extends ConsumerState<_DesktopChat> {
  final _picker = OverlayPortalController();
  List<ProviderModels> _groups = const [];
  bool _fits = true;
  bool _loading = false;

  final _inputController = TextEditingController();
  final _inputFocusNode = FocusNode();
  final _chatScroll = ScrollController();
  final _listKey = GlobalKey<AssistantChatListState>();

  late final _conversation = AssistantConversationController(
    chats: ref.read(chatRepositoryProvider),
    selection: AssistantModelSelection(
      ref.read(llmProviderRepositoryProvider),
      ref.read(llmPresetRepositoryProvider),
    ),
    assistantService: ref.read(assistantServiceProvider),
    memories: ref.read(memoryRepositoryProvider),
    index: ref.read(embedIndexServiceProvider),
    citedDiaryId: widget.initialSessionId == null ? widget.citedDiaryId : null,
    translations: context.l10n,
    onTurnStarted: () => _listKey.currentState?.pinToBottom(),
  );
  bool _initialized = false;
  bool get _disclaimerAccepted =>
      ref.watch(kvValueProvider(MoodiaryKVs.assistantDisclaimerAccepted));
  String _titleText(Translations l10n) {
    for (final candidate in [
      _conversation.session?.title,
      widget.initialTitle,
    ]) {
      final trimmed = candidate?.trim() ?? '';
      if (trimmed.isNotEmpty) return trimmed;
    }
    return l10n.assistant.newChat;
  }

  void _onInputFocusChanged() {
    if (_inputFocusNode.hasFocus) _listKey.currentState?.pinToBottom();
  }

  Future<void> _pickPermission(BuildContext anchorContext) async {
    final mode = await showPermissionModePicker(
      anchorContext,
      selected: _conversation.permissionMode,
      subtitle: context.l10n.assistant.permissionSessionOnly,
    );
    if (mode != null && mounted) {
      _conversation.setPermission(mode);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _conversation.translations = context.l10n;
    if (_initialized) return;
    _initialized = true;
    _conversation.addListener(_changed);
    _inputFocusNode.addListener(_onInputFocusChanged);
    final id = widget.initialSessionId;
    if (id == null) {
      unawaited(_conversation.refreshReady());
    } else {
      unawaited(_openSession(id));
    }
  }

  void _changed() => setState(() {});
  @override
  void dispose() {
    _conversation.dispose();
    _inputFocusNode.removeListener(_onInputFocusChanged);
    _inputController.dispose();
    _inputFocusNode.dispose();
    _chatScroll.dispose();
    super.dispose();
  }

  void _stop() {
    final draft = _conversation.stop();
    if (draft != null) _inputController.text = draft;
  }

  void _submit(String text) {
    if (_conversation.submit(text)) _inputController.clear();
  }

  Future<bool> _applyModel(GlobalModelChoice choice) async {
    final impact = await _conversation.switchImpact(choice);
    if (!mounted || !await confirmModelSwitch(context, impact) || !mounted) {
      return false;
    }
    return _conversation.applyModel(choice);
  }

  Future<void> _compactNow() async {
    final t = context.l10n.assistant;
    final result = await _conversation.compact();
    if (!mounted) return;
    switch (result) {
      case null:
        return;
      case .nothing:
        toast.info(message: t.compactNothing);
      case .failed:
        toast.error(message: t.compactFailed);
      case .compacted:
        toast.success(message: t.compactedNow);
    }
  }

  Future<void> _showDisclaimer() async {
    if (await reviewDisclaimer(context) && mounted) {
      await _conversation.refreshReady();
    }
  }

  Future<void> _pickImage() async {
    final picker = ref.read(filePickerProvider);
    final decoder = ref.read(heifDecoderProvider);
    if (_conversation.sending) return;
    _inputFocusNode.unfocus();
    final files = await picker.pickImages(context, maxAssets: 1);
    if (files.isEmpty || !mounted) return;
    final first = files.first;
    final saved = await MediaManager.saveImages(
      decoder: decoder,
      imageFileList: [first],
    );
    final name = saved[first.path];
    if (name == null || !mounted) return;
    _conversation.setPendingImage(name);
  }

  void _removePendingImage() {
    _conversation.setPendingImage(null);
  }

  void _removeCitation() {
    _conversation.clearCitation();
  }

  void _dismissComposer() {
    if (_inputFocusNode.hasFocus) _inputFocusNode.unfocus();
  }

  Widget _buildChat() => ConversationMessages(
    conversation: _conversation,
    listKey: _listKey,
    scroll: _chatScroll,
    onPointerDown: _dismissComposer,
  );
  Widget? _statusBanner(Translations t) => conversationStatus(
    t,
    _conversation,
    openSettings: _openSettings,
    fillKey: _fillKey,
    pickModel: _pickModel,
  );
  Widget _buildModelChip(Translations t) =>
      conversationModelChip(t, _conversation, _pickModel);
  @override
  void didUpdateWidget(_DesktopChat oldWidget) {
    super.didUpdateWidget(oldWidget);
    final previous = oldWidget.host;
    if (!widget.host.active && _picker.isShowing) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !widget.host.active && _picker.isShowing) {
          _picker.hide();
        }
      });
    }
    if (widget.host.settingsRevision != previous.settingsRevision) {
      _conversation.refreshReady();
    }
  }

  Future<void> _openSession(String id) async {
    _loading = true;
    await _conversation.loadSession(
      widget.sessions.firstWhere((s) => s.id == id),
    );
    if (mounted) {
      _listKey.currentState?.pinToBottom();
      setState(() => _loading = false);
    }
  }

  Future<void> _openSettings() async =>
      widget.host.openSettings(AssistantSettingRoute.path);

  Future<void> _fillKey(String providerId) async => widget.host.openSettings(
    AssistantProviderEditRoute.path,
    providerId: providerId,
  );

  void _providersPage() =>
      widget.host.openSettings(AssistantProvidersRoute.path);

  Future<void> _pickModel() async {
    if (_conversation.sending) return;
    if (_picker.isShowing) {
      _picker.hide();
      return;
    }
    final groups = await _conversation.selection.providerGroups();
    if (!mounted || _conversation.sending || !widget.host.active) return;
    if (groups.isEmpty) return _providersPage();
    setState(() => _groups = groups);
    _picker.show();
  }

  bool get _acceptImages =>
      mounted &&
      widget.host.active &&
      !_conversation.sending &&
      _conversation.selection.canSendImage;

  Future<void> _attachFiles(List<String> paths) async {
    if (!_acceptImages) return;
    final path = paths.where(FileExtensions.isImage).firstOrNull;
    if (path != null) await _attachImage(path);
  }

  Future<void> _attachImage(String path) async {
    final generation = _conversation.generation;
    final name = await MediaManager.saveImage(
      XFile(path),
      decoder: ref.read(heifDecoderProvider),
    );
    if (mounted && _acceptImages && generation == _conversation.generation) {
      if (name == null) {
        toast.error(message: context.l10n.editor.toolbar.insertFailed);
      } else {
        _conversation.setPendingImage(name);
        _inputFocusNode.requestFocus();
      }
    }
  }

  Future<void> _paste(PasteTextIntent intent) async {
    final focus = FocusManager.instance.primaryFocus;
    final generation = _conversation.generation;
    try {
      final images = await ImageTransferApi().readClipboardImages(1);
      if (!_acceptImages ||
          generation != _conversation.generation ||
          focus?.hasPrimaryFocus != true) {
        return;
      }
      if (images.isNotEmpty) {
        final image = images.first;
        final suffix = FileExtensions.isImage(image.name)
            ? '.${image.name.split('.').last}'
            : '';
        final file = File(AppFiles.getCachePath('upload-${uuidV7()}$suffix'));
        try {
          await file.writeAsBytes(image.bytes);
          if (_acceptImages && generation == _conversation.generation) {
            await _attachImage(file.path);
          }
        } finally {
          if (await file.exists()) await file.delete();
        }
        return;
      }
    } on PlatformException {
      // Let the input handle plain text.
    } on FileSystemException {
      if (mounted) {
        toast.error(message: context.l10n.editor.toolbar.insertFailed);
      }
      return;
    }
    if (mounted &&
        focus != null &&
        focus.hasPrimaryFocus &&
        focus.context != null) {
      await focus.context!
          .findAncestorStateOfType<EditableTextState>()
          ?.pasteText(intent.cause);
    }
  }

  Future<void> _switch(ChatSession? next, {String? citation}) async {
    if (!_fits && !widget.collapsed) widget.toggle();
    if (next != null && next.id == _conversation.session?.id) return;
    final a = context.l10n.assistant;
    if (_conversation.sending ||
        _inputController.text.isNotEmpty ||
        _conversation.pendingImageName != null ||
        _conversation.citedDiaryId != null) {
      final proceed = await MAlert.confirm(
        context,
        title: _conversation.sending ? a.stopAndSwitch : a.discardDraft,
        message: _conversation.sending ? a.partialReply : a.discardHint,
        confirmLabel: _conversation.sending ? a.stop : null,
        isDestructive: true,
      );
      if (!mounted || !proceed) return;
      _stop();
    }
    widget.select(next, citation);
  }

  Future<void> _rename(ChatSession session) async {
    final title = await MAlert.prompt(
      context,
      title: context.l10n.assistant.renameChat,
      confirmLabel: context.l10n.common.save,
      initialValue: session.title,
    );
    if (!mounted || title == null || title.isEmpty) return;
    await _conversation.rename(session.id, title);
  }

  Future<void> _delete(ChatSession session) async {
    final t = context.l10n;
    final confirmed = await MAlert.confirm(
      context,
      title: t.assistant.deleteChat,
      message: sessionTitle(session, t),
      confirmLabel: t.common.delete,
      isDestructive: true,
    );
    if (!mounted || !confirmed) return;
    final current = session.id == _conversation.session?.id;
    if (current) _stop();
    await ref.read(assistantSessionsProvider.notifier).delete(session.id);
    if (mounted && current) {
      widget.select(
        widget.sessions.where((s) => s.id != session.id).firstOrNull,
        null,
      );
    }
  }

  List<MMenuEntry<String>> _actions(ChatSession session) => [
    MMenuEntry(
      value: 'rename',
      label: context.l10n.assistant.renameChat,
      icon: LucideIcons.pencil,
      onSelected: () => _rename(session),
    ),
    MMenuEntry(
      value: 'delete',
      label: context.l10n.assistant.deleteChat,
      icon: LucideIcons.trash2,
      isDestructive: true,
      onSelected: () => _delete(session),
    ),
  ];

  SingleActivator _shortcut(LogicalKeyboardKey key) =>
      MKeys.primary(key, shift: true, platform: context.theme.platform);

  Widget _newChat() => MIconButton(
    tooltip: context.l10n.assistant.newChat,
    shortcut: _shortcut(LogicalKeyboardKey.keyN),
    icon: const Icon(LucideIcons.squarePen, size: 16),
    tone: _conversation.session == null ? .tonal : .plain,
    onPressed: () => _switch(null),
  );

  Widget _settingsButton() => MIconButton(
    tooltip: context.l10n.assistant.menuSettings,
    icon: const Icon(LucideIcons.slidersHorizontal, size: 16),
    onPressed: _openSettings,
  );

  Widget _rail() {
    final t = context.l10n;
    final selected = _conversation.session?.id;
    final groups = sessionHistoryGroups(widget.sessions, now: DateTime.now());
    return Column(
      children: [
        DesktopPaneHeader(
          title: t.assistant.chats,
          actions: [
            _newChat(),
            MIconButton(
              size: .sm,
              icon: const Icon(LucideIcons.panelLeftClose, size: 16),
              tooltip: t.assistant.toggleChats,
              shortcut: _shortcut(LogicalKeyboardKey.backslash),
              onPressed: widget.toggle,
            ),
          ],
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.only(bottom: 16),
            children: [
              for (final group in groups) ...[
                HistoryGroupLabel(group.bucket),
                for (final session in group.sessions)
                  _SessionRow(
                    key: ValueKey(session.id),
                    title: sessionTitle(session, t),
                    selected: session.id == selected,
                    streaming:
                        session.id == selected &&
                        _conversation.sending &&
                        _conversation.approval == null,
                    pending:
                        session.id == selected &&
                        _conversation.approval != null,
                    time: switch (group.bucket) {
                      .today => formatDesktopClock(session.updatedAt),
                      .last7 => formatDesktopWeekday(
                        context,
                        session.updatedAt,
                      ),
                      .earlier => formatDesktopRowDate(
                        context,
                        session.updatedAt,
                      ),
                    },
                    entries: _actions(session),
                    onTap: () => _switch(session),
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _unconfigured() {
    final a = context.l10n.assistant;
    return Column(
      children: [
        DesktopPaneHeader(
          title: a.settingFunctionAIAssistant,
          actions: [_settingsButton()],
        ),
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              child: SizedBox(
                width: 360,
                child: MEmptyState(
                  icon: LucideIcons.cloudOff,
                  title: a.noModelConnected,
                  description: a.connectHint,
                  action: Column(
                    mainAxisSize: .min,
                    spacing: 16,
                    children: [
                      MButton(label: a.connectModel, onPressed: _providersPage),
                      Text(
                        a.keyPrivacy,
                        textAlign: .center,
                        style: context.theme.typography.labelSmall.textMuted,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    if (!_conversation.selection.resolved || _loading) {
      return const Center(child: MSpinner());
    }
    if (_conversation.selection.provider == null &&
        widget.sessions.isEmpty &&
        !_conversation.sending) {
      return _unconfigured();
    }
    return CallbackShortcuts(
      bindings: {
        _shortcut(LogicalKeyboardKey.keyN): () => _switch(null),
        _shortcut(LogicalKeyboardKey.backslash): widget.toggle,
        if (_conversation.sending)
          const SingleActivator(LogicalKeyboardKey.escape): () {
            if (_inputController.value.composing.isCollapsed) _stop();
          },
      },
      child: MDockedPane(
        side: .start,
        defaultWidth: 256,
        maxWidth: 340,
        minContentWidth: 520,
        collapsed: widget.collapsed,
        onFitsChanged: (fits) {
          _fits = fits;
          if (!fits && !widget.collapsed) widget.toggle();
        },
        onOverlayDismiss: widget.toggle,
        pane: _rail(),
        child: Column(
          children: [
            DesktopPaneHeader(
              title: _titleText(t),
              leading: [
                if (widget.collapsed) ...[
                  MIconButton(
                    size: .sm,
                    icon: const Icon(LucideIcons.panelLeftOpen, size: 16),
                    tooltip: t.assistant.toggleChats,
                    shortcut: _shortcut(LogicalKeyboardKey.backslash),
                    onPressed: widget.toggle,
                  ),
                  _newChat(),
                ],
              ],
              actions: [
                _MoreButton(
                  entries: [
                    MMenuEntry(
                      value: 'compact',
                      label: t.assistant.menuCompactNow,
                      icon: LucideIcons.foldVertical,
                      enabled:
                          _conversation.session != null &&
                          !_conversation.sending,
                      onSelected: _compactNow,
                    ),
                    if (_conversation.session case final session?)
                      ..._actions(session),
                    const MMenuDivider(),
                    MMenuEntry(
                      value: 'settings',
                      label: t.assistant.menuSettings,
                      icon: LucideIcons.settings2,
                      onSelected: _openSettings,
                    ),
                  ],
                ),
              ],
            ),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 772),
                  child: !_disclaimerAccepted
                      ? DisclaimerGate(onReview: _showDisclaimer)
                      : DesktopDiaryScope(
                          open: widget.host.openDiary,
                          child: _canvas(),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _canvas() {
    final empty =
        _conversation.session == null && _conversation.chat.items.isEmpty;
    final banner = _statusBanner(context.l10n);
    return LayoutBuilder(
      builder: (context, box) {
        final composer = Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: .min,
            crossAxisAlignment: .stretch,
            children: [
              if (empty) _greeting(),
              if (_conversation.approval case final request?)
                PendingApprovalCard(
                  request: request,
                  onApprove: () => _conversation.resolveApproval(true),
                  onSkip: () => _conversation.resolveApproval(false),
                ),
              _bar(),
              const SizedBox(height: 4),
              _editor(),
            ],
          ),
        );
        return Column(
          mainAxisAlignment: .center,
          children: [
            if (banner != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: banner,
              ),
            if (!empty) Expanded(child: _buildChat()),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: math.max(
                  0,
                  box.maxHeight - (banner == null ? 0 : 88) - (empty ? 0 : 60),
                ),
              ),
              child: SingleChildScrollView(reverse: true, child: composer),
            ),
          ],
        );
      },
    );
  }

  Widget _greeting() {
    final a = context.l10n.assistant;
    final type = context.theme.typography;
    final hour = DateTime.now().hour;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: .start,
        spacing: 6,
        children: [
          Text(
            hour < 5 || hour >= 18
                ? a.emptyGreetingEvening
                : hour < 11
                ? a.emptyGreetingMorning
                : a.emptyGreetingAfternoon,
            style: type.titleLarge.emphasized.text,
          ),
          Text(a.emptySubtitle, style: type.bodyMedium.textMuted),
        ],
      ),
    );
  }

  Widget _bar() {
    final t = context.l10n;
    final theme = context.theme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final showHint = !_conversation.sending && constraints.maxWidth >= 580;
        return Row(
          children: [
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: MAttachedPopover(
                      controller: _picker,
                      width: 404,
                      builder: (context) {
                        return DesktopChatModelPicker(
                          groups: _groups,
                          providerId:
                              _conversation.selection.provider?.id ?? '',
                          modelId: _conversation.selection.modelId,
                          level: _conversation.selection.reasoningLevel,
                          catalogUpdatedAt:
                              _conversation.selection.catalogUpdatedAt,
                          onDownloadCatalog:
                              _conversation.selection.refreshCatalog,
                          onManageProviders: () {
                            _picker.hide();
                            _providersPage();
                          },
                          onFillKey: (p) {
                            _picker.hide();
                            _fillKey(p.id);
                          },
                          onChoice: (choice, close) async {
                            if (_conversation.sending) return false;
                            if (close) {
                              _picker.hide();
                              _inputFocusNode.requestFocus();
                            }
                            return _applyModel(choice);
                          },
                        );
                      },
                      child: _buildModelChip(t),
                    ),
                  ),
                  Flexible(
                    child: Builder(
                      builder: (anchor) => MInkWell(
                        enabled: !_conversation.sending,
                        backgroundColor: _conversation.hasSessionPermission
                            ? theme.colors.fill
                            : MColors.transparent,
                        borderRadius: BorderRadius.circular(
                          MuiRadius.forHeight(28),
                        ),
                        onTap: _conversation.sending
                            ? null
                            : () => _pickPermission(anchor),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 6,
                          ),
                          child: Row(
                            mainAxisSize: .min,
                            spacing: 5,
                            children: [
                              Icon(
                                LucideIcons.shieldCheck,
                                size: 14,
                                color: theme.colors.textMuted,
                              ),
                              Flexible(
                                child: Text(
                                  permissionModeLabel(
                                    t,
                                    _conversation.permissionMode,
                                  ),
                                  style: theme.typography.bodySmall.textMuted,
                                  maxLines: 1,
                                  overflow: .ellipsis,
                                ),
                              ),
                              if (!_conversation.sending)
                                Icon(
                                  LucideIcons.chevronDown,
                                  size: 12,
                                  color: theme.colors.textMuted,
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (_conversation.sending || showHint) ...[
              if (_conversation.sending)
                MButton(
                  label: t.assistant.stop,
                  variant: .tonal,
                  size: .sm,
                  icon: const Icon(LucideIcons.square, size: 10),
                  onPressed: _stop,
                )
              else
                Text(
                  t.assistant.sendHint,
                  style: theme.typography.labelSmall.textMuted,
                ),
            ],
          ],
        );
      },
    );
  }

  void _send() {
    _picker.hide();
    _submit(_inputController.text);
  }

  Widget _editor() {
    final a = context.l10n.assistant;
    final enabled = !_conversation.sending || _conversation.approval != null;
    final attached =
        _conversation.citedDiaryId != null ||
        _conversation.pendingImageName != null;
    final field = MField(
      groupId: _picker,
      controller: _inputController,
      focusNode: _inputFocusNode,
      enabled: enabled,
      autofocus: widget.host.active,
      variant: .plain,
      maxLines: 8,
      minHeight: 32,
      showClear: false,
      submitOnEnter: true,
      onSubmitted: (_) => _send(),
      hintText: a.inputHint,
      contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
    );
    final editor = MSurface.floating(
      radius: context.theme.containerRadius(.modal),
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: .stretch,
        mainAxisSize: .min,
        children: [
          if (attached) ...[
            Row(
              children: [
                if (_conversation.citedDiaryId case final id?)
                  Flexible(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 254),
                      child: DiaryCitations(
                        ids: [id],
                        raised: true,
                        onRemove: _removeCitation,
                      ),
                    ),
                  ),
                if (_conversation.pendingImageName case final name?)
                  ComposerImagePreview(
                    imageName: name,
                    onRemove: _removePendingImage,
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: field,
            ),
          ],
          Row(
            crossAxisAlignment: .end,
            children: [
              MIconButton(
                icon: const Icon(LucideIcons.image, size: 16),
                tooltip: a.toolSendImage,
                onPressed:
                    !_conversation.sending &&
                        _conversation.selection.canSendImage
                    ? _pickImage
                    : null,
              ),
              if (attached) const Spacer() else Expanded(child: field),
              ValueListenableBuilder(
                valueListenable: _inputController,
                builder: (_, value, _) {
                  final sendable =
                      enabled &&
                      (value.text.trim().isNotEmpty ||
                          _conversation.pendingImageName != null);
                  return MCircleButton(
                    size: 30,
                    icon: const Icon(LucideIcons.arrowUp, size: 16),
                    tooltip: a.send,
                    tone: sendable ? .filled : .tonal,
                    onPressed: sendable ? _send : null,
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
    final target = FileDropRegion(
      accepts: (paths) => _acceptImages && paths.any(FileExtensions.isImage),
      onFiles: _attachFiles,
      child: editor,
    );
    return Actions(
      actions: {
        if (_acceptImages)
          PasteTextIntent: CallbackAction<PasteTextIntent>(onInvoke: _paste),
      },
      child: target,
    );
  }
}

class _MoreButton extends StatelessWidget {
  const _MoreButton({required this.entries, this.size = 32});
  final List<MMenuEntry<String>> entries;
  final double size;

  @override
  Widget build(BuildContext context) => MMenuButton<String>(
    entries: entries,
    tooltip: context.l10n.common.more,
    onSelected: (_) {},
    child: SizedBox.square(
      dimension: size,
      child: Icon(
        LucideIcons.ellipsis,
        size: 16,
        color: context.theme.colors.textMuted,
      ),
    ),
  );
}

class _SessionRow extends StatefulWidget {
  const _SessionRow({
    super.key,
    required this.title,
    required this.selected,
    required this.pending,
    required this.streaming,
    required this.time,
    required this.entries,
    required this.onTap,
  });
  final String title;
  final bool selected;
  final bool pending;
  final bool streaming;
  final String time;
  final List<MMenuEntry<String>> entries;
  final VoidCallback onTap;

  @override
  State<_SessionRow> createState() => _SessionRowState();
}

class _SessionRowState extends State<_SessionRow> {
  bool _hover = false;
  bool _focus = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final type = context.theme.typography;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
      child: MouseRegion(
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: Focus(
          canRequestFocus: false,
          onFocusChange: (value) => setState(() => _focus = value),
          child: Semantics(
            selected: widget.selected,
            child: MInkWell(
              onTap: widget.onTap,
              onSecondaryTapAt: (pos) =>
                  MMenu.showAt(context, pos, entries: widget.entries),
              borderRadius: BorderRadius.circular(MuiRadius.forHeight(32)),
              backgroundColor: widget.selected
                  ? colors.selected
                  : MColors.transparent,
              hoverColor: widget.selected ? colors.fillHover : colors.fill,
              child: Container(
                height: 32,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  spacing: 6,
                  children: [
                    if (widget.pending)
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          shape: .circle,
                          color: colors.danger.solid,
                        ),
                      ),
                    Expanded(
                      child: Text(
                        widget.title,
                        maxLines: 1,
                        overflow: .ellipsis,
                        style: widget.selected
                            ? type.bodyMedium.emphasized.text
                            : type.bodyMedium.text,
                      ),
                    ),
                    if (_hover || _focus)
                      _MoreButton(entries: widget.entries, size: 24)
                    else if (widget.streaming)
                      const MSpinner(size: MSpinner.xs)
                    else
                      Text(
                        widget.pending
                            ? context.l10n.assistant.pendingApproval
                            : widget.time,
                        style: type.labelSmall.textMuted.tabular,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
