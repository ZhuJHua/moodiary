import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:moodiary_agent/moodiary_agent.dart';
import 'package:moodiary_assistant/src/application/attached_file.dart';
import 'package:moodiary_assistant/src/application/chat_controller.dart';
import 'package:moodiary_assistant/src/application/chat_items.dart';
import 'package:moodiary_assistant/src/application/context_compaction_controller.dart';
import 'package:moodiary_assistant/src/application/context_window_usage.dart';
import 'package:moodiary_assistant/src/application/diary_citation.dart';
import 'package:moodiary_assistant/src/application/model_selection.dart';
import 'package:moodiary_assistant/src/application/session_title_controller.dart';
import 'package:moodiary_assistant/src/application/streaming_reply.dart';
import 'package:moodiary_assistant/src/application/tool_approval.dart';
import 'package:moodiary_assistant/src/data/assistant_backends.dart';
import 'package:moodiary_assistant/src/data/assistant_defs.dart';
import 'package:moodiary_assistant/src/data/assistant_tools.dart';
import 'package:moodiary_assistant/src/data/chat_repository.dart';
import 'package:moodiary_assistant/src/data/tool_call_data.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_storage/moodiary_storage.dart';

enum SessionLoadResult { loaded, missing, superseded }

enum CompactionResult { nothing, failed, compacted }

class AssistantConversationController extends ChangeNotifier {
  AssistantConversationController({
    required this.chats,
    required this.selection,
    required this.memories,
    this.semanticEnabled,
    this._citedDiaryId,
    required this.translations,
    this.onTurnStarted,
  }) : chat = AssistantChatController(repository: chats);
  final ChatRepository chats;
  final AssistantChatController chat;
  final AssistantModelSelection selection;
  final MemoryRepository memories;
  final bool Function()? semanticEnabled;
  Translations translations;
  final VoidCallback? onTurnStarted;
  bool _disposed = false;
  int get generation => _generation;

  String get _effectiveProviderId {
    final sessionProvider = session?.providerId ?? '';
    if (sessionProvider.isNotEmpty) return sessionProvider;
    final selected = selection.provider?.id ?? '';
    if (selected.isNotEmpty) return selected;
    final last = MoodiaryKVs.assistantLastProviderId.get() ?? '';
    if (last.isNotEmpty) return last;
    return MoodiaryKVs.assistantActiveProviderId.get() ?? '';
  }

  bool isOfflineProvider(String providerId) =>
      selection.backends.isOffline(providerId);

  bool get isOffline => isOfflineProvider(_effectiveProviderId);

  MoodiaryKVs<bool> disclaimerKeyFor(String providerId) =>
      isOfflineProvider(providerId)
      ? MoodiaryKVs.assistantLocalDisclaimerAccepted
      : MoodiaryKVs.assistantDisclaimerAccepted;

  MoodiaryKVs<bool> get disclaimerKey => disclaimerKeyFor(_effectiveProviderId);

  bool disclaimerAcceptedFor(String providerId) =>
      disclaimerKeyFor(providerId).get() ?? false;

  bool get _disclaimerAccepted => disclaimerKey.get() ?? false;
  StreamSubscription<AssistantStreamEvent>? _streamSub;

  StreamingReply? _reply;
  List<String> _staleReplyIds = [];

  int _generation = 0;

  bool _sending = false;
  bool get sending => _sending;
  List<AttachedTextFile> _pendingFiles = const [];
  List<AttachedTextFile> get pendingFiles => _pendingFiles;
  String? _pendingImageName;
  String? get pendingImageName => _pendingImageName;
  String? _citedDiaryId;
  String? get citedDiaryId => _citedDiaryId;

