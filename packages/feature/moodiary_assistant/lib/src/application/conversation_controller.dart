import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:moodiary_assistant/src/application/chat_controller.dart';
import 'package:moodiary_assistant/src/application/chat_items.dart';
import 'package:moodiary_assistant/src/application/context_compaction_controller.dart';
import 'package:moodiary_assistant/src/application/diary_citation.dart';
import 'package:moodiary_assistant/src/application/model_selection.dart';
import 'package:moodiary_assistant/src/application/session_title_controller.dart';
import 'package:moodiary_assistant/src/application/streaming_reply.dart';
import 'package:moodiary_assistant/src/application/tool_approval.dart';
import 'package:moodiary_assistant/src/data/assistant.dart';
import 'package:moodiary_assistant/src/data/assistant_defs.dart';
import 'package:moodiary_assistant/src/data/assistant_tools.dart';
import 'package:moodiary_assistant/src/data/chat_repository.dart';
import 'package:moodiary_assistant/src/data/memory_repository.dart';
import 'package:moodiary_assistant/src/data/tool_call_data.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_semantic/moodiary_semantic.dart';
import 'package:moodiary_storage/moodiary_storage.dart';

enum SessionLoadResult { loaded, missing, superseded }

enum CompactionResult { nothing, failed, compacted }

class AssistantConversationController extends ChangeNotifier {
  AssistantConversationController({
    required this.chats,
    required this.selection,
    required this.assistantService,
    required this.memories,
    required this.index,
    this._citedDiaryId,
    required this.translations,
    this.onTurnStarted,
  }) : chat = AssistantChatController(repository: chats);
  final ChatRepository chats;
  final AssistantChatController chat;
  final AssistantModelSelection selection;
  final AssistantService assistantService;
  final MemoryRepository memories;
  final EmbedIndexService index;
  Translations translations;
  final VoidCallback? onTurnStarted;
  bool _disposed = false;
  int get generation => _generation;
  bool get _disclaimerAccepted =>
      MoodiaryKVs.assistantDisclaimerAccepted.get() ?? false;
  StreamSubscription<AssistantStreamEvent>? _streamSub;

  StreamingReply? _reply;
  List<String> _staleReplyIds = [];

  int _generation = 0;

  bool _sending = false;
  bool get sending => _sending;
  String? _pendingImageName;
  String? get pendingImageName => _pendingImageName;
  String? _citedDiaryId;
  String? get citedDiaryId => _citedDiaryId;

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

  late final _compaction = ContextCompactionController(
    assistantService,
    selection.resolver,
  );
  late final _title = SessionTitleController(
    assistantService,
    selection.resolver,
  );
  final ToolApprovalGate _approvalGate = ToolApprovalGate();

  ToolApprovalRequest? _approval;
  ToolApprovalRequest? get approval => _approval;
  AssistantPermissionMode? _sessionPermission;
  bool get hasSessionPermission => _sessionPermission != null;
  String? _queuedText;

  int _lastTurnInputTokens = 0;

  ChatSession? _session;
  ChatSession? get session => _session;
  AssistantPermissionMode get permissionMode =>
      _sessionPermission ??
      AssistantPermissionMode.fromId(MoodiaryKVs.assistantPermissionMode.get());

  Future<bool> _gateTool(String callId, String name, String argsJson) async {
    final spec = AssistantToolRegistry.byId(name);
    if (spec == null) return true;
    final args = decodeJsonMap(argsJson) ?? const <String, dynamic>{};
    final tier = assistantToolTier(spec.tool, args);
    if (!assistantToolNeedsConfirmation(permissionMode, tier)) return true;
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
    _generation++;
    _approvalGate.declineAll();
    unawaited(_streamSub?.cancel());
    selection.dispose();
    chat.dispose();
    super.dispose();
  }

  Future<void> refreshReady() async {
    if (_disposed) return;
    await selection.refresh(session);
    if (_disposed) return;
    if (!selection.canSendImage) _pendingImageName = null;
    notifyListeners();
  }

