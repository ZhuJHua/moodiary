import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:moodiary_assistant/src/application/context_window_usage.dart';
import 'package:moodiary_assistant/src/application/conversation_controller.dart';
import 'package:moodiary_assistant/src/presentation/chat/conversation_controls.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:mui/mui.dart';

@visibleForTesting
Color contextWindowRingColor(MuiColors colors, double ratio) {
  if (ratio >= 0.90) return colors.status(.danger).solid;
  if (ratio >= 0.78) return colors.status(.warning).solid;
  return colors.accent;
}

class ContextWindowButton extends StatefulWidget {
  const ContextWindowButton({
    super.key,
    required this.conversation,
    required this.draftListenable,
    this.groupId,
    this.active = true,
  });

  final AssistantConversationController conversation;
  final ValueListenable<TextEditingValue> draftListenable;
  final Object? groupId;
  final bool active;

  @override
  State<ContextWindowButton> createState() => _ContextWindowButtonState();
}

class _ContextWindowButtonState extends State<ContextWindowButton> {
  final _popover = OverlayPortalController();
  final _compacting = ValueNotifier<bool>(false);
  late Listenable _merged;

  @override
  void initState() {
    super.initState();
    _merged = _buildMerged();
    widget.conversation.addListener(_onConversationChanged);
  }

  Listenable _buildMerged() => Listenable.merge([
    widget.conversation,
    widget.conversation.chat,
    widget.conversation.chat.streaming,
    widget.draftListenable,
    _compacting,
  ]);

  void _onConversationChanged() {
    if (widget.conversation.sending && _popover.isShowing) {
      _popover.hide();
    }
  }

