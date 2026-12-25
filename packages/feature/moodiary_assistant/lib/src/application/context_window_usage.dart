import 'dart:math' as math;

import 'package:moodiary_agent/moodiary_agent.dart';
import 'package:moodiary_assistant/src/application/attached_file.dart';
import 'package:moodiary_assistant/src/application/chat_items.dart';
import 'package:moodiary_assistant/src/data/assistant_defs.dart';
import 'package:moodiary_assistant/src/data/assistant_tools.dart';
import 'package:moodiary_models/moodiary_models.dart';

const int kLocalToolsSystemTokens = 1350;
const int kLocalNoMemoryToolsSystemTokens = 1150;
const int kCloudToolsSystemTokens = 2100;
const int kCloudNoMemoryToolsSystemTokens = 1750;
const int kToolsOffSystemTokens = 250;
const int kEstimatedImageTokens = 280;
const int kCompactedSummaryWrapperTokens = 16;
const int kTurnFramingTokens = 4;

typedef ContextWindowUsage = ({
  int systemAndTools,
  int conversation,
  int limit,
});

extension ContextWindowUsageMetrics on ContextWindowUsage {
  int get used => systemAndTools + conversation;
  int get available => math.max(0, limit - used);
  double get ratio => limit > 0 ? (used / limit).clamp(0.0, 1.0) : 0.0;
  int get percent => (ratio * 100).round();
}

/// ~1 token per 1.6 non-ASCII runes + ~1 token per 4 ASCII bytes.
int estimateTokens(String text) {
  if (text.isEmpty) return 0;
  var asciiBytes = 0;
  var nonAsciiRunes = 0;
  for (final rune in text.runes) {
    if (rune <= 0x7F) {
      asciiBytes++;
    } else {
      nonAsciiRunes++;
    }
  }
  return math.max(1, (asciiBytes / 4.0 + nonAsciiRunes / 1.6).ceil());
}

int estimateSystemAndToolsTokens({
  required bool isOffline,
  required bool toolsEnabled,
  required bool memoryEnabled,
  required String notes,
}) {
  final trimmed = notes.trim();
  final notesTokens = trimmed.isEmpty ? 0 : estimateTokens(trimmed);
  final base = !toolsEnabled
      ? kToolsOffSystemTokens
      : isOffline
      ? (memoryEnabled
            ? kLocalToolsSystemTokens
            : kLocalNoMemoryToolsSystemTokens)
      : (memoryEnabled
            ? kCloudToolsSystemTokens
            : kCloudNoMemoryToolsSystemTokens);
  return base + notesTokens;
}

int estimateDraftTokens({
  required String draftText,
  List<AttachedTextFile> pendingFiles = const [],
  String? citedDiaryId,
  String? pendingImageName,
  bool canSendImage = false,
}) {
  final hasCitation = citedDiaryId != null && citedDiaryId.isNotEmpty;
  final hasImage = pendingImageName != null && pendingImageName.isNotEmpty;
  if (draftText.isEmpty && !hasCitation && !hasImage && pendingFiles.isEmpty) {
    return 0;
  }
  var tokens = estimateTokens(
    formatUserTurnForModel(
      text: draftText,
      files: pendingFiles,
      citedDiaryId: citedDiaryId,
      expandContinue: false,
    ),
  );
  if (hasImage) {
    tokens += canSendImage
        ? kEstimatedImageTokens
        : estimateTokens(assistantImagePlaceholder);
  }
  return tokens;
}

int estimateTurnTokens(
  AssistantTurn turn, {
  required bool toolsEnabled,
  required bool canSendImage,
}) {
  if (turn.isEmpty) return 0;
  var tokens = 0;
  if (turn.fromUser) {
    final (:diaryId, :files, :text) = unpackUserTurn(turn.text);
    tokens += estimateTokens(
      formatUserTurnForModel(text: text, files: files, citedDiaryId: diaryId),
    );
    if (turn.imageName.isNotEmpty) {
      tokens += canSendImage
          ? kEstimatedImageTokens
          : estimateTokens(assistantImagePlaceholder);
    }
  } else {
    tokens += estimateTokens(turn.text);
    if (toolsEnabled) {
      final record = AssistantToolRegistry.recordOf(turn.toolCalls);
      if (record.isNotEmpty) tokens += estimateTokens(record);
    }
  }
  return tokens > 0 ? tokens + kTurnFramingTokens : 0;
}