  int addPendingFiles(Iterable<AttachedTextFile> files) {
    final incoming = files.toList();
    if (incoming.isEmpty) return 0;
    final next = [..._pendingFiles];
    var dropped = 0;
    for (final file in incoming) {
      final existing = next.indexWhere((f) => f.name == file.name);
      if (existing >= 0) {
        next[existing] = file;
      } else if (next.length < kMaxPendingAttachedFiles) {
        next.add(file);
      } else {
        dropped++;
      }
    }
    if (dropped < incoming.length) {
      _pendingFiles = List.unmodifiable(next);
      _warmUp();
      notifyListeners();
    }
    return dropped;
  }

  void removePendingFileAt(int index) {
    if (index < 0 || index >= _pendingFiles.length) return;
    final next = [..._pendingFiles]..removeAt(index);
    _pendingFiles = next.isEmpty ? const [] : List.unmodifiable(next);
    notifyListeners();
  }

  void setPendingImage(String? name) {
    _pendingImageName = name;
    notifyListeners();
  }

  void clearCitation() {
    _citedDiaryId = null;
    notifyListeners();
  }

  void setPermission(AssistantPermissionMode mode) {
    _sessionPermission = mode;
    notifyListeners();
  }

  final _compaction = ContextCompactionController();
  final _title = SessionTitleController();
  final ToolApprovalGate _approvalGate = ToolApprovalGate();

  ToolApprovalRequest? _approval;
  ToolApprovalRequest? get approval => _approval;
  AssistantPermissionMode? _sessionPermission;
  bool get hasSessionPermission => _sessionPermission != null;
  String? _queuedText;
  AssistantTurnControl? _control;
  bool _switching = false;
  int _backgroundRevision = 0;

  int get lastTurnInputTokens => anchoredInputTokensOf(chat.items, session);

  bool get isCompacted => session?.compactedSummary?.isNotEmpty ?? false;

  bool get canCompact {
    final current = session;
    if (sending || current == null || !canMutate) return false;
    return _compaction.hasPending(
      session: current,
      orderedMessages: _compactionMessages(),
      lastInputTokens: contextWindowUsage().used,
      contextLimit: selection.contextLimit,
    );
  }

  ContextWindowUsage contextWindowUsage({String draftText = ''}) {
    final tools = selection.canUseTools;
    final memory = tools && (MoodiaryKVs.assistantMemoryEnabled.get() ?? true);
    final notes = MoodiaryKVs.assistantUserNotes.get() ?? '';
    return computeContextWindowUsage(
      contextLimit: selection.contextLimit,
      isOffline: isOffline,
      toolsEnabled: tools,
      memoryEnabled: memory,
      canSendImage: selection.canSendImage,
      notes: notes,
      items: chat.items,
      session: session,
      draftText: draftText,
      pendingFiles: pendingFiles,
      citedDiaryId: citedDiaryId,
      pendingImageName: pendingImageName,
    );
  }

  ChatSession? _session;
  ChatSession? get session => _session;

  AssistantBackend? get _sessionBackend => switch (session) {
    final session? => selection.backends.of(session.providerId),
    null => selection.backend,
  };

  /// This chat may only be answered by the backend it started with.
  bool get pinned =>
      session != null && (_sessionBackend?.traits.keepsChats ?? true);

  bool get backendUnavailable =>
      session != null &&
      session!.providerId.isNotEmpty &&
      _sessionBackend == null;

  bool get sessionBlocked => backendUnavailable || (pinned && !selection.ready);

  bool get canMutate => !sessionBlocked && _disclaimerAccepted;

  bool pinsOnSwitchTo(String providerId) =>
      session != null && !pinned && selection.backends.keepsChats(providerId);

  bool canMoveTo(String providerId) =>
      !pinned ||
      _sessionBackend != null &&
          _sessionBackend == selection.backends.of(providerId);

  /// Why a [pinned] chat cannot go on, or null.
  String? get pinnedNotice {
    if (!pinned || selection.ready) return null;
    if (selection.modelMissing) {
      if (_sessionBackend?.modelMissingMessage case final message?) {
        return message;
      }
    }
    return _sessionBackend?.notReadyMessage ??
        translations.assistant.localUnavailable;
  }

