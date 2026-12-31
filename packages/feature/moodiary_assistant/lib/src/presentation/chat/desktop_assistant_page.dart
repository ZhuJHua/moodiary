import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_agent/moodiary_agent.dart';
import 'package:moodiary_assistant/src/application/assistant_settings.dart';
import 'package:moodiary_assistant/src/application/conversation_controller.dart';
import 'package:moodiary_assistant/src/application/model_selection.dart';
import 'package:moodiary_assistant/src/assistant_providers.dart';
import 'package:moodiary_assistant/src/presentation/chat/chat_list.dart';
import 'package:moodiary_assistant/src/presentation/chat/context_window_button.dart';
import 'package:moodiary_assistant/src/presentation/chat/conversation_controls.dart';
import 'package:moodiary_assistant/src/presentation/chat/conversation_messages.dart';
import 'package:moodiary_assistant/src/presentation/chat/desktop_chat_model_picker.dart';
import 'package:moodiary_assistant/src/presentation/chat/desktop_diary_scope.dart';
import 'package:moodiary_assistant/src/presentation/chat/diary_citations.dart';
import 'package:moodiary_assistant/src/presentation/chat/session_history.dart';
import 'package:moodiary_assistant/src/presentation/chat/tool_approval_card.dart';
import 'package:moodiary_assistant/src/presentation/widget/permission_mode_sheet.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_native/moodiary_native.dart';
import 'package:moodiary_router/moodiary_router.dart';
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
    this.localStarter,
  });

  /// Sets up the on-device model when no provider is configured.
  final Widget? localStarter;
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
  final _composerGroup = Object();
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
      ref.read(assistantBackendsProvider),
      ref.read(llmPresetRepositoryProvider),
    ),
    memories: ref.read(memoryRepositoryProvider),
    semanticEnabled: () => ref.read(semanticSearchProvider) != null,
    citedDiaryId: widget.initialSessionId == null ? widget.citedDiaryId : null,
    l10n: context.l10n,
    onTurnStarted: () => _listKey.currentState?.pinToBottom(),
  );
  bool _initialized = false;
  bool get _disclaimerAccepted =>
      ref.watch(kvValueProvider(_conversation.disclaimerKey));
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
    _conversation.l10n = context.l10n;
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
    final disclaimer = _conversation.disclaimerKeyFor(choice.providerId);
    if (_conversation.pinsOnSwitchTo(choice.providerId) &&
        disclaimer.get() != true) {
      final accepted = await reviewDisclaimer(context, disclaimer);
      if (!mounted || !accepted) return false;
    }
    return _conversation.applyModel(choice);
  }

  Future<void> _compactNow() => compactConversationWithFeedback(
    _conversation,
    context.l10n,
    isMounted: () => mounted,
  );

  Future<void> _showDisclaimer() async {
    if (await reviewDisclaimer(context, _conversation.disclaimerKey) &&
        mounted) {
      await _conversation.refreshReady();
    }
  }

  Future<void> _pickFiles() async {
    if (_conversation.sending || _conversation.sessionBlocked) return;
    final picker = ref.read(filePickerProvider);
    final extensions = _conversation.selection.canSendImage
        ? [...FileExtensions.textDocuments, ...FileExtensions.images]
        : FileExtensions.textDocuments;
    final files = await picker.pickFiles(allowedExtensions: extensions);
    if (files.isNotEmpty && mounted) await _attach(files);
  }

  Future<void> _attach(List<XFile> files) async {
    final attached = await attachPickedAssistantFiles(
      files: files,
      conversation: _conversation,
      heifDecoder: ref.read(heifDecoderProvider),
      l10n: context.l10n,
      isMounted: () => mounted && widget.host.active,
    );
    if (attached && mounted) _inputFocusNode.requestFocus();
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
  Widget? _statusBanner(Translations l10n) => conversationStatus(
    l10n,
    _conversation,
    openSettings: _openSettings,
    fillKey: _fillKey,
    pickModel: _pickModel,
  );
  Widget _buildModelChip(Translations l10n) =>
      conversationModelChip(l10n, _conversation, _pickModel);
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
    final groups = (await _conversation.selection.providerGroups())
        .where((g) => _conversation.canMoveTo(g.provider.id))
        .toList();
    if (!mounted || _conversation.sending || !widget.host.active) return;
    if (groups.isEmpty &&
        _conversation.pinned &&
        ref.read(localAssistantProvider) != null) {
      return widget.host.openSettings(LocalModelsRoute.path);
    }
    if (groups.isEmpty) return _providersPage();
    setState(() => _groups = groups);
    _picker.show();
  }

  bool get _canAttachFiles =>
      mounted &&
      widget.host.active &&
      !_conversation.sessionBlocked &&
      !_conversation.sending;

  bool get _acceptImages =>
      _canAttachFiles && _conversation.selection.canSendImage;

  bool _acceptsDroppedPath(String path) =>
      FileExtensions.isTextDocument(path) ||
      (_conversation.selection.canSendImage && FileExtensions.isImage(path));

  Future<void> _attachFiles(List<String> paths) async {
    if (!_canAttachFiles) return;
    final supported = [
      for (final path in paths)
        if (_acceptsDroppedPath(path)) XFile(path),
    ];
    if (supported.isNotEmpty) await _attach(supported);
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
    final l10n = context.l10n;
    if (_conversation.sending ||
        _inputController.text.isNotEmpty ||
        _conversation.pendingFiles.isNotEmpty ||
        _conversation.pendingImageName != null ||
        _conversation.citedDiaryId != null) {
      final proceed = await MAlert.confirm(
        context,
        title: _conversation.sending
            ? l10n.assistant.stopAndSwitch
            : l10n.assistant.discardDraft,
        message: _conversation.sending
            ? l10n.assistant.partialReply
            : l10n.assistant.discardHint,
        confirmLabel: _conversation.sending ? l10n.assistant.stop : null,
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
    final l10n = context.l10n;
    final confirmed = await MAlert.confirm(
      context,
      title: l10n.assistant.deleteChat,
      message: sessionTitle(session, l10n),
      confirmLabel: l10n.common.delete,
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
    final l10n = context.l10n;
    final selected = _conversation.session?.id;
    final groups = sessionHistoryGroups(widget.sessions, now: DateTime.now());
    return Column(
      children: [
        DesktopPaneHeader(
          title: l10n.assistant.chats,
          actions: [
            _newChat(),
            MIconButton(
              size: .sm,
              icon: const Icon(LucideIcons.panelLeftClose, size: 16),
              tooltip: l10n.assistant.toggleChats,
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
                    title: sessionTitle(session, l10n),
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
    final starter = ref.watch(localAssistantProvider) == null
        ? null
        : widget.host.localStarter;
    final l10n = context.l10n;
    return Column(
      children: [
        DesktopPaneHeader(
          title: l10n.assistant.settingFunctionAIAssistant,
          actions: [_settingsButton()],
        ),
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              child: SizedBox(
                width: 430,
                child: MEmptyState(
                  icon: starter == null
                      ? LucideIcons.cloudOff
                      : LucideIcons.sparkles,
                  title: l10n.assistant.noModelConnected,
                  description: l10n.assistant.connectHint,
                  action: starter == null
                      ? Column(
                          mainAxisSize: .min,
                          spacing: 16,
                          children: [
                            MButton(
                              label: l10n.assistant.connectModel,
                              onPressed: _providersPage,
                            ),
                            Text(
                              l10n.assistant.keyPrivacy,
                              textAlign: .center,
                              style:
                                  context.theme.typography.labelSmall.textMuted,
                            ),
                          ],
                        )
                      : Column(
                          mainAxisSize: .min,
                          spacing: 12,
                          children: [
                            MListGroup(
                              children: [
                                starter,
                                MListTile(
                                  title: l10n.assistant.localCloud,
                                  subtitle: l10n.assistant.localKey,
                                  trailing: MButton(
                                    label: l10n.assistant.localConnect,
                                    variant: .tonal,
                                    size: .sm,
                                    onPressed: _providersPage,
                                  ),
                                ),
                              ],
                            ),
                            MButton(
                              label: l10n.assistant.localOthers,
                              variant: .plain,
                              size: .sm,
                              onPressed: () => widget.host.openSettings(
                                LocalModelsRoute.path,
                              ),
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
    final l10n = context.l10n;
    ref.listen(assistantBackendsProvider, (_, next) {
      unawaited(_conversation.updateBackends(next));
    });
    ref.listen(configuredProvidersProvider, (_, next) {
      if (next.hasValue && !_conversation.sending) {
        unawaited(_conversation.refreshReady());
      }
    });
    if (!_conversation.selection.resolved || _loading) {
      return const Center(child: MSpinner());
    }
    if (_conversation.selection.providers.isEmpty &&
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
              title: _titleText(l10n),
              leading: [
                if (widget.collapsed) ...[
                  MIconButton(
                    size: .sm,
                    icon: const Icon(LucideIcons.panelLeftOpen, size: 16),
                    tooltip: l10n.assistant.toggleChats,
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
                      label: l10n.assistant.menuCompactNow,
                      icon: LucideIcons.foldVertical,
                      enabled:
                          _disclaimerAccepted &&
                          !_conversation.sessionBlocked &&
                          _conversation.session != null &&
                          !_conversation.sending,
                      onSelected: _compactNow,
                    ),
                    if (_conversation.session case final session?)
                      ..._actions(session),
                    const MMenuDivider(),
                    MMenuEntry(
                      value: 'settings',
                      label: l10n.assistant.menuSettings,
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
                  child:
                      !_disclaimerAccepted &&
                          !_conversation.backendUnavailable &&
                          _conversation.selection.provider != null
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
              if (_conversation.approval case final request?) ...[
                PendingApprovalCard(
                  request: request,
                  onApprove: () => _conversation.resolveApproval(true),
                  onSkip: () => _conversation.resolveApproval(false),
                ),
                const SizedBox(height: 8),
              ],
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
    final l10n = context.l10n;
    final type = context.theme.typography;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: .start,
        spacing: 6,
        children: [
          Text(assistantGreeting(l10n), style: type.titleLarge.emphasized.text),
          Text(l10n.assistant.emptySubtitle, style: type.bodyMedium.textMuted),
        ],
      ),
    );
  }

  void _send() {
    _picker.hide();
    _submit(_inputController.text);
  }

  Widget _editor() {
    final l10n = context.l10n;
    final theme = context.theme;
    final enabled =
        !_conversation.sessionBlocked &&
        (!_conversation.sending || _conversation.approval != null);
    final hasCitationOrImage =
        _conversation.citedDiaryId != null ||
        _conversation.pendingImageName != null;

    final field = MField(
      groupId: _composerGroup,
      controller: _inputController,
      focusNode: _inputFocusNode,
      enabled: enabled,
      autofocus: widget.host.active,
      variant: .plain,
      maxLines: 8,
      minHeight: 36,
      showClear: false,
      submitOnEnter: true,
      onSubmitted: (_) => _send(),
      hintText: l10n.assistant.inputHint,
      contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
    );

    final modelPicker = MAttachedPopover(
      controller: _picker,
      groupId: _composerGroup,
      width: 404,
      builder: (context) {
        final localOnly =
            _conversation.pinned || _groups.every((g) => g.provider.isLocal);
        return DesktopChatModelPicker(
          groups: _groups,
          pinned: _conversation.pinned,
          localOnly: localOnly,
          providerId: _conversation.selection.provider?.id ?? '',
          modelId: _conversation.selection.modelId,
          level: _conversation.selection.reasoningLevel,
          catalogUpdatedAt: _conversation.selection.catalogUpdatedAt,
          contextLimitOf: (p, m) => _conversation.selection.backends
              .of(p.id)
              ?.describe(p, m)
              .contextLimit,
          onDownloadCatalog: _conversation.pinned
              ? () async => _groups
              : _conversation.selection.refreshCatalog,
          onManageProviders: () {
            _picker.hide();
            if (localOnly && ref.read(localAssistantProvider) != null) {
              widget.host.openSettings(LocalModelsRoute.path);
            } else {
              _providersPage();
            }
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
      child: _buildModelChip(l10n),
    );

    final permissionChip = Builder(
      builder: (anchor) => MInkWell(
        enabled: !_conversation.sending,
        backgroundColor: _conversation.hasSessionPermission
            ? theme.colors.fill
            : MColors.transparent,
        hoverColor: _conversation.hasSessionPermission
            ? theme.colors.fillHover
            : theme.colors.fill,
        pressedColor: _conversation.hasSessionPermission
            ? theme.colors.fillPressed
            : theme.colors.fillHover,
        borderRadius: BorderRadius.circular(MuiRadius.forHeight(32)),
        onTap: _conversation.sending ? null : () => _pickPermission(anchor),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 32),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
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
                    permissionModeLabel(l10n, _conversation.permissionMode),
                    style: theme.typography.labelSmall.textMuted,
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
    );

    final editor = MSurface.floating(
      radius: theme.containerRadius(.modal),
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: .stretch,
        mainAxisSize: .min,
        children: [
          if (hasCitationOrImage)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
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
            ),
          if (_conversation.pendingFiles.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 2, 4, 4),
              child: ComposerFileAttachments(
                files: _conversation.pendingFiles,
                onRemoveAt: _conversation.removePendingFileAt,
              ),
            ),
          field,
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: Row(
                  spacing: 2,
                  children: [
                    Builder(
                      builder: (anchor) => MIconButton(
                        icon: const Icon(LucideIcons.plus, size: 16),
                        tooltip: l10n.assistant.addContextTitle,
                        onPressed: enabled && !_conversation.sending
                            ? () {
                                if (_picker.isShowing) _picker.hide();
                                unawaited(
                                  showAddContextMenu(
                                    anchor,
                                    l10n: l10n,
                                    onPickFile: _pickFiles,
                                  ),
                                );
                              }
                            : null,
                      ),
                    ),
                    Flexible(child: modelPicker),
                    Flexible(child: permissionChip),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ContextWindowButton(
                conversation: _conversation,
                draftListenable: _inputController,
                groupId: _composerGroup,
                active: widget.host.active,
              ),
              const SizedBox(width: 4),
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: _inputController,
                builder: (_, value, _) {
                  if (_conversation.sending && _conversation.approval == null) {
                    return MCircleButton(
                      size: 32,
                      icon: const Icon(LucideIcons.square, size: 13),
                      tooltip: l10n.assistant.stop,
                      tone: .filled,
                      onPressed: _stop,
                    );
                  }
                  final sendable =
                      enabled &&
                      _conversation.selection.provider != null &&
                      (value.text.trim().isNotEmpty ||
                          (_conversation.approval == null &&
                              (_conversation.pendingFiles.isNotEmpty ||
                                  _conversation.pendingImageName != null)));
                  return MCircleButton(
                    size: 32,
                    icon: const Icon(LucideIcons.arrowUp, size: 16),
                    tooltip: l10n.assistant.send,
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
      accepts: (paths) => _canAttachFiles && paths.any(_acceptsDroppedPath),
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
              pressedColor: widget.selected
                  ? colors.fillPressed
                  : colors.fillHover,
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