({String summary, List<AssistantTurn> activeTurns, int anchorIdx})
_resolveActiveAnchor(Iterable<AssistantChatItem> items, ChatSession? session) {
  final allTurns = items.whereType<AssistantTurn>().toList();
  var summary = session?.compactedSummary ?? '';
  final watermark = session?.compactedUpToMessageId;
  final watermarkIdx = summary.isEmpty || watermark == null
      ? -1
      : allTurns.indexWhere((t) => t.id == watermark);
  final List<AssistantTurn> activeTurns;
  if (watermarkIdx < 0) {
    summary = '';
    activeTurns = allTurns;
  } else {
    activeTurns = allTurns.sublist(watermarkIdx + 1);
  }

  final compactedAt = summary.isNotEmpty ? session?.compactedAt : null;
  var anchorIdx = -1;
  for (var i = activeTurns.length - 1; i >= 0; i--) {
    final t = activeTurns[i];
    if (t.inputTokens > 0) {
      if (compactedAt == null || t.createdAt.isAfter(compactedAt)) {
        anchorIdx = i;
      }
      break;
    }
  }
  return (summary: summary, activeTurns: activeTurns, anchorIdx: anchorIdx);
}

int anchoredInputTokensOf(
  Iterable<AssistantChatItem> items,
  ChatSession? session,
) {
  final (:activeTurns, :anchorIdx, summary: _) = _resolveActiveAnchor(
    items,
    session,
  );
  return anchorIdx < 0 ? 0 : activeTurns[anchorIdx].inputTokens;
}

ContextWindowUsage computeContextWindowUsage({
  required int contextLimit,
  required bool isOffline,
  required bool toolsEnabled,
  required bool memoryEnabled,
  required bool canSendImage,
  required String notes,
  required Iterable<AssistantChatItem> items,
  ChatSession? session,
  String draftText = '',
  List<AttachedTextFile> pendingFiles = const [],
  String? citedDiaryId,
  String? pendingImageName,
}) {
  final limit = contextLimit > 0 ? contextLimit : assistantDefaultContextBudget;
  final estimatedSys = estimateSystemAndToolsTokens(
    isOffline: isOffline,
    toolsEnabled: toolsEnabled,
    memoryEnabled: memoryEnabled,
    notes: notes,
  );
  final draftDeltaTokens = estimateDraftTokens(
    draftText: draftText,
    pendingFiles: pendingFiles,
    citedDiaryId: citedDiaryId,
    pendingImageName: pendingImageName,
    canSendImage: canSendImage,
  );

  final (:summary, :activeTurns, :anchorIdx) = _resolveActiveAnchor(
    items,
    session,
  );

  final int systemAndTools;
  final int conversation;
  if (anchorIdx >= 0) {
    final anchorTurn = activeTurns[anchorIdx];
    final latestAssistantOutputTokens = anchorTurn.fromUser
        ? 0
        : estimateTokens(anchorTurn.text);
    var postAnchorTokens = 0;
    for (var i = anchorIdx + 1; i < activeTurns.length; i++) {
      postAnchorTokens += estimateTurnTokens(
        activeTurns[i],
        toolsEnabled: toolsEnabled,
        canSendImage: canSendImage,
      );
    }
    final total =
        anchorTurn.inputTokens +
        latestAssistantOutputTokens +
        postAnchorTokens +
        draftDeltaTokens;
    systemAndTools = math.min(total, estimatedSys);
    conversation = math.max(0, total - systemAndTools);
  } else {
    systemAndTools = estimatedSys;
    var conv = draftDeltaTokens;
    if (summary.isNotEmpty) {
      conv += estimateTokens(summary) + kCompactedSummaryWrapperTokens;
    }
    for (final turn in activeTurns) {
      conv += estimateTurnTokens(
        turn,
        toolsEnabled: toolsEnabled,
        canSendImage: canSendImage,
      );
    }
    conversation = conv;
  }

  return (
    systemAndTools: systemAndTools,
    conversation: conversation,
    limit: limit,
  );
}

String formatContextTokens(int tokens, {int? limit}) {
  final clamped = math.max(0, tokens);
  final basis = limit != null && limit > 0 ? limit : clamped;
  final binary = basis >= 1024 && basis % 1024 == 0 && basis % 1000 != 0;
  final k = binary ? 1024 : 1000;
  final m = binary ? 1048576 : 1000000;
  if (clamped < k) return '$clamped';
  if (clamped >= (binary ? 1048525 : 999950)) {
    return '${_trimZero((clamped / m).toStringAsFixed(1))}M';
  }
  return '${_trimZero((clamped / k).toStringAsFixed(1))}K';
}

String? formatOptionalContextTokens(int? tokens) =>
    tokens != null && tokens > 0 ? formatContextTokens(tokens) : null;

String _trimZero(String formatted) => formatted.endsWith('.0')
    ? formatted.substring(0, formatted.length - 2)
    : formatted;
