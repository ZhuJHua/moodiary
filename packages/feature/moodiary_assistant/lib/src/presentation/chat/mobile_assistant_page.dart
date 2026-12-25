import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_agent/moodiary_agent.dart';
import 'package:moodiary_assistant/src/application/attached_file.dart';
import 'package:moodiary_assistant/src/application/conversation_controller.dart';
import 'package:moodiary_assistant/src/application/model_selection.dart';
import 'package:moodiary_assistant/src/application/tool_approval.dart';
import 'package:moodiary_assistant/src/assistant_providers.dart';
import 'package:moodiary_assistant/src/presentation/chat/chat_list.dart';
import 'package:moodiary_assistant/src/presentation/chat/context_window_button.dart';
import 'package:moodiary_assistant/src/presentation/chat/conversation_controls.dart';
import 'package:moodiary_assistant/src/presentation/chat/conversation_messages.dart';
import 'package:moodiary_assistant/src/presentation/chat/diary_citations.dart';
import 'package:moodiary_assistant/src/presentation/chat/mobile_chat_model_picker.dart';
import 'package:moodiary_assistant/src/presentation/chat/tool_approval_card.dart';
import 'package:moodiary_assistant/src/presentation/widget/permission_mode_sheet.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:mui/mui.dart';

const double _kComposerControlSize = 40;

const double _kComposerHeightEstimate = 102;

enum _ConversationAction { permission, compact, settings }

class MobileAssistantPage extends ConsumerStatefulWidget {
  final String? initialSessionId;

  final String? initialTitle;

  final String? citedDiaryId;

  const MobileAssistantPage({
    super.key,
    this.initialSessionId,
    this.initialTitle,
    this.citedDiaryId,
  });

  factory MobileAssistantPage.fromRoute(GoRouterState state) =>
      MobileAssistantPage(
        initialSessionId: state.params['session_id'] as String?,
        initialTitle: state.params['title'] as String?,
        citedDiaryId: state.params['cited_diary_id'] as String?,
      );

  @override
  ConsumerState<MobileAssistantPage> createState() =>
      _MobileAssistantPageState();
}

