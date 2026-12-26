import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/rendering.dart' show SelectedContent;
import 'package:flutter/services.dart';
import 'package:moodiary_agent/moodiary_agent.dart';
import 'package:moodiary_assistant/src/application/attached_file.dart';
import 'package:moodiary_assistant/src/application/chat_items.dart';
import 'package:moodiary_assistant/src/application/context_window_usage.dart';
import 'package:moodiary_assistant/src/application/conversation_controller.dart';
import 'package:moodiary_assistant/src/application/diary_citation.dart';
import 'package:moodiary_assistant/src/data/assistant_defs.dart';
import 'package:moodiary_assistant/src/data/assistant_tools.dart';
import 'package:moodiary_assistant/src/data/tool_call_data.dart';
import 'package:moodiary_assistant/src/presentation/chat/assistant_markdown.dart';
import 'package:moodiary_assistant/src/presentation/chat/assistant_notice.dart';
import 'package:moodiary_assistant/src/presentation/chat/chat_list.dart';
import 'package:moodiary_assistant/src/presentation/chat/diary_citations.dart';
import 'package:moodiary_assistant/src/presentation/widget/assistant_tool_ui.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_utils/moodiary_utils.dart';
import 'package:mui/mui.dart';

const double composerPadding = 8;
const double _kTurnGap = 20;

class _SelectableReply extends StatefulWidget {
  const _SelectableReply(this.text, this.images);

  final String text;
  final bool images;

  @override
  State<_SelectableReply> createState() => _SelectableReplyState();
}

class _SelectableReplyState extends State<_SelectableReply> {
  final _delegate = _MarkdownSelectionDelegate();

  @override
  void dispose() {
    _delegate.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MSelectionArea(
    child: SelectionContainer(
      delegate: _delegate,
      child: AssistantMarkdown(
        widget.text,
        images: widget.images,
        style: context.theme.typography.bodyMedium.text,
      ),
    ),
  );
}

class _MarkdownSelectionDelegate extends StaticSelectionContainerDelegate {
  @override
  SelectedContent? getSelectedContent() {
    final result = StringBuffer();
    double? previousBottom;
    var endsWithNewline = false;
    for (final selectable in selectables) {
      final text = selectable.getSelectedContent()?.plainText;
      if (text == null || text.isEmpty) continue;
      final rects = selectable.value.selectionRects;
      if (rects.isNotEmpty) {
        final transform = getTransformFrom(selectable);
        final top = MatrixUtils.transformRect(transform, rects.first).top;
        if (previousBottom != null &&
            top >= previousBottom &&
            !endsWithNewline &&
            !text.startsWith('\n')) {
          result.writeln();
        }
        previousBottom = MatrixUtils.transformRect(
          transform,
          rects.last,
        ).bottom;
      }
      result.write(text);
      endsWithNewline = text.endsWith('\n');
    }
    return result.isEmpty
        ? null
        : SelectedContent(plainText: result.toString());
  }
}

class ConversationMessages extends StatefulWidget {
  const ConversationMessages({
    super.key,
    required this.conversation,
    required this.listKey,
    required this.scroll,
    required this.onPointerDown,
    this.composerHeight = 0,
  });
  final AssistantConversationController conversation;
  final GlobalKey<AssistantChatListState> listKey;
  final ScrollController scroll;
  final VoidCallback onPointerDown;
  final double composerHeight;
  @override
  State<ConversationMessages> createState() => _ConversationMessagesState();
}

class _ConversationMessagesState extends State<ConversationMessages> {
  AssistantConversationController get _conversation => widget.conversation;
  bool _hasUserTurn = false;

  String _lastItemId = '';

  final Map<String, ({AssistantTurn turn, Widget widget})> _turnWidgets = {};

  void _syncDerivedFromItems() {
    final items = _conversation.chat.items;
    _hasUserTurn = items.any((m) => m is AssistantTurn && m.fromUser);
    _lastItemId = items.isEmpty ? '' : items.last.id;
    if (_turnWidgets.isEmpty) return;
    final live = {for (final m in items) m.id};
    _turnWidgets.removeWhere((id, _) => !live.contains(id));
  }

  @override
  void initState() {
    super.initState();
    _syncDerivedFromItems();
    _conversation.chat.addListener(_syncDerivedFromItems);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _turnWidgets.clear();
  }

