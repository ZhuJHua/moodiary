import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_assistant/src/application/tool_approval.dart';
import 'package:moodiary_assistant/src/presentation/chat/tool_approval_preview.dart';
import 'package:moodiary_assistant/src/presentation/widget/assistant_tool_ui.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:mui/mui.dart';

const double _kInset = 8;

class ToolApprovalCard extends StatelessWidget {
  final ToolApprovalRequest request;
  final ToolApprovalPreview? preview;
  final VoidCallback onApprove;
  final VoidCallback onSkip;

  const ToolApprovalCard({
    super.key,
    required this.request,
    required this.preview,
    required this.onApprove,
    required this.onSkip,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.theme.colors;
    final typography = context.theme.typography;
    final display = assistantToolDisplay(context, request.tool);
    final destructive = request.tier == .destructive;
    final preview = this.preview;
    final fg = colors.textMuted;

    final radius = context.theme.containerRadius(.modal);
    final body = Column(
      crossAxisAlignment: .stretch,
      mainAxisSize: .min,
      children: [
        Padding(
          padding: const .fromLTRB(8, 6, 8, 4),
          child: Column(
            crossAxisAlignment: .start,
            mainAxisSize: .min,
            children: [
              Row(
                children: [
                  Icon(display.icon, size: 15, color: fg),
                  const SizedBox(width: 7),
                  Text(
                    display.title,
                    style: typography.labelMedium.emphasized.textMuted,
                  ),
                  if (preview != null && preview.subtitle.isNotEmpty) ...[
                    Text(
                      ' · ',
                      style: typography.labelMedium.textMuted.copyWith(
                        color: fg.withValues(alpha: 0.5),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        preview.subtitle,
                        maxLines: 1,
                        overflow: .ellipsis,
                        style: typography.labelMedium.textMuted,
                      ),
                    ),
                  ],
                ],
              ),
              if (preview == null)
                const Padding(
                  padding: .symmetric(vertical: 10),
                  child: MSpinner(size: MSpinner.lg),
                )
              else ...[
                if (preview.lines.isNotEmpty) const SizedBox(height: 8),
                for (final line in preview.lines)
                  Padding(
                    padding: const .only(bottom: 4),
                    child: Row(
                      crossAxisAlignment: .start,
                      children: [
                        if (line.label.isNotEmpty)
                          Container(
                            constraints: const BoxConstraints(minWidth: 40),
                            padding: const .only(right: 12),
                            child: Text(
                              line.label,
                              style: typography.bodyMedium.textMuted,
                            ),
                          ),
                        Expanded(
                          child: Text(
                            line.value,
                            maxLines: 2,
                            overflow: .ellipsis,
                            style: typography.bodyMedium.text,
                          ),
                        ),
                      ],
                    ),
                  ),
                if (preview.warning case final warning?)
                  if (context.theme.density.mode == .pointer)
                    MSurface(
                      color: colors.danger.subtle,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      child: Row(
                        spacing: 6,
                        children: [
                          Icon(
                            LucideIcons.triangleAlert,
                            size: 14,
                            color: colors.danger.text,
                          ),
                          Expanded(
                            child: Text(
                              warning,
                              style: typography.bodySmall.dangerText,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    Padding(
                      padding: const .only(top: 2),
                      child: Text(
                        warning,
                        style: typography.labelSmall.dangerText,
                      ),
                    ),
              ],
            ],
          ),
        ),
        Row(
          children: [
            Padding(
              padding: const .only(left: 8),
              child: Text(
                l10n.assistant.approvalOrReply,
                style: typography.labelSmall.textMuted,
              ),
            ),
            const Spacer(),
            MButton(
              variant: .plain,
              label: l10n.assistant.approvalSkip,
              onPressed: onSkip,
            ),
            const SizedBox(width: 4),
            MButton(
              variant: destructive ? .dangerFilled : .filled,
              label: preview?.confirmLabel ?? l10n.common.ok,
              onPressed: preview == null ? null : onApprove,
            ),
          ],
        ),
      ],
    );
    if (context.theme.density.mode == .pointer) {
      return MSurface.floating(
        radius: radius,
        padding: const .all(_kInset),
        child: body,
      );
    }
    return MGlassContainer.card(
      borderRadius: radius,
      padding: const .all(_kInset),
      child: body,
    );
  }
}

class PendingApprovalCard extends ConsumerStatefulWidget {
  const PendingApprovalCard({
    super.key,
    required this.request,
    required this.onApprove,
    required this.onSkip,
  });
  final ToolApprovalRequest request;
  final VoidCallback onApprove, onSkip;
  @override
  ConsumerState<PendingApprovalCard> createState() =>
      _PendingApprovalCardState();
}

class _PendingApprovalCardState extends ConsumerState<PendingApprovalCard> {
  ToolApprovalRequest? _request;
  Translations? _translations;
  Future<ToolApprovalPreview>? _preview;
  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (widget.request != _request || l10n != _translations) {
      _request = widget.request;
      _translations = l10n;
      _preview = buildToolApprovalPreview(ref, widget.request, l10n).catchError(
        (Object _) => ToolApprovalPreview(
          subtitle: '',
          lines: const [],
          confirmLabel: l10n.common.ok,
        ),
      );
    }
    return FutureBuilder(
      key: ObjectKey(widget.request),
      future: _preview,
      builder: (_, snapshot) => ToolApprovalCard(
        request: widget.request,
        preview: snapshot.data,
        onApprove: widget.onApprove,
        onSkip: widget.onSkip,
      ),
    );
  }
}