  // The selection can fall back to another backend while the chat is open.
  bool get _matchesSession =>
      session == null ||
      (_sessionBackend != null && _sessionBackend == selection.backend);
  AssistantPermissionMode get permissionMode =>
      _sessionPermission ??
      AssistantPermissionMode.fromId(MoodiaryKVs.assistantPermissionMode.get());

  void _cancelBackground() {
    _backgroundRevision++;
    _title.cancel();
    _compaction.cancel();
  }

  bool _superseded(int revision, ChatSession session) =>
      _disposed ||
      revision != _backgroundRevision ||
      this.session?.id != session.id;

  Future<bool> _gateTool(
    String callId,
    String name,
    String argsJson,
    AssistantTraits traits,
    AssistantPermissionMode mode,
  ) async {
    final spec = AssistantToolRegistry.byId(name);
    if (spec == null) return true;
    final args = decodeJsonMap(argsJson) ?? const <String, dynamic>{};
    final tier = assistantToolTier(spec.tool, args);
    final confirmMemory =
        traits.confirmsMemory &&
        spec.tool == AssistantTool.rememberFact &&
        mode != .full;
    if (!confirmMemory && !assistantToolNeedsConfirmation(mode, tier)) {
      return true;
    }
    if (_disposed) return false;
    final request = ToolApprovalRequest(
      callId: callId,
      tool: spec.tool,
      args: args,
      tier: tier,
    );

    final verdict = _approvalGate.request(callId);
    _approval = request;
    notifyListeners();
    final approved = await verdict;
    if (!_disposed && identical(approval, request)) {
      _approval = null;
      notifyListeners();
    }
    return approved;
  }

  void resolveApproval(bool approved) {
    final id = approval?.callId;
    if (id != null) _approvalGate.resolve(id, approved);
  }

  @override
  void dispose() {
    _disposed = true;
    _cancelBackground();
    _generation++;
    _approvalGate.declineAll();
    unawaited(_streamSub?.cancel());
    selection.dispose();
    chat.dispose();
    super.dispose();
  }

  Future<void> updateBackends(AssistantBackends next) async {
    if (_disposed || identical(selection.backends.local, next.local)) return;
    selection.backends = next;
    if (!sending) await refreshReady();
  }

  void _warmUp() {
    if (!selection.ready || !_matchesSession || sessionBlocked) return;
    final provider = selection.provider;
    final modelId = selection.modelId;
    if (provider == null || modelId.isEmpty) return;
    selection.backend?.warmUp(provider, modelId);
  }

  Future<void> refreshReady() async {
    if (_disposed) return;
    final previous = (
      selection.provider?.id,
      selection.modelId,
      selection.ready,
    );
    await selection.refresh(session);
    if (_disposed) return;
    if (previous !=
        (selection.provider?.id, selection.modelId, selection.ready)) {
      _cancelBackground();
    }
    if (!selection.canSendImage) _pendingImageName = null;
    _warmUp();
    notifyListeners();
  }

  Future<ModelSwitchImpact> switchImpact(GlobalModelChoice choice) =>
      selection.impact(
        choice,
        history: chat.items,
        pending: pendingImageName != null,
        inputTokens: contextWindowUsage().used,
      );
  Future<bool> applyModel(GlobalModelChoice choice) async {
    if (_disposed || sending || _switching) return false;
    _switching = true;
    _cancelBackground();
    try {
      return await _applyModel(choice);
    } finally {
      _switching = false;
    }
  }

  Future<bool> _applyModel(GlobalModelChoice choice) async {
    if (!canMoveTo(choice.providerId)) return false;
    final level = choice.level;
    final session = this.session;
    if (session != null) {
      final updated = session.copyWith(
        providerId: choice.providerId,
        model: choice.modelId,
        reasoningEffort: level ?? reasoningFollowValue,
      );
      await chats.upsertSession(updated);
      if (_disposed || this.session?.id != session.id) return false;
      _session = updated;
    }

    selection.remember(choice);
    await refreshReady();
    if (!_disposed) unawaited(_maybeCompact());
    return true;
  }