  @override
  void dispose() {
    _conversation.chat.removeListener(_syncDerivedFromItems);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_conversation.session == null && _conversation.chat.items.isEmpty) {
      return _EmptyConversation(bottomInset: widget.composerHeight);
    }
    return AssistantChatList(
      key: widget.listKey,
      controller: _conversation.chat,
      scrollController: widget.scroll,
      itemBuilder: _buildItem,
      scrollToBottomBuilder: _buildScrollToBottom,
      onPointerDown: widget.onPointerDown,
      itemGap: _kTurnGap,
      bottomPadding: widget.composerHeight + 8,
    );
  }

  Widget _buildItem(BuildContext context, AssistantChatItem item, int index) {
    return switch (item) {
      AssistantTurn() => _buildTurn(item),
      AssistantCompactionNotice() => _CompactionNoticeChip(
        summary: _conversation.session?.compactedSummary ?? '',
        onRestore: _conversation.canMutate
            ? _conversation.restoreFullHistory
            : null,
      ),
      AssistantModelSwitchNotice(:final model, :final providerId) =>
        _ModelSwitchChip(
          model: switch (_conversation.selection.providers[providerId]) {
            final p? =>
              '${p.name} · ${_conversation.selection.modelName(p, model)}',
            null => model,
          },
        ),
    };
  }

  Widget _buildTurn(AssistantTurn turn) {
    final isLast = _lastItemId == turn.id;
    if (!isLast && !turn.streaming) {
      final cached = _turnWidgets[turn.id];
      if (cached != null && identical(cached.turn, turn)) return cached.widget;
      final built = _composeTurn(turn, live: false, last: false);
      _turnWidgets[turn.id] = (turn: turn, widget: built);
      return built;
    }
    return _composeTurn(
      turn,
      live: !_conversation.sending && !_conversation.sessionBlocked && isLast,
      last: isLast,
    );
  }

  Widget _composeTurn(
    AssistantTurn turn, {
    required bool live,
    required bool last,
  }) {
    if (turn.fromUser) {
      final (:diaryId, :files, :text) = unpackUserTurn(turn.text);
      return _UserBubble(
        text: text == continueTurnMarker
            ? context.l10n.assistant.continueTurn
            : text,
        files: files,
        imageName: turn.imageName,
        citedDiaryId: diaryId,
        onRetry: live ? _conversation.regenerate : null,
      );
    }
    return AssistantBubble(
      images:
          _conversation.selection.backends.of(turn.providerId)?.traits.images ??
          false,
      preparing: turn.preparing,
      text: turn.text,
      reasoning: turn.reasoning,
      thinkingMillis: turn.thinkingMillis,
      thinkingActive: turn.thinkingActive,
      inputTokens: turn.inputTokens,
      outputTokens: turn.outputTokens,
      toolCalls: turn.toolCalls,
      diaryCitations: turn.diaryCitations,
      streaming: turn.streaming,
      showUsage: last,
      awaitingCallId: turn.streaming ? _conversation.approval?.callId : null,
      onRegenerate: (live && _hasUserTurn) ? _conversation.regenerate : null,
      onContinue: live && turn.truncated ? _conversation.continueTurn : null,
    );
  }