  @override
  void dispose() {
    widget.conversation.removeListener(_onConversationChanged);
    _compacting.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant ContextWindowButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.conversation != widget.conversation) {
      oldWidget.conversation.removeListener(_onConversationChanged);
      widget.conversation.addListener(_onConversationChanged);
      _merged = _buildMerged();
    } else if (oldWidget.draftListenable != widget.draftListenable) {
      _merged = _buildMerged();
    }
    if (!widget.active && _popover.isShowing) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !widget.active && _popover.isShowing) {
          _popover.hide();
        }
      });
    }
  }

  Future<void> _handleCompact() async {
    if (_compacting.value) return;
    _compacting.value = true;
    try {
      await compactConversationWithFeedback(
        widget.conversation,
        context.l10n,
        isMounted: () => mounted,
      );
    } finally {
      if (mounted) _compacting.value = false;
    }
  }

  Future<void> _handleRestore() async {
    if (_compacting.value) return;
    await widget.conversation.restoreFullHistory();
  }

  void _onTriggerTap() {
    if (context.theme.density.mode == .pointer) {
      if (_popover.isShowing) {
        _popover.hide();
      } else {
        _popover.show();
      }
      return;
    }
    unawaited(
      MSheet.show<void>(
        context,
        builder: (sheetContext) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: _buildPanelContent(sheetContext),
        ),
      ),
    );
  }

  Widget _buildPanelContent(BuildContext panelContext) {
    return ListenableBuilder(
      listenable: _merged,
      builder: (context, _) {
        final l10n = context.l10n;
        final theme = context.theme;
        final colors = theme.colors;
        final typography = theme.typography;
        final usage = widget.conversation.contextWindowUsage(
          draftText: widget.draftListenable.value.text,
        );
        final isCompacted = widget.conversation.isCompacted;
        final canCompact = widget.conversation.canCompact;
        final showAction =
            widget.conversation.canMutate &&
            !widget.conversation.sending &&
            (isCompacted || canCompact);

        final systemColor = contextWindowRingColor(colors, usage.ratio);
        final conversationColor = usage.ratio >= 0.90
            ? colors.status(.danger).border
            : usage.ratio >= 0.78
            ? colors.status(.warning).border
            : colors.accentBorderHover;
        final availableColor = colors.border;

        return Column(
          mainAxisSize: .min,
          crossAxisAlignment: .stretch,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 24),
              child: Row(
                mainAxisAlignment: .spaceBetween,
                spacing: 8,
                children: [
                  Expanded(
                    child: Text(
                      l10n.assistant.contextWindowTitle,
                      maxLines: 1,
                      overflow: .ellipsis,
                      style: typography.labelMedium.textMuted,
                    ),
                  ),
                  if (showAction)
                    MButton(
                      variant: .plain,
                      size: .sm,
                      busy: _compacting.value,
                      label: isCompacted
                          ? l10n.assistant.contextRestore
                          : l10n.assistant.contextCompact,
                      onPressed: isCompacted ? _handleRestore : _handleCompact,
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: .spaceBetween,
              crossAxisAlignment: .baseline,
              textBaseline: .alphabetic,
              spacing: 8,
              children: [
                Text(
                  l10n.assistant.contextUsedPercent(percent: usage.percent),
                  maxLines: 1,
                  style: typography.labelMedium.emphasized.text.tabular,
                ),
                Flexible(
                  child: Text(
                    l10n.assistant.contextUsedTokens(
                      used: formatContextTokens(usage.used, limit: usage.limit),
                      limit: formatContextTokens(
                        usage.limit,
                        limit: usage.limit,
                      ),
                    ),
                    maxLines: 1,
                    overflow: .ellipsis,
                    textAlign: .end,
                    style: typography.labelSmall.textMuted.tabular,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 6,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(theme.radii.full),
                child: ColoredBox(
                  color: colors.fill,
                  child: Row(
                    children: [
                      if (usage.systemAndTools > 0)
                        Expanded(
                          flex: usage.systemAndTools,
                          child: ColoredBox(color: systemColor),
                        ),
                      if (usage.conversation > 0)
                        Expanded(
                          flex: usage.conversation,
                          child: ColoredBox(color: conversationColor),
                        ),
                      if (usage.available > 0) Spacer(flex: usage.available),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            _breakdownRow(
              typography,
              systemColor,
              l10n.assistant.contextSystemTools,
              formatContextTokens(usage.systemAndTools, limit: usage.limit),
            ),
            const SizedBox(height: 6),
            _breakdownRow(
              typography,
              conversationColor,
              l10n.assistant.contextConversation,
              formatContextTokens(usage.conversation, limit: usage.limit),
            ),
            const SizedBox(height: 6),
            _breakdownRow(
              typography,
              availableColor,
              l10n.assistant.contextAvailable,
              formatContextTokens(usage.available, limit: usage.limit),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final pointer = context.theme.density.mode == .pointer;
    final buttonSize = pointer ? 32.0 : 40.0;
    final colors = context.theme.colors;
    final title = context.l10n.assistant.contextWindowTitle;

    final trigger = ListenableBuilder(
      listenable: _merged,
      builder: (context, _) {
        final usage = widget.conversation.contextWindowUsage(
          draftText: widget.draftListenable.value.text,
        );
        return MTooltip(
          message: title,
          child: MInkWell(
            shape: const CircleBorder(),
            backgroundColor: MColors.transparent,
            hoverColor: colors.fill,
            pressedColor: colors.fillHover,
            onTap: _onTriggerTap,
            child: SizedBox.square(
              dimension: buttonSize,
              child: Center(
                child: SizedBox.square(
                  dimension: 18,
                  child: CustomPaint(
                    painter: _ContextRingPainter(
                      ratio: usage.ratio,
                      trackColor: colors.border,
                      activeColor: contextWindowRingColor(colors, usage.ratio),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );

    if (!pointer) return trigger;
    return MAttachedPopover(
      controller: _popover,
      groupId: widget.groupId,
      width: 268,
      builder: (popoverContext) => Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
        child: _buildPanelContent(popoverContext),
      ),
      child: trigger,
    );
  }
}

Widget _breakdownRow(
  MuiTypography typography,
  Color dotColor,
  String label,
  String value,
) => Row(
  children: [
    Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(shape: .circle, color: dotColor),
    ),
    const SizedBox(width: 8),
    Expanded(
      child: Text(
        label,
        maxLines: 1,
        overflow: .ellipsis,
        style: typography.bodySmall.textMuted,
      ),
    ),
    Text(value, style: typography.bodySmall.text.tabular),
  ],
);

class _ContextRingPainter extends CustomPainter {
  const _ContextRingPainter({
    required this.ratio,
    required this.trackColor,
    required this.activeColor,
  });

  final double ratio;
  final Color trackColor;
  final Color activeColor;

  static const double _strokeWidth = 2.1;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = (size.shortestSide - _strokeWidth) / 2;
    if (radius <= 0) return;

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = _strokeWidth,
    );

    final clamped = ratio.clamp(0.0, 1.0);
    if (clamped <= 0) return;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * math.max(clamped, 0.03),
      false,
      Paint()
        ..color = activeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = _strokeWidth
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_ContextRingPainter oldDelegate) =>
      oldDelegate.ratio != ratio ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.activeColor != activeColor;
}