  Future<CompactionResult?> compact() async {
    final session = this.session;
    if (sending || session == null || !_disclaimerAccepted) return null;
    final pending = _compaction.hasPending(
      session: session,
      orderedMessages: _compactionMessages(),
      lastInputTokens: contextWindowUsage().used,
      contextLimit: selection.contextLimit,
    );

    if (!pending) return .nothing;
    return await _maybeCompact(force: true) == null ? .failed : .compacted;
  }

  Future<void> rename(String id, String title) async {
    final latest = await chats.getSession(id);
    if (_disposed || latest == null) return;
    final updated = latest.copyWith(title: title);
    if (session?.id == id) {
      _session = updated;
      notifyListeners();
    }
    await chats.upsertSession(updated);
  }

  Future<SessionLoadResult> loadSessionById(String id) async {
    final generation = ++_generation;
    final stored = await chats.getSession(id);
    if (_disposed || generation != _generation) return .superseded;
    if (stored == null) {
      unawaited(refreshReady());
      return .missing;
    }
    return _loadSession(stored, generation);
  }

  Future<SessionLoadResult> loadSession(ChatSession session) =>
      _loadSession(session, ++_generation);

  Future<SessionLoadResult> _loadSession(
    ChatSession session,
    int generation,
  ) async {
    _cancelBackground();
    _control = null;
    _approvalGate.declineAll();
    _approval = null;
    _queuedText = null;
    unawaited(_streamSub?.cancel());
    _streamSub = null;
    _reply = null;
    _staleReplyIds = [];
    _session = session;
    _pendingFiles = const [];
    _pendingImageName = null;
    _sending = false;
    notifyListeners();
    await Future.wait([chat.loadSession(session.id), refreshReady()]);
    if (_disposed || generation != _generation) return .superseded;
    _syncCompactionNotice();
    _syncModelSwitchNotices();
    notifyListeners();
    return .loaded;
  }

  Future<ChatSession?> _ensureSession(String firstUserText, int gen) async {
    final existing = this.session;
    if (existing != null) return existing;
    final provider = selection.provider;
    if (provider == null) return null;
    final session = ChatSession.create(
      providerId: provider.id,
      model: selection.modelId,
      reasoningEffort: selection.reasoningLevel ?? reasoningFollowValue,
    );
    await chats.upsertSession(session);
    if (_disposed || gen != _generation) return null;
    chat.sessionId = session.id;
    _session = session;
    notifyListeners();
    if (selection.backend?.traits.titlesAfterReply == false) {
      unawaited(_generateTitle(session, firstUserText));
    }
    return session;
  }

  Future<void> _generateTitle(
    ChatSession session,
    String firstUserText, {
    AssistantChatContext? chat,
  }) async {
    final revision = _backgroundRevision;
    final AssistantModelSelection(:provider, :backend, :modelId) = selection;
    if (provider == null || backend == null || !_matchesSession) return;
    if (!await backend.ready(provider, modelId)) return;
    if (_superseded(revision, session)) return;

    final updated = await _title.maybeTitle(
      session: session,
      firstUserText: firstUserText,
      backend: backend,
      provider: provider,
      model: modelId,
      chat: chat,
    );
    final current = this.session;
    if (updated == null || _superseded(revision, session)) return;
    if (current!.title != session.title) return;
    final merged = current.copyWith(title: updated.title);
    await chats.upsertSession(merged);
    if (_superseded(revision, session)) return;
    _session = merged;
    notifyListeners();
  }