  Future<ModelSwitchImpact> switchImpact(GlobalModelChoice choice) =>
      selection.impact(
        choice,
        history: chat.items,
        pending: pendingImageName != null,
        inputTokens: _lastTurnInputTokens,
      );
  Future<bool> applyModel(GlobalModelChoice choice) async {
    if (_disposed || sending) return false;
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
    if (sending || session == null) return null;
    final pending = _compaction.hasPending(
      session: session,
      orderedMessages: _compactionMessages(),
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
    _approvalGate.declineAll();
    _approval = null;
    _queuedText = null;
    unawaited(_streamSub?.cancel());
    _streamSub = null;
    _reply = null;
    _staleReplyIds = [];
    _session = session;
    selection.reasoningLevel = storedReasoningLevel(session.reasoningEffort);
    _pendingImageName = null;
    _sending = false;
    notifyListeners();
    await Future.wait([chat.loadSession(session.id), refreshReady()]);
    if (_disposed || generation != _generation) return .superseded;
    _syncCompactionNotice();
    _syncModelSwitchNotices();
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
    unawaited(_generateTitle(session, firstUserText));
    return session;
  }

  Future<void> _generateTitle(ChatSession session, String firstUserText) async {
    final provider = selection.provider;
    if (provider == null) return;
    final key = await selection.repo.getKey(provider.id);
    if (key == null || key.isEmpty) return;
    if (_disposed || this.session?.id != session.id) return;

    final updated = await _title.maybeTitle(
      session: session,
      firstUserText: firstUserText,
      provider: provider,
      model: selection.modelId,
      apiKey: key,
    );
    final current = this.session;
    if (updated == null || _disposed || current?.id != session.id) return;
    if (current!.title != session.title) return;
    final merged = current.copyWith(title: updated.title);
    await chats.upsertSession(merged);
    if (_disposed || this.session?.id != session.id) return;
    _session = merged;
    notifyListeners();
  }

  Future<AssistantChatRequest?> _buildRequest(
    List<AssistantMessage> history, {
    required String systemPrompt,
    required String volatilePrefix,
    required bool toolsActive,
    List<String>? allowedTools,
    AssistantToolGate? toolGate,
  }) async {
    final provider = selection.provider;
    if (provider == null) return null;
    final key = await selection.repo.getKey(provider.id);
    if (key == null || key.isEmpty) return null;
    final route = selection.resolver.resolve(provider, selection.modelId);
    return AssistantChatRequest(
      type: route.protocol,
      baseUrl: route.baseUrl,
      apiKey: key,
      model: route.modelId,
      systemPrompt: systemPrompt,
      volatilePrefix: volatilePrefix,
      maxTokens: selection.maxTokens,
      history: history,
      reasoning: resolveReasoning(
        level: selection.effectiveLevel,
        model: selection.activeModel,
        maxTokens: selection.maxTokens,
      ),
      tools: toolsActive,
      allowedTools: allowedTools,
      toolGate: toolGate,
    );
  }

  bool submit(String text) {
    if (_disposed) return false;
    text = text.trim();
    final imageName = pendingImageName;
    if (approval != null && text.isNotEmpty) {
      _queuedText = [?_queuedText, text].join('\n');

      resolveApproval(false);
      return true;
    }
    if ((text.isEmpty && imageName == null) ||
        sending ||
        !_disclaimerAccepted) {
      return false;
    }
    final imageLabel = translations.assistant.imageMessageLabel;
    final gen = ++_generation;
    _staleReplyIds = [];

    final base = DateTime.timestamp();
    final cited = citedDiaryId;
    final userMsg = AssistantTurn.user(
      cited == null ? text : citeDiary(text, cited),
      imageName: imageName ?? '',
      createdAt: base,
    );
    chat.add(userMsg);

    _sending = true;
    _pendingImageName = null;
    _citedDiaryId = null;
    notifyListeners();

    unawaited(
      _generate(
        gen: gen,
        sessionSeedText: text.isEmpty ? imageLabel : text,
        userMessage: userMsg,
        placeholderAt: base.add(const Duration(milliseconds: 1)),
      ),
    );
    return true;
  }

  Future<void> regenerate() async {
    if (_disposed || sending || !_disclaimerAccepted) return;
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

    _sending = true;
    notifyListeners();
    final trailing = items.sublist(lastUserIdx + 1).toList();
    chat.batch(() {
      for (final m in trailing) {
        chat.remove(m);
        if (m is AssistantTurn) _staleReplyIds.add(m.id);
      }
    });
    _syncModelSwitchNotices();
    if (_disposed || gen != _generation) return;

    await _generate(
      gen: gen,
      sessionSeedText: splitDiaryCitation(userMsg.text).text,
      userMessage: userMsg,
      placeholderAt: .timestamp(),
    );
  }

  Future<void> continueTurn() async {
    if (_disposed || sending || !_disclaimerAccepted || session == null) return;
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
      userMessage: userMsg,
      placeholderAt: base.add(const Duration(milliseconds: 1)),
    );
  }