class _MobileAssistantPageState extends ConsumerState<MobileAssistantPage> {
  double _composerHeight = _kComposerHeightEstimate;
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
    citedDiaryId: widget.initialSessionId == null ? widget.citedDiaryId : null,
    translations: context.l10n,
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
    _conversation.translations = context.l10n;
    if (_initialized) return;
    _initialized = true;
    _conversation.addListener(_changed);
    _inputFocusNode.addListener(_onInputFocusChanged);
    final id = widget.initialSessionId;
    unawaited(_initSession(id));
  }

  Future<void> _initSession(String? id) async {
    if (id == null) {
      await _conversation.refreshReady();
    } else {
      await _openSession(id);
    }
    if (mounted &&
        !_conversation.backendUnavailable &&
        _conversation.selection.provider != null &&
        !(_conversation.disclaimerKey.get() ?? false)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            !_conversation.backendUnavailable &&
            _conversation.selection.provider != null) {
          _showDisclaimer();
        }
      });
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
    if (_conversation.pinsOnSwitchTo(choice.providerId) &&
        !_conversation.disclaimerAcceptedFor(choice.providerId)) {
      final accepted = await reviewDisclaimer(
        context,
        offline: _conversation.isOfflineProvider(choice.providerId),
      );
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
    if (await reviewDisclaimer(context, offline: _conversation.isOffline) &&
        mounted) {
      await _conversation.refreshReady();
    }
  }

  Future<void> _pickFiles() async {
    if (_conversation.sending || _conversation.sessionBlocked) return;
    final picker = ref.read(filePickerProvider);
    _inputFocusNode.unfocus();
    final files = await picker.pickFiles(
      allowedExtensions: FileExtensions.textDocuments,
    );
    if (files.isEmpty || !mounted) return;
    await attachPickedAssistantFiles(
      files: files,
      conversation: _conversation,
      heifDecoder: null,
      l10n: context.l10n,
      isMounted: () => mounted,
    );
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
    composerHeight: _composerHeight,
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

  Future<void> _openSession(String id) async {
    final result = await _conversation.loadSessionById(id);
    if (!mounted || result == .superseded) return;
    if (result == .missing) {
      unawaited(Navigator.of(context).maybePop());
      return;
    }
    _listKey.currentState?.pinToBottom();
  }

  Future<void> _pickModel() async {
    if (_conversation.sending) return;
    final groups = await _conversation.selection.providerGroups();
    if (!mounted) return;
    if (groups.isEmpty) {
      await const AssistantProvidersRoute().push(context);
      await _conversation.refreshReady();
      return;
    }
    final choice = await showMobileChatModelPicker(
      context,
      groups: groups,
      providerId: _conversation.selection.provider?.id ?? '',
      modelId: _conversation.selection.modelId,
      level: _conversation.selection.reasoningLevel,
      catalogUpdatedAt: _conversation.selection.catalogUpdatedAt,
      onDownloadCatalog: _conversation.selection.refreshCatalog,
      onManageProviders: () async {
        await const AssistantProvidersRoute().push(context);
        await _conversation.refreshReady();
      },
      onFillKey: (provider) => _fillKey(provider.id),
    );
    if (choice != null && mounted) await _applyModel(choice);
  }

  Future<void> _fillKey(String providerId) async {
    await AssistantProviderEditRoute(id: providerId).push(context);
    await _conversation.refreshReady();
  }

  void _onConversationAction(
    BuildContext anchorContext,
    _ConversationAction action,
  ) {
    switch (action) {
      case .permission:
        unawaited(_pickPermission(anchorContext));
      case .compact:
        unawaited(_compactNow());
      case .settings:
        unawaited(_openSettings());
    }
  }

  Future<void> _openFullscreenComposer() async {
    final edited = await Navigator.of(context).push<String>(
      MPageRoute(
        fullscreenDialog: true,
        builder: (_) => _FullscreenComposerPage(text: _inputController.text),
      ),
    );
    if (edited == null || !mounted) return;
    _inputController
      ..text = edited
      ..selection = TextSelection.collapsed(offset: edited.length);
    _inputFocusNode.requestFocus();
  }

  Future<void> _openSettings() async {
    await const AssistantSettingRoute().push(context);
    await _conversation.refreshReady();
  }

  Widget _buildConversation(BuildContext context) {
    final composer = _AssistantComposer(
      conversation: _conversation,
      controller: _inputController,
      focusNode: _inputFocusNode,
      sending: _conversation.sending,
      unavailable: _conversation.sessionBlocked,
      hasProvider: _conversation.selection.provider != null,
      onSend: () => _submit(_inputController.text),
      onStop: _stop,
      onPickFiles: _pickFiles,
      onSendImage: _conversation.selection.canSendImage ? _pickImage : null,
      onFullscreen: _openFullscreenComposer,
      pendingFiles: _conversation.pendingFiles,
      onRemoveFileAt: _conversation.removePendingFileAt,
      pendingImageName: _conversation.pendingImageName,
      onRemoveImage: _removePendingImage,
      citedDiaryId: _conversation.citedDiaryId,
      onRemoveCitation: _removeCitation,
      modelChip: _conversation.selection.resolved
          ? _buildModelChip(context.l10n)
          : null,
      approval: _conversation.approval,
      onApprove: () => _conversation.resolveApproval(true),
      onSkip: () => _conversation.resolveApproval(false),
    );

    return Column(
      children: [
        ?_statusBanner(context.l10n),
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(child: _buildChat()),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: _SizeReporter(
                  onHeight: (height) {
                    if (mounted) setState(() => _composerHeight = height);
                  },
                  child: composer,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    final Widget chatArea =
        !_disclaimerAccepted &&
            !_conversation.backendUnavailable &&
            _conversation.selection.provider != null
        ? DisclaimerGate(onReview: _showDisclaimer)
        : _buildConversation(context);

    return MScaffold(
      avoidKeyboard: true,
      appBar: MAppBar(
        title: Text(_titleText(l10n), maxLines: 1, overflow: .ellipsis),
        actions: [
          Builder(
            builder: (anchorContext) => MMenuButton<_ConversationAction>(
              tooltip: l10n.common.more,
              entries: [
                MMenuEntry(
                  value: .permission,
                  label: l10n.assistant.permissionTitle,
                  icon: LucideIcons.shieldCheck,
                  enabled: !_conversation.sending,
                ),
                MMenuEntry(
                  value: .compact,
                  label: l10n.assistant.menuCompactNow,
                  icon: LucideIcons.foldVertical,
                  enabled:
                      _disclaimerAccepted &&
                      !_conversation.sessionBlocked &&
                      _conversation.session != null &&
                      !_conversation.sending,
                ),
                MMenuEntry(
                  value: .settings,
                  label: l10n.assistant.menuSettings,
                  icon: LucideIcons.settings2,
                ),
              ],
              onSelected: (action) =>
                  _onConversationAction(anchorContext, action),
              child: Padding(
                padding: const .all(12),
                child: Icon(
                  LucideIcons.ellipsisVertical,
                  color: context.theme.colors.textMuted,
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: chatArea,
    );
  }
}

class _AssistantComposer extends StatefulWidget {
  final AssistantConversationController conversation;
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool sending;
  final bool unavailable;
  final bool hasProvider;
  final VoidCallback onSend;
  final VoidCallback onStop;

  final VoidCallback onPickFiles;
  final VoidCallback? onSendImage;
  final VoidCallback onFullscreen;
  final List<AttachedTextFile> pendingFiles;
  final ValueChanged<int> onRemoveFileAt;
  final String? pendingImageName;
  final VoidCallback onRemoveImage;
  final String? citedDiaryId;
  final VoidCallback onRemoveCitation;
  final Widget? modelChip;
  final ToolApprovalRequest? approval;
  final VoidCallback onApprove;
  final VoidCallback onSkip;

  const _AssistantComposer({
    required this.conversation,
    required this.controller,
    required this.focusNode,
    required this.sending,
    this.unavailable = false,
    this.hasProvider = true,
    required this.onSend,
    required this.onStop,
    required this.onPickFiles,
    required this.onSendImage,
    required this.onFullscreen,
    required this.pendingFiles,
    required this.onRemoveFileAt,
    required this.pendingImageName,
    required this.onRemoveImage,
    required this.citedDiaryId,
    required this.onRemoveCitation,
    required this.modelChip,
    required this.approval,
    required this.onApprove,
    required this.onSkip,
  });

  @override
  State<_AssistantComposer> createState() => _AssistantComposerState();
}

class _AssistantComposerState extends State<_AssistantComposer> {
  bool _overflowing = false;

  int _maxLines(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    if (scale >= 1.6) return 3;
    if (scale >= 1.3) return 4;
    return 6;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final approval = widget.approval;
    final inputEnabled =
        !widget.unavailable && (!widget.sending || approval != null);
    return SafeArea(
      top: false,
      bottom: false,
      child: Padding(
        padding: .fromLTRB(12, 0, 12, 8 + MediaQuery.paddingOf(context).bottom),
        child: GestureDetector(
          behavior: .opaque,
          child: Column(
            mainAxisSize: .min,
            crossAxisAlignment: .stretch,
            spacing: 8.0,
            children: [
              if (approval != null)
                PendingApprovalCard(
                  request: approval,
                  onApprove: widget.onApprove,
                  onSkip: widget.onSkip,
                ),
              MGlassContainer.card(
                borderRadius: context.theme.containerRadius(.modal),
                padding: const .all(composerPadding),
                child: Column(
                  mainAxisSize: .min,
                  crossAxisAlignment: .stretch,
                  children: [
                    if (widget.citedDiaryId case final cited?)
                      Padding(
                        padding: const .fromLTRB(8, 6, 8, 2),
                        child: DiaryCitations(
                          ids: [cited],
                          raised: true,
                          onRemove: widget.onRemoveCitation,
                        ),
                      ),
                    if (widget.pendingImageName != null)
                      ComposerImagePreview(
                        imageName: widget.pendingImageName!,
                        onRemove: widget.onRemoveImage,
                      ),
                    if (widget.pendingFiles.isNotEmpty)
                      Padding(
                        padding: const .fromLTRB(8, 6, 8, 2),
                        child: ComposerFileAttachments(
                          files: widget.pendingFiles,
                          onRemoveAt: widget.onRemoveFileAt,
                        ),
                      ),
                    Padding(
                      padding: const .fromLTRB(8, 8, 8, 6),
                      child: NotificationListener<ScrollMetricsNotification>(
                        onNotification: (notification) {
                          final overflowing =
                              notification.metrics.maxScrollExtent > 0;
                          if (overflowing != _overflowing) {
                            setState(() => _overflowing = overflowing);
                          }
                          return false;
                        },
                        child: MField(
                          controller: widget.controller,
                          focusNode: widget.focusNode,
                          enabled: inputEnabled,
                          maxLines: _maxLines(context),
                          variant: .plain,
                          showClear: false,
                          textInputAction: .send,
                          hintText: l10n.assistant.inputHint,
                          onSubmitted: (_) => widget.onSend(),
                        ),
                      ),
                    ),
                    Row(
                      mainAxisAlignment: .spaceBetween,
                      children: [
                        Builder(
                          builder: (anchor) => MIconButton(
                            tooltip: l10n.assistant.addContextTitle,
                            onPressed: !widget.unavailable && !widget.sending
                                ? () => unawaited(
                                    showAddContextMenu(
                                      anchor,
                                      l10n: l10n,
                                      onPickFile: widget.onPickFiles,
                                      onPickImage: widget.onSendImage,
                                    ),
                                  )
                                : null,
                            diameter: _kComposerControlSize,
                            icon: const Icon(LucideIcons.plus),
                          ),
                        ),
                        Expanded(
                          child: Row(
                            mainAxisAlignment: .end,
                            children: [
                              if (_overflowing) ...[
                                MIconButton(
                                  tooltip: l10n.assistant.composerFullscreen,
                                  onPressed: widget.onFullscreen,
                                  diameter: _kComposerControlSize,
                                  icon: const Icon(LucideIcons.maximize2),
                                ),
                                const SizedBox(width: 4),
                              ],
                              if (widget.modelChip case final chip?) ...[
                                Flexible(child: chip),
                                const SizedBox(width: 4),
                              ],
                              ContextWindowButton(
                                conversation: widget.conversation,
                                draftListenable: widget.controller,
                              ),
                              const SizedBox(width: 6),
                              ValueListenableBuilder<TextEditingValue>(
                                valueListenable: widget.controller,
                                builder: (context, value, _) {
                                  if (widget.sending && approval == null) {
                                    return MCircleButton(
                                      tooltip: l10n.assistant.stop,
                                      onPressed: widget.onStop,
                                      size: _kComposerControlSize,
                                      icon: const Icon(LucideIcons.square),
                                    );
                                  }
                                  final canSend =
                                      !widget.unavailable &&
                                      widget.hasProvider &&
                                      (value.text.trim().isNotEmpty ||
                                          (approval == null &&
                                              (widget.pendingFiles.isNotEmpty ||
                                                  widget.pendingImageName !=
                                                      null)));
                                  return MCircleButton(
                                    tooltip: l10n.assistant.send,
                                    onPressed: canSend ? widget.onSend : null,
                                    size: _kComposerControlSize,
                                    icon: const Icon(LucideIcons.arrowUp),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SizeReporter extends StatefulWidget {
  final Widget child;
  final ValueChanged<double> onHeight;

  const _SizeReporter({required this.child, required this.onHeight});

  @override
  State<_SizeReporter> createState() => _SizeReporterState();
}

class _SizeReporterState extends State<_SizeReporter> {
  final _key = GlobalKey();
  double _last = -1;

  @override
  void initState() {
    super.initState();
    _schedule();
  }

  void _schedule() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final box = _key.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.hasSize) return;
      final height = box.size.height;
      if ((height - _last).abs() < 0.5) return;
      _last = height;
      widget.onHeight(height);
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<SizeChangedLayoutNotification>(
      onNotification: (_) {
        _schedule();
        return true;
      },
      child: SizeChangedLayoutNotifier(
        child: KeyedSubtree(key: _key, child: widget.child),
      ),
    );
  }
}

class _FullscreenComposerPage extends StatefulWidget {
  final String text;

  const _FullscreenComposerPage({required this.text});

  @override
  State<_FullscreenComposerPage> createState() =>
      _FullscreenComposerPageState();
}

class _FullscreenComposerPageState extends State<_FullscreenComposerPage> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.text,
  )..selection = TextSelection.collapsed(offset: widget.text.length);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return MScaffold(
      appBar: MAppBar(
        title: Text(l10n.assistant.composerFullscreen),
        actions: [
          Padding(
            padding: const .only(right: 8),
            child: MButton(
              variant: .plain,
              label: l10n.common.ok,
              onPressed: () => Navigator.of(context).pop(_controller.text),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const .fromLTRB(16, 8, 16, 16),
          child: MField(
            controller: _controller,
            autofocus: true,
            maxLines: null,
            expands: true,
            variant: .plain,
            showClear: false,
            hintText: l10n.assistant.inputHint,
          ),
        ),
      ),
    );
  }
}