  bool submit(String text) {
    if (_disposed || _switching || !_matchesSession || sessionBlocked) {
      return false;
    }
    text = text.trim();
    final files = _pendingFiles;
    final imageName = pendingImageName;
    if (approval != null && text.isNotEmpty) {
      _queuedText = [?_queuedText, text].join('\n');

      resolveApproval(false);
      return true;
    }
    if ((text.isEmpty && files.isEmpty && imageName == null) ||
        sending ||
        selection.provider == null ||
        !_disclaimerAccepted) {
      return false;
    }
    final imageLabel = translations.assistant.imageMessageLabel;
    final gen = ++_generation;
    _staleReplyIds = [];

    final base = DateTime.timestamp();
    final cited = citedDiaryId;
    final encoded = encodeAttachedFiles(files, text);
    final userMsg = AssistantTurn.user(
      cited == null ? encoded : citeDiary(encoded, cited),
      imageName: imageName ?? '',
      createdAt: base,
    );
    chat.add(userMsg);

    _sending = true;
    _pendingFiles = const [];
    _pendingImageName = null;
    _citedDiaryId = null;
    notifyListeners();

    final seedText = text.isNotEmpty
        ? text
        : files.isNotEmpty
        ? files.first.name
        : imageLabel;
    unawaited(
      _generate(
        gen: gen,
        sessionSeedText: seedText,
        userMessage: userMsg,
        placeholderAt: base.add(const Duration(milliseconds: 1)),
      ),
    );
    return true;
  }

  bool _committedWrite(AssistantToolCall call) {
    if (!call.done) return false;
    final spec = AssistantToolRegistry.byId(call.name);
    final data = toolCallData(call);
    if (spec == null || assistantToolTier(spec.tool, data.input) == .read) {
      return false;
    }
    final results = data.output?['results'];
    return results is List &&
        results.any((row) => row is Map && row['ok'] == true);
  }

  Future<void> regenerate() async {
    if (_disposed ||
        _switching ||
        sending ||
        !_matchesSession ||
        sessionBlocked ||
        !_disclaimerAccepted) {
      return;
    }
    final gen = ++_generation;
    unawaited(_streamSub?.cancel());
    _streamSub = null;
    _reply = null;

    final items = chat.items;
    var lastUserIdx = -1;
    for (var i = items.length - 1; i >= 0; i--) {
      final m = items[i];
      if (m is AssistantTurn && m.fromUser) {
        lastUserIdx = i;
        break;
      }
    }
    if (lastUserIdx == -1) return;
    final userMsg = items[lastUserIdx] as AssistantTurn;

    final trailing = items.sublist(lastUserIdx + 1).toList();
    bool wrote(Iterable<AssistantChatItem> items) => items
        .whereType<AssistantTurn>()
        .expand((m) => m.toolCalls)
        .any(_committedWrite);
    final answerOnly =
        _sessionBackend?.traits.keepsToolResults == true &&
        wrote(
          items.reversed.takeWhile(
            (m) =>
                m is! AssistantTurn ||
                !m.fromUser ||
                m.text == continueTurnMarker,
          ),
        );
    if (answerOnly && (userMsg.text != continueTurnMarker || wrote(trailing))) {
      return _continueTurn(answerOnly: true);
    }
    _sending = true;
    notifyListeners();
    chat.batch(() {
      for (final m in trailing) {
        chat.remove(m);
        if (m is AssistantTurn) _staleReplyIds.add(m.id);
      }
    });
    _syncModelSwitchNotices();
    if (_disposed || gen != _generation) return;

    final (:files, :text, diaryId: _) = unpackUserTurn(userMsg.text);
    await _generate(
      gen: gen,
      sessionSeedText: text.isNotEmpty
          ? text
          : files.isNotEmpty
          ? files.first.name
          : '',
      answerOnly: answerOnly,
      userMessage: userMsg,
      placeholderAt: .timestamp(),
    );
  }

  Future<void> continueTurn() => _continueTurn(answerOnly: false);