  Widget _buildScrollToBottom(
    BuildContext context,
    bool visible,
    VoidCallback onTap,
  ) {
    return Positioned(
      left: 0,
      right: 0,
      bottom: widget.composerHeight + 8,
      child: Center(
        child: AnimatedSlide(
          offset: visible ? .zero : const Offset(0, 0.6),
          duration: context.theme.motion.enter,
          curve: context.theme.motion.standard,
          child: AnimatedOpacity(
            opacity: visible ? 1 : 0,
            duration: context.theme.motion.enter,
            child: ExcludeFocus(
              excluding: !visible,
              child: IgnorePointer(
                ignoring: !visible,
                child: _ScrollToBottomButton(onTap: onTap),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ModelSwitchChip extends StatelessWidget {
  final String model;

  const _ModelSwitchChip({required this.model});

  @override
  Widget build(BuildContext context) {
    return AssistantNotice(
      icon: LucideIcons.cpu,
      kind: context.l10n.assistant.modelSwitched(model: model),
    );
  }
}

class _CompactionNoticeChip extends StatelessWidget {
  final String summary;
  final VoidCallback? onRestore;

  const _CompactionNoticeChip({required this.summary, required this.onRestore});

  @override
  Widget build(BuildContext context) {
    return AssistantNotice(
      icon: LucideIcons.foldVertical,
      kind: context.l10n.assistant.compactionNotice,
      onTap: () => _showSheet(context),
    );
  }

  void _showSheet(BuildContext context) {
    MSheet.show<void>(
      context,
      builder: (sheetContext) {
        final l10n = sheetContext.l10n;
        return MSheetScaffold<void>(
          title: l10n.assistant.compactionSheetTitle,
          icon: LucideIcons.chevronsUpDown,
          actions: [
            MAction(label: l10n.common.cancel, role: .cancel),
            if (onRestore case final restore?)
              MAction(
                label: l10n.assistant.compactionRestore,
                role: .confirm,
                isPrimary: true,
                onPressed: () {
                  Navigator.of(sheetContext).pop();
                  restore();
                },
              ),
          ],
          child: Column(
            mainAxisSize: .min,
            crossAxisAlignment: .stretch,
            children: [
              Text(
                l10n.assistant.compactionSheetNote,
                style: sheetContext.theme.typography.bodySmall.textMuted,
              ),
              const SizedBox(height: 12),
              Text(
                summary.isEmpty ? '—' : summary,
                style: sheetContext.theme.typography.bodyMedium.text,
              ),
            ],
          ),
        );
      },
    );
  }
}

String assistantGreeting(Translations l10n, [DateTime? now]) {
  final hour = (now ?? DateTime.now()).hour;
  return hour < 5 || hour >= 18
      ? l10n.assistant.emptyGreetingEvening
      : hour < 11
      ? l10n.assistant.emptyGreetingMorning
      : l10n.assistant.emptyGreetingAfternoon;
}

class _EmptyConversation extends StatelessWidget {
  final double bottomInset;

  const _EmptyConversation({required this.bottomInset});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, bottomInset),
      child: Center(
        child: Column(
          mainAxisSize: .min,
          children: [
            Text(
              assistantGreeting(l10n),
              style: context.theme.typography.titleLarge.emphasized.text,
            ),
            const SizedBox(height: 6),
            Text(
              l10n.assistant.emptySubtitle,
              textAlign: .center,
              style: context.theme.typography.bodyMedium.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}

class _ScrollToBottomButton extends StatelessWidget {
  final VoidCallback onTap;

  const _ScrollToBottomButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return MCircleButton(
      tooltip: context.l10n.assistant.scrollToBottom,
      onPressed: onTap,
      tone: .plain,
      size: 36,
      elevated: true,
      icon: const Icon(LucideIcons.chevronDown),
    );
  }
}

class _FileAttachmentChip extends StatelessWidget {
  const _FileAttachmentChip({
    super.key,
    required this.name,
    required this.maxWidth,
    this.borderRadius,
    this.onRemove,
  });

  final String name;
  final double maxWidth;
  final BorderRadius? borderRadius;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final colors = theme.colors;
    final pointer = theme.density.mode == .pointer;
    final height = pointer || onRemove == null ? 32.0 : 36.0;
    final removeSize = pointer ? 24.0 : 30.0;
    return Container(
      constraints: BoxConstraints(maxWidth: maxWidth, minHeight: height),
      padding: onRemove == null
          ? const .symmetric(horizontal: 10, vertical: 6)
          : const .fromLTRB(10, 3, 4, 3),
      decoration: MuiShape.decoration(
        color: colors.fill,
        borderRadius:
            borderRadius ?? BorderRadius.circular(MuiRadius.forHeight(height)),
      ),
      child: Row(
        mainAxisSize: .min,
        spacing: 6,
        children: [
          FileTypeIcon(
            attachedFileExtension(name),
            size: 18,
            color: colors.textMuted,
          ),
          Flexible(
            child: Text(
              name,
              maxLines: 1,
              overflow: .ellipsis,
              style: theme.typography.labelMedium.text,
            ),
          ),
          if (onRemove case final remove?)
            MTooltip(
              message: context.l10n.common.delete,
              child: MInkWell(
                borderRadius: BorderRadius.circular(
                  MuiRadius.forHeight(removeSize),
                ),
                backgroundColor: MColors.transparent,
                hoverColor: colors.fillHover,
                pressedColor: colors.fillPressed,
                onTap: remove,
                child: SizedBox.square(
                  dimension: removeSize,
                  child: Icon(LucideIcons.x, size: 14, color: colors.textMuted),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class ComposerFileAttachments extends StatelessWidget {
  final List<AttachedTextFile> files;
  final ValueChanged<int> onRemoveAt;

  const ComposerFileAttachments({
    super.key,
    required this.files,
    required this.onRemoveAt,
  });

  @override
  Widget build(BuildContext context) {
    if (files.isEmpty) return const SizedBox.shrink();
    final theme = context.theme;
    final pointer = theme.density.mode == .pointer;
    final outer = MuiRadius.of(context) ?? theme.containerBorderRadius(.modal);
    final concentric = MuiRadius.inside(outer, composerPadding);
    final chipRadius = BorderRadius.circular(
      math.min(MuiRadius.forHeight(pointer ? 32 : 36), concentric.topLeft.x),
    );
    final chips = [
      for (final (index, file) in files.indexed)
        _FileAttachmentChip(
          key: ValueKey('composer-file-$index-${file.name}'),
          name: file.name,
          maxWidth: 220,
          borderRadius: chipRadius,
          onRemove: () => onRemoveAt(index),
        ),
    ];
    if (!pointer) {
      return SingleChildScrollView(
        scrollDirection: .horizontal,
        child: Row(spacing: 6, children: chips),
      );
    }
    return Wrap(spacing: 6, runSpacing: 6, children: chips);
  }
}

class ComposerImagePreview extends StatelessWidget {
  final String imageName;
  final VoidCallback onRemove;

  const ComposerImagePreview({
    super.key,
    required this.imageName,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final scheme = theme.colors;
    final pointer = theme.density.mode == .pointer;
    final outer = MuiRadius.of(context) ?? theme.containerBorderRadius(.modal);
    final concentric = MuiRadius.inside(outer, composerPadding);
    final size = pointer ? 56.0 : 72.0;
    final removeSize = pointer ? 22.0 : 28.0;
    final previewRadius = BorderRadius.circular(
      math.min(theme.radii.sm, concentric.topLeft.x),
    );
    return Padding(
      padding: const .fromLTRB(8, 6, 8, 2),
      child: Align(
        alignment: .centerLeft,
        child: Stack(
          clipBehavior: .none,
          children: [
            MClip(
              borderRadius: previewRadius,
              child: Image.file(
                File(AppFiles.getRealPath('image', imageName)),
                width: size,
                height: size,
                fit: .cover,
                errorBuilder: (_, _, _) => _brokenImage(scheme, size),
              ),
            ),
            Positioned(
              top: pointer ? -6 : -8,
              right: pointer ? -6 : -8,
              child: MTooltip(
                message: context.l10n.common.delete,
                child: MInkWell(
                  shape: const CircleBorder(),
                  backgroundColor: scheme.fillSubtle,
                  hoverColor: scheme.fillHover,
                  pressedColor: scheme.fillPressed,
                  onTap: onRemove,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: .circle,
                      border: .all(color: scheme.raised, width: 2),
                    ),
                    child: SizedBox.square(
                      dimension: removeSize,
                      child: Icon(
                        LucideIcons.x,
                        size: 14,
                        color: scheme.textMuted,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Size? _imageBox(String path, BoxConstraints limit) {
  try {
    final (width, height) = ImageSizeManager().getSize(path);
    if (width <= 0 || height <= 0) return null;
    return limit.constrainSizeAndAttemptToPreserveAspectRatio(
      Size(width.toDouble(), height.toDouble()),
    );
  } catch (_) {
    return null;
  }
}

Widget _brokenImage(MuiColors scheme, double size) => Container(
  width: size,
  height: size,
  color: scheme.fill,
  child: Icon(LucideIcons.imageOff, color: scheme.textMuted),
);

class _UserBubble extends StatelessWidget {
  final String text;
  final List<AttachedTextFile> files;
  final String imageName;
  final String? citedDiaryId;
  final VoidCallback? onRetry;

  const _UserBubble({
    required this.text,
    this.files = const [],
    this.imageName = '',
    this.citedDiaryId,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = context.theme.colors;
    final desktop = context.theme.density.mode == .pointer;
    final maxWidth = desktop ? 600.0 : MediaQuery.sizeOf(context).width * 0.82;
    final hasFiles = files.isNotEmpty;
    final hasImage = imageName.isNotEmpty;
    final hasText = text.isNotEmpty;

    final parts = <Widget>[];
    if (citedDiaryId case final cited?) {
      parts.add(
        ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: desktop ? 236 : maxWidth,
            minWidth: 180,
          ),
          child: DiaryCitations(ids: [cited]),
        ),
      );
      if (hasFiles || hasImage || hasText) parts.add(const SizedBox(height: 6));
    }
    if (hasFiles) {
      parts.add(
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: Wrap(
            alignment: .end,
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final file in files)
                _FileAttachmentChip(
                  name: file.name,
                  maxWidth: math.min(240, maxWidth),
                ),
            ],
          ),
        ),
      );
      if (hasImage || hasText) parts.add(const SizedBox(height: 6));
    }
    if (hasImage) {
      final path = AppFiles.getRealPath('image', imageName);
      final limit = BoxConstraints(maxWidth: maxWidth, maxHeight: 260);
      final box = _imageBox(path, limit);
      parts.add(
        MClip(
          borderRadius: context.theme.containerBorderRadius(.group),
          child: ColoredBox(
            color: scheme.fill,
            child: ConstrainedBox(
              constraints: limit,
              child: Image.file(
                File(path),
                width: box?.width,
                height: box?.height,
                fit: .cover,
                errorBuilder: (_, _, _) => _brokenImage(scheme, 120),
              ),
            ),
          ),
        ),
      );
    }
    if (hasText) {
      if (hasImage) parts.add(const SizedBox(height: 6));
      final bubbleCorner = Radius.circular(
        context.theme.containerRadius(.group),
      );
      final tailCorner = Radius.circular(MuiRadius.forHeight(24));
      parts.add(
        Container(
          constraints: BoxConstraints(maxWidth: maxWidth),
          padding: const .symmetric(horizontal: 14, vertical: 10),
          decoration: MuiShape.decoration(
            color: scheme.fill,
            borderRadius: BorderRadius.only(
              topLeft: bubbleCorner,
              topRight: bubbleCorner,
              bottomLeft: bubbleCorner,
              bottomRight: tailCorner,
            ),
          ),
          child: desktop
              ? MInkWell(
                  semanticButton: false,
                  onSecondaryTapAt: (position) => MMenu.showAt(
                    context,
                    position,
                    entries: [
                      MMenuEntry(
                        value: 'copy',
                        label: context.l10n.assistant.copyTooltip,
                        icon: LucideIcons.copy,
                        onSelected: () =>
                            Clipboard.setData(ClipboardData(text: text)),
                      ),
                    ],
                  ),
                  child: Text(
                    text,
                    style: context.theme.typography.bodyMedium.text,
                  ),
                )
              : MSelectionArea(
                  child: Text(
                    text,
                    style: context.theme.typography.bodyMedium.text,
                  ),
                ),
        ),
      );
    }

    final content = Column(
      crossAxisAlignment: .end,
      mainAxisSize: .min,
      children: parts,
    );

    if (onRetry == null) return content;
    return Column(
      crossAxisAlignment: .end,
      mainAxisSize: .min,
      children: [
        content,
        _BubbleActionButton(
          icon: LucideIcons.rotateCw,
          label: context.l10n.assistant.regenerate,
          onTap: onRetry!,
        ),
      ],
    );
  }
}

String _durationText(int millis) {
  final secs = millis / 1000;
  if (secs >= 10) return secs.toStringAsFixed(0);
  return (secs < 0.1 ? 0.1 : secs).toStringAsFixed(1);
}

String _reasoningPeek(String reasoning, {required bool tail}) {
  final lines = [
    for (final line in reasoning.split('\n'))
      if (line.trim().isNotEmpty)
        line.trim().replaceAll(RegExp(r'^[#>\-*\s]+'), ''),
  ];
  if (lines.isEmpty) return '';
  return tail ? lines.last : lines.first;
}

class AssistantBubble extends StatelessWidget {
  final bool images;
  final ({bool loading, int percent})? preparing;
  final String text;
  final String reasoning;
  final int thinkingMillis;
  final bool thinkingActive;
  final int inputTokens;
  final int outputTokens;
  final List<AssistantToolCall> toolCalls;
  final List<DiaryCitation> diaryCitations;
  final bool streaming;
  final bool showUsage;
  final VoidCallback? onRegenerate;

  final String? awaitingCallId;

  final VoidCallback? onContinue;

  const AssistantBubble({
    this.images = true,
    this.preparing,
    super.key,
    required this.text,
    required this.reasoning,
    required this.thinkingMillis,
    required this.thinkingActive,
    required this.inputTokens,
    required this.outputTokens,
    required this.toolCalls,
    required this.diaryCitations,
    required this.streaming,
    required this.showUsage,
    this.onRegenerate,
    this.awaitingCallId,
    this.onContinue,
  });

  String _citationLabel(Translations l10n, DiaryCitationKind kind) =>
      switch (kind) {
        .read => l10n.assistant.citationRead,
        .created => l10n.assistant.citationCreated,
        .updated => l10n.assistant.citationUpdated,
        .deleted => l10n.assistant.citationDeleted,
      };

  IconData _citationIcon(DiaryCitationKind kind) => switch (kind) {
    .read => LucideIcons.bookOpenText,
    .created => LucideIcons.filePlus2,
    .updated => LucideIcons.filePenLine,
    .deleted => LucideIcons.trash2,
  };

  List<Widget> _toolRows(BuildContext context, Translations l10n) {
    final rows = <Widget>[];
    final placed = <DiaryCitationKind>{};
    for (final (i, call) in toolCalls.indexed) {
      if (!citesDiaries(call)) {
        rows.add(
          _toolNotice(
            context,
            call,
            i,
            awaiting: call.callId == awaitingCallId,
          ),
        );
        continue;
      }
      final kind = diaryCitationKindOf(call.name)!;
      if (!placed.add(kind)) continue;
      final group = [
        for (final c in diaryCitations)
          if (c.kind == kind) c.id,
      ];
      if (group.isEmpty) continue;
      rows.add(
        AssistantNotice(
          key: ValueKey('citations-${kind.name}'),
          stateKey: 'citations-${kind.name}',
          icon: _citationIcon(kind),
          kind: _citationLabel(l10n, kind),
          summary: l10n.assistant.citationCount(count: group.length),
          detailPadding: const .fromLTRB(0, 2, 0, 6),
          detail: (context) => DiaryCitations(ids: group),
        ),
      );
    }
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = context.theme.colors;
    final l10n = context.l10n;

    final hasText = text.trim().isNotEmpty;
    final showThinking = thinkingActive || reasoning.isNotEmpty;
    final hasActiveTool = toolCalls.any((c) => !c.done);
    final showPreparing = preparing != null && streaming;
    final showSpinner =
        streaming &&
        !thinkingActive &&
        !hasActiveTool &&
        !showPreparing &&
        !hasText;

    final stacked = <Widget>[
      if (showThinking)
        AssistantNotice(
          key: const ValueKey('thinking'),
          stateKey: 'thinking',
          hideSummaryWhenExpanded: true,
          icon: thinkingActive ? null : LucideIcons.brain,
          kind: thinkingActive
              ? l10n.assistant.thinking
              : l10n.assistant.thoughtFor(
                  duration: _durationText(thinkingMillis),
                ),
          summary: _reasoningPeek(reasoning, tail: thinkingActive),
          detail: reasoning.isEmpty
              ? null
              : (context) => AssistantMarkdown(
                  reasoning,
                  images: images,
                  style: context.theme.typography.bodySmall.textMuted,
                ),
        ),
      ..._toolRows(context, l10n),
      if (hasText) _SelectableReply(text, images),
      if (showPreparing)
        Padding(
          padding: EdgeInsets.only(top: hasText ? 6 : 0),
          child: Row(
            spacing: 8,
            children: [
              const MSpinner(size: MSpinner.sm),
              Text(
                preparing!.loading
                    ? l10n.assistant.localLoading(percent: preparing!.percent)
                    : l10n.assistant.localPreparing(
                        percent: preparing!.percent,
                      ),
                style: context.theme.typography.bodySmall.textMuted,
              ),
            ],
          ),
        ),
      if (showSpinner)
        const Padding(
          padding: .symmetric(vertical: 4),
          child: MSpinner(size: MSpinner.sm),
        ),
    ];

    if (!hasText || streaming) {
      return _fullWidth(
        Column(
          crossAxisAlignment: .start,
          mainAxisSize: .min,
          children: stacked,
        ),
      );
    }

    final hasTokens = showUsage && (inputTokens > 0 || outputTokens > 0);
    return _fullWidth(
      Column(
        crossAxisAlignment: .start,
        mainAxisSize: .min,
        children: [
          ...stacked,
          Wrap(
            crossAxisAlignment: .center,
            children: [
              _BubbleActionButton(
                icon: LucideIcons.copy,
                label: l10n.assistant.copyTooltip,
                onTap: () async {
                  await Clipboard.setData(ClipboardData(text: text));
                  toast.success(message: l10n.assistant.copied);
                },
              ),
              if (onRegenerate != null)
                _BubbleActionButton(
                  icon: LucideIcons.rotateCw,
                  label: l10n.assistant.regenerate,
                  onTap: onRegenerate!,
                ),
              if (onContinue case final onContinue?) ...[
                Padding(
                  padding: const .symmetric(horizontal: 6, vertical: 4),
                  child: Text(
                    l10n.assistant.truncatedNotice,
                    style: context.theme.typography.labelSmall.textMuted,
                  ),
                ),
                _BubbleActionButton(
                  icon: LucideIcons.arrowRight,
                  label: l10n.assistant.continueTurn,
                  onTap: onContinue,
                ),
              ],
              if (hasTokens)
                Padding(
                  padding: const .symmetric(horizontal: 6, vertical: 4),
                  child: DefaultTextStyle.merge(
                    style: context.theme.typography.labelSmall.textMuted,
                    child: Row(
                      mainAxisSize: .min,
                      children: [
                        Icon(
                          LucideIcons.arrowUp,
                          size: 13,
                          color: scheme.textMuted,
                        ),
                        const SizedBox(width: 2),
                        Text(formatContextTokens(inputTokens)),
                        const SizedBox(width: 8),
                        Icon(
                          LucideIcons.arrowDown,
                          size: 13,
                          color: scheme.textMuted,
                        ),
                        const SizedBox(width: 2),
                        Text(formatContextTokens(outputTokens)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

Widget _toolNotice(
  BuildContext context,
  AssistantToolCall call,
  int index, {
  bool awaiting = false,
}) {
  final spec = AssistantToolRegistry.byId(call.name);
  final display = spec == null
      ? null
      : assistantToolDisplay(context, spec.tool);
  final title = display?.title ?? call.name;
  final stateKey = call.callId.isEmpty ? 'tool#$index' : call.callId;
  if (awaiting) {
    return AssistantNotice(
      key: ValueKey(stateKey),
      icon: display?.icon ?? LucideIcons.wrench,
      kind: title,
      summary: context.l10n.assistant.toolAwaitingConfirm,
    );
  }
  if (!call.done) {
    return AssistantNotice(key: ValueKey(stateKey), kind: title);
  }
  final input = toolCallData(call).input;
  return AssistantNotice(
    key: ValueKey(stateKey),
    stateKey: stateKey,
    icon: display?.icon ?? LucideIcons.wrench,
    kind: title,
    summary: AssistantToolRegistry.summaryOf(call),
    detail: input.isEmpty && call.result.isEmpty
        ? null
        : (context) => AssistantToolDetail(args: input, result: call.result),
  );
}

Widget _fullWidth(Widget child) => SizedBox(width: .infinity, child: child);

class _BubbleActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _BubbleActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = context.theme.colors;
    return MInkWell.fade(
      onTap: onTap,
      child: Padding(
        padding: const .symmetric(horizontal: 6, vertical: 4),
        child: Row(
          mainAxisSize: .min,
          children: [
            Icon(icon, size: 14, color: scheme.textMuted),
            const SizedBox(width: 4),
            Text(label, style: context.theme.typography.bodySmall.textMuted),
          ],
        ),
      ),
    );
  }
}