  void _finishReply() {
    _streamSub = null;
    _finalizeStreaming(persist: true);
    _sending = false;
    notifyListeners();
    unawaited(_maybeCompact());
    final queued = _queuedText;
    _queuedText = null;
    if (queued != null && !_disposed) submit(queued);
  }

  Future<void> _generate({
    required int gen,
    required String sessionSeedText,
    required AssistantTurn userMessage,
    required DateTime placeholderAt,
  }) async {
    onTurnStarted?.call();
    final l10n = translations;
    final toolsActive = selection.canUseTools;
    final memoryEnabled =
        toolsActive && (MoodiaryKVs.assistantMemoryEnabled.get() ?? true);
    final allowedTools = memoryEnabled ? null : toolIdsWithoutMemory();
    final factCount = memoryEnabled ? await memories.count() : null;
    if (_disposed || gen != _generation) return;
    final systemPrompt = buildStableSystemPrompt(
      toolsEnabled: toolsActive,
      memoryEnabled: memoryEnabled,
      userNotes: MoodiaryKVs.assistantUserNotes.get() ?? '',
      confirmsWrites: toolsActive && permissionMode.confirmsWrites,
    );
    final volatilePrefix = buildTurnContext(
      nowLocal: .now(),
      factCount: factCount,
      semanticSearch: index.enabled,
    );

    _lastTurnInputTokens = 0;
    final placeholder = AssistantTurn.assistant(
      '',
      streaming: true,
      createdAt: placeholderAt,
      model: selection.modelId,
      providerId: selection.provider?.id ?? '',
    );
    chat.beginStreaming(placeholder);
    final reply = StreamingReply(placeholder, chat.updateStreaming);
    _reply = reply;
    _syncModelSwitchNotices();

    final history = _buildHistory();

    final request = await _buildRequest(
      history,
      systemPrompt: systemPrompt,
      volatilePrefix: volatilePrefix,
      toolsActive: toolsActive,
      allowedTools: allowedTools,
      toolGate: (id, name, args) async =>
          gen == _generation &&
          sending &&
          !_disposed &&
          await _gateTool(id, name, args),
    );
    if (_disposed || gen != _generation) return;
    if (request == null) {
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

    final needApiKeyText = l10n.assistant.needApiKey;
    try {
      _streamSub = assistantService
          .chat(request)
          .listen(
            (event) {
              if (gen != _generation) return;
              reply.add(event);
              _lastTurnInputTokens = reply.inputTokens;
            },
            cancelOnError: true,
            onError: (Object e) {
              if (gen != _generation) return;
              if (e is AssistantNotConfiguredException) {
                reply.appendDelta(needApiKeyText);
                refreshReady();
              } else {
                reply.appendDelta(
                  l10n.assistant.streamError(error: _errorText(l10n, e)),
                );
              }
              _finishReply();
            },
            onDone: () {
              if (gen != _generation) return;
              _finishReply();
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

  List<AssistantMessage> _buildHistory() {
    final allowImages = selection.historyAllowsImages;

    final raw =
        <
          ({String id, AssistantRole role, String content, String? imagePath})
        >[];
    for (final m in chat.items) {
      if (m is! AssistantTurn) continue;
      final hasImage = m.imageName.isNotEmpty;
      var content = !m.fromUser
          ? _withToolRecord(m)
          : m.text == continueTurnMarker
          ? continueTurnForModel
          : diaryCitationForModel(m.text);
      if (hasImage && !allowImages) {
        content = content.isEmpty
            ? assistantImagePlaceholder
            : '$assistantImagePlaceholder\n\n$content';
      }
      if (content.isEmpty && !(hasImage && allowImages)) continue;
      raw.add((
        id: m.id,
        role: m.fromUser ? AssistantRole.user : AssistantRole.assistant,
        content: content,
        imagePath: hasImage && allowImages
            ? AppFiles.getRealPath('image', m.imageName)
            : null,
      ));
    }

    final session = this.session;
    final summary = session?.compactedSummary;
    final watermark = session?.compactedUpToMessageId;
    var start = 0;
    if (summary != null && summary.isNotEmpty && watermark != null) {
      final at = raw.indexWhere((e) => e.id == watermark);
      if (at >= 0) start = at + 1;
    }
    final kept = raw.sublist(start);

    final result = <AssistantMessage>[];
    if (start > 0 && summary != null && summary.isNotEmpty) {
      result
        ..add(.user('[Summary of earlier conversation]\n$summary'))
        ..add(const .assistant('Understood — I have the earlier context.'));
    }

    for (final e in kept) {
      if (e.imagePath == null &&
          result.isNotEmpty &&
          result.last.role == e.role &&
          result.last.imagePath == null) {
        result.last = AssistantMessage(
          e.role,
          '${result.last.content}\n\n${e.content}',
        );
      } else {
        result.add(AssistantMessage(e.role, e.content, imagePath: e.imagePath));
      }
    }
    return result;
  }

  String _errorText(Translations l10n, Object error) =>
      switch (assistantErrorCode(error)) {
        'max_turns' => l10n.assistant.errorMaxTurns,
        'unknown_tool' => l10n.assistant.errorUnknownTool,
        'cancelled' => l10n.assistant.errorCancelled,
        _ => '$error',
      };

  String _withToolRecord(AssistantTurn turn) {
    if (!selection.canUseTools) return turn.text;
    final record = AssistantToolRegistry.recordOf(turn.toolCalls);
    if (record.isEmpty) return turn.text;
    return turn.text.isEmpty ? record : '$record\n\n${turn.text}';
  }

  Future<ChatSession?> _maybeCompact({bool force = false}) async {
    final session = this.session;
    if (session == null || (!force && _lastTurnInputTokens <= 0)) return null;
    final provider = selection.provider;
    if (provider == null) return null;
    final key = await selection.repo.getKey(provider.id);
    if (key == null || key.isEmpty) return null;
    if (_disposed || this.session?.id != session.id) return null;

    final updated = await _compaction.maybeCompact(
      session: session,
      orderedMessages: _compactionMessages(),
      lastInputTokens: _lastTurnInputTokens,
      contextLimit: selection.contextLimit,
      provider: provider,
      model: selection.modelId,
      apiKey: key,
      force: force,
    );
    final current = this.session;
    if (updated == null || _disposed || current?.id != session.id) return null;
    final merged = current!.copyWith(
      compactedSummary: updated.compactedSummary,
      compactedUpToMessageId: updated.compactedUpToMessageId,
      compactedAt: updated.compactedAt,
      compactedInputTokensAtTrigger: updated.compactedInputTokensAtTrigger,
    );
    await chats.upsertSession(merged);
    if (_disposed || this.session?.id != session.id) return null;
    _session = merged;
    notifyListeners();
    _syncCompactionNotice();
    return merged;
  }

  List<CompactionMessage> _compactionMessages() => [
    for (final m in chat.items)
      if (m is AssistantTurn && !m.isEmpty)
        (
          id: m.id,
          fromUser: m.fromUser,
          text: m.text.isEmpty ? assistantImagePlaceholder : m.text,
        ),
  ];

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
    if (session == null || session.compactedSummary == null) return;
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
    _generation++;
    unawaited(_streamSub?.cancel());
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
    if (cur.text.isEmpty) {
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