  Future<void> _continueTurn({required bool answerOnly}) async {
    if (_disposed ||
        _switching ||
        sending ||
        !_matchesSession ||
        sessionBlocked ||
        !_disclaimerAccepted ||
        session == null) {
      return;
    }
    final gen = ++_generation;
    _staleReplyIds = [];
    final base = DateTime.timestamp();
    final userMsg = AssistantTurn.user(continueTurnMarker, createdAt: base);
    chat.add(userMsg);
    _sending = true;
    notifyListeners();
    await _generate(
      gen: gen,
      sessionSeedText: '',
      answerOnly: answerOnly,
      userMessage: userMsg,
      placeholderAt: base.add(const Duration(milliseconds: 1)),
    );
  }

  void _finishReply({required bool measuredInput}) {
    final stopped = _control?.stopped == true;
    _control = null;
    _streamSub = null;
    _finalizeStreaming(persist: true);
    _sending = false;
    notifyListeners();
    if (stopped) {
      unawaited(refreshReady());
    } else if (measuredInput) {
      unawaited(_maybeCompact());
    }
    final queued = _queuedText;
    _queuedText = null;
    if (queued != null && !_disposed) submit(queued);
  }

  Future<void> _generate({
    required int gen,
    required String sessionSeedText,
    required AssistantTurn userMessage,
    required DateTime placeholderAt,
    bool answerOnly = false,
  }) async {
    onTurnStarted?.call();
    final l10n = translations;
    final AssistantModelSelection(
      :provider,
      :backend,
      :modelId,
      :reasoningLevel,
    ) = selection;
    final mode = permissionMode;
    final tools = !answerOnly && selection.canUseTools;
    final memory = MoodiaryKVs.assistantMemoryEnabled.get() ?? true;
    final factCount = tools && memory ? await memories.count() : null;
    if (_disposed || gen != _generation) return;
    var measuredInput = false;
    final placeholder = AssistantTurn.assistant(
      '',
      streaming: true,
      createdAt: placeholderAt,
      model: modelId,
      providerId: provider?.id ?? '',
    );
    chat.beginStreaming(placeholder);
    final reply = StreamingReply(placeholder, chat.updateStreaming);
    _reply = reply;
    _syncModelSwitchNotices();

    final (:summary, :history) = _history();

    final ready =
        provider != null &&
        backend != null &&
        _matchesSession &&
        await backend.ready(provider, modelId);
    if (_disposed || gen != _generation) return;
    if (!ready || selection.provider?.id != provider.id) {
      reply.appendDelta(l10n.assistant.needProvider);
      _finalizeStreaming(persist: false);
      await refreshReady();
      if (!_disposed && gen == _generation) {
        _sending = false;
        notifyListeners();
      }
      return;
    }

    final session = await _ensureSession(sessionSeedText, gen);
    if (_disposed || gen != _generation) return;
    if (session != null) {
      await chat.persist(userMessage);
      if (_disposed || gen != _generation) return;
    }

    final notes = MoodiaryKVs.assistantUserNotes.get() ?? '';
    final traits = backend.traits;
    final control = _control = AssistantTurnControl();
    try {
      _streamSub = backend
          .reply(
            AssistantTurnRequest(
              provider: provider,
              model: modelId,
              level: reasoningLevel,
              summary: summary,
              history: history,
              continuing: userMessage.text == continueTurnMarker,
              tools: tools,
              memory: memory,
              factCount: factCount,
              semanticSearch: semanticEnabled?.call() ?? false,
              notes: notes,
              mode: mode,
              toolGate: (id, name, args) async =>
                  gen == _generation &&
                  sending &&
                  !_disposed &&
                  await _gateTool(id, name, args, traits, mode),
              control: control,
            ),
          )
          .listen(
            (event) {
              if (gen != _generation) return;
              reply.add(event);
              if (reply.turn.inputTokens > 0) measuredInput = true;
            },
            cancelOnError: true,
            onError: (Object e) {
              if (gen != _generation) return;
              if (e is AssistantNotConfiguredException) {
                reply.appendDelta(backend.notReadyMessage);
                refreshReady();
              } else {
                reply.appendDelta(
                  l10n.assistant.streamError(error: _errorText(l10n, e)),
                );
              }
              _finishReply(measuredInput: measuredInput);
            },
            onDone: () {
              if (gen != _generation) return;
              _finishReply(measuredInput: measuredInput);
              if (traits.titlesAfterReply &&
                  !control.stopped &&
                  session != null &&
                  session.title.isEmpty &&
                  sessionSeedText.isNotEmpty) {
                final settled = _history();
                unawaited(
                  _generateTitle(
                    session,
                    sessionSeedText,
                    chat: AssistantChatContext(
                      summary: settled.summary,
                      history: settled.history,
                      level: reasoningLevel,
                      tools: tools,
                      memory: memory,
                      notes: notes,
                      mode: mode,
                    ),
                  ),
                );
              }
            },
          );
    } catch (e) {
      reply.appendDelta(l10n.assistant.requestFailed(error: '$e'));
      _finalizeStreaming(persist: false);
      if (!_disposed) {
        _sending = false;
        notifyListeners();
      }
    }
  }

  ({String summary, List<AssistantHistoryTurn> history}) _history() {
    var turns = chat.items.whereType<AssistantTurn>().toList();
    var summary = session?.compactedSummary ?? '';
    final watermark = session?.compactedUpToMessageId;
    final at = summary.isEmpty
        ? -1
        : turns.indexWhere((turn) => turn.id == watermark);
    if (at < 0) {
      summary = '';
    } else {
      turns = turns.sublist(at + 1);
    }
    return (
      summary: summary,
      history: [for (final t in turns) _historyTurn(t)],
    );
  }

  AssistantHistoryTurn _historyTurn(AssistantTurn turn) {
    if (!turn.fromUser) {
      return (
        fromUser: false,
        text: turn.text,
        citedDiaryId: null,
        imagePath: null,
        tools: [
          for (final call in turn.toolCalls)
            if (call.done)
              (
                call: call,
                summary: AssistantToolRegistry.summaryOf(call),
                diaryIds: citesDiaries(call)
                    ? toolCallData(call).diaryIds
                    : const [],
              ),
        ],
      );
    }
    final (:diaryId, :files, :text) = unpackUserTurn(turn.text);
    return (
      fromUser: true,
      text: formatUserTurnForModel(text: text, files: files),
      citedDiaryId: diaryId,
      imagePath: turn.imageName.isEmpty
          ? null
          : AppFiles.getRealPath('image', turn.imageName),
      tools: const [],
    );
  }

  String _errorText(Translations l10n, Object error) =>
      switch (assistantErrorCode(error)) {
        'max_turns' => l10n.assistant.errorMaxTurns,
        'unknown_tool' => l10n.assistant.errorUnknownTool,
        'cancelled' => l10n.assistant.errorCancelled,
        _ => '$error',
      };

  Future<ChatSession?> _maybeCompact({bool force = false}) async {
    final session = this.session;
    final anchorTokens = lastTurnInputTokens;
    if (session == null ||
        !_disclaimerAccepted ||
        (!force && anchorTokens <= 0)) {
      return null;
    }
    final revision = _backgroundRevision;
    final AssistantModelSelection(:provider, :backend, :modelId) = selection;
    if (provider == null || backend == null || !_matchesSession) return null;
    if (!await backend.ready(provider, modelId)) return null;
    if (_superseded(revision, session)) return null;

    final updated = await _compaction.maybeCompact(
      session: session,
      orderedMessages: _compactionMessages(),
      lastInputTokens: force ? contextWindowUsage().used : anchorTokens,
      contextLimit: selection.contextLimit,
      backend: backend,
      provider: provider,
      model: modelId,
      force: force,
    );
    final current = this.session;
    if (updated == null || _superseded(revision, session)) return null;
    final merged = current!.copyWith(
      compactedSummary: updated.compactedSummary,
      compactedUpToMessageId: updated.compactedUpToMessageId,
      compactedAt: updated.compactedAt,
      compactedInputTokensAtTrigger: updated.compactedInputTokensAtTrigger,
    );
    await chats.upsertSession(merged);
    if (_superseded(revision, session)) return null;
    _session = merged;
    notifyListeners();
    _syncCompactionNotice();
    return merged;
  }

  List<CompactionMessage> _compactionMessages() => [
    for (final m in chat.items)
      if (m is AssistantTurn && !m.isEmpty)
        (id: m.id, fromUser: m.fromUser, text: _compactionText(m)),
  ];

  String _compactionText(AssistantTurn turn) {
    if (!turn.fromUser) {
      return turn.text.isEmpty ? assistantImagePlaceholder : turn.text;
    }
    final (:diaryId, :files, :text) = unpackUserTurn(turn.text);
    final formatted = formatUserTurnForModel(
      text: text,
      files: files,
      citedDiaryId: diaryId,
      expandContinue: false,
    );
    return formatted.isEmpty ? assistantImagePlaceholder : formatted;
  }

  void _syncCompactionNotice() {
    chat.batch(() {
      chat.removeWhere((m) => m is AssistantCompactionNotice);
      final session = this.session;
      final watermark = session?.compactedUpToMessageId;
      if (session?.compactedSummary == null || watermark == null) return;
      final idx = chat.indexOfId(watermark);
      if (idx < 0) return;
      chat.insertAt(idx + 1, AssistantCompactionNotice(watermark));
    });
  }

  void _syncModelSwitchNotices() {
    chat.batch(() {
      chat.removeWhere((m) => m is AssistantModelSwitchNotice);
      for (final notice in modelSwitchNoticesFor(chat.items)) {
        final idx = chat.indexOfId(notice.beforeId);
        if (idx >= 0) chat.insertAt(idx, notice);
      }
    });
  }

  Future<void> restoreFullHistory() async {
    final session = this.session;
    if (sending ||
        session == null ||
        session.compactedSummary == null ||
        sessionBlocked ||
        !_disclaimerAccepted) {
      return;
    }
    final restored = session.copyWith(
      compactedSummary: null,
      compactedUpToMessageId: null,
      compactedAt: null,
      compactedInputTokensAtTrigger: null,
    );
    await chats.upsertSession(restored);
    if (_disposed || this.session?.id != session.id) return;
    _session = restored;
    notifyListeners();
    _syncCompactionNotice();
  }

  String? stop() {
    if (!sending) return null;
    final queued = _queuedText;
    _queuedText = null;

    _approvalGate.declineAll();
    if (_control case final control? when control.writing) {
      control.stop();
      return queued;
    }
    _generation++;
    unawaited(_streamSub?.cancel());
    _control = null;
    _streamSub = null;
    _finalizeStreaming(persist: true);
    _sending = false;
    notifyListeners();
    return queued;
  }

  void _finalizeStreaming({required bool persist}) {
    _approvalGate.declineAll();
    _approval = null;

    final reply = _reply;
    _reply = null;
    if (reply == null) return;
    final cur = reply.turn;
    if (cur.text.isEmpty &&
        !(cur.toolCalls.any((c) => c.done) &&
            selection.backends.of(cur.providerId)?.traits.keepsToolResults ==
                true)) {
      chat.batch(() {
        chat.remove(cur);
        chat.endStreaming();
      });
    } else {
      final settled = cur.settled.copyWith(truncated: reply.truncated);
      chat.batch(() {
        chat.replace(settled);
        chat.endStreaming();
      });
      if (persist) {
        unawaited(chat.persist(settled));
        _purgeStaleReplies();
      }
    }
    _syncModelSwitchNotices();
  }

  void _purgeStaleReplies() {
    if (_staleReplyIds.isEmpty) return;
    final ids = _staleReplyIds;
    _staleReplyIds = [];
    for (final id in ids) {
      unawaited(chat.deleteMessage(id));
    }
  }
}
