import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_assistant/src/application/assistant_settings.dart';
import 'package:moodiary_assistant/src/presentation/chat/session_history.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_utils/moodiary_utils.dart';
import 'package:mui/mui.dart';

class MobileAssistantSessionListPage extends ConsumerWidget {
  const MobileAssistantSessionListPage({super.key, this.standalone = false});

  /// A permanent destination owns its new-chat action and cannot be hidden.
  final bool standalone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return MScaffold(
      appBar: MAppBar(
        title: Text(l10n.assistant.settingFunctionAIAssistant),
        actions: [
          if (standalone)
            MIconButton(
              tooltip: l10n.assistant.newChat,
              icon: const Icon(LucideIcons.plus),
              onPressed: () => const AssistantConversationRoute().push(context),
            ),
          MIconButton(
            tooltip: l10n.assistant.menuSettings,
            icon: const Icon(LucideIcons.settings2),
            onPressed: () => const AssistantSettingRoute().push(context),
          ),
        ],
      ),
      body: _SessionListView(
        canHide: !standalone,
        onSelect: (session) => AssistantConversationRoute(
          sessionId: session.id,
          title: session.title,
        ).push(context),
        onDelete: (session) =>
            ref.read(assistantSessionsProvider.notifier).delete(session.id),
        padding: .only(bottom: 8 + MediaQuery.paddingOf(context).bottom),
      ),
    );
  }
}

sealed class _HistoryEntry {
  const _HistoryEntry();
}

final class _HistoryHeader extends _HistoryEntry {
  final SessionHistoryBucket bucket;

  const _HistoryHeader(this.bucket);
}

final class _HistoryRow extends _HistoryEntry {
  final ChatSession session;
  final SessionHistoryBucket bucket;

  const _HistoryRow(this.session, this.bucket);
}

class _SessionListView extends ConsumerWidget {
  final void Function(ChatSession session) onSelect;

  final void Function(ChatSession session) onDelete;

  final EdgeInsetsGeometry padding;

  final bool canHide;

  const _SessionListView({
    required this.canHide,
    required this.onSelect,
    required this.onDelete,
    this.padding = EdgeInsets.zero,
  });

  List<_HistoryEntry> _entries(List<ChatSession> sessions) {
    return [
      for (final group in sessionHistoryGroups(
        sessions,
        now: DateTime.now(),
      )) ...[
        _HistoryHeader(group.bucket),
        for (final session in group.sessions)
          _HistoryRow(session, group.bucket),
      ],
    ];
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions = ref.watch(assistantSessionsProvider).value;
    return switch (sessions) {
      null => const MSpinner.page(),
      [] => _EmptySessions(canHide: canHide),
      final list => Builder(
        builder: (context) {
          final entries = _entries(list);
          return ListView.builder(
            padding: padding,
            itemCount: entries.length,
            itemBuilder: (context, index) => switch (entries[index]) {
              _HistoryHeader(:final bucket) => HistoryGroupLabel(bucket),
              _HistoryRow(:final session, :final bucket) => _SessionTile(
                session: session,
                bucket: bucket,
                onTap: () => onSelect(session),
                onDelete: () => onDelete(session),
              ),
            },
          );
        },
      ),
    };
  }
}

class _EmptySessions extends ConsumerWidget {
  const _EmptySessions({required this.canHide});
  final bool canHide;

  void _hideAssistant(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom + 12;
    MSnackbar.show(
      context,
      message: context.l10n.assistant.assistantHidden,
      action: MSnackbarAction(
        label: context.l10n.common.undo,
        onPressed: () => MoodiaryKVs.assistantEnabled.set(true),
      ),
      bottom: bottom,
    );
    MoodiaryKVs.assistantEnabled.set(false);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final providers = ref.watch(configuredProvidersProvider).value;
    if (providers == null) return const SizedBox.shrink();
    final scheme = context.theme.colors;
    final l10n = context.l10n;
    final connected = providers.isNotEmpty;
    final (icon, title, actionLabel, action) = connected
        ? (
            LucideIcons.messagesSquare,
            l10n.assistant.historyEmpty,
            l10n.assistant.newChat,
            () => const AssistantConversationRoute().push(context),
          )
        : (
            LucideIcons.cloudOff,
            l10n.assistant.noModelConnected,
            l10n.assistant.connectModel,
            () => const AssistantProvidersRoute().push(context),
          );
    return Center(
      child: Column(
        mainAxisSize: .min,
        children: [
          Icon(icon, size: 48, color: scheme.textMuted),
          const SizedBox(height: 12),
          Text(title, style: context.theme.typography.titleMedium.text),
          const SizedBox(height: 24),
          MButton(label: actionLabel, onPressed: action),
          if (!connected && canHide) ...[
            const SizedBox(height: 4),
            MButton(
              variant: .plain,
              foregroundColor: scheme.textMuted,
              label: l10n.assistant.hideAssistant,
              onPressed: () => _hideAssistant(context),
            ),
          ],
        ],
      ),
    );
  }
}

class _SessionTile extends StatelessWidget {
  final ChatSession session;
  final SessionHistoryBucket bucket;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const _SessionTile({
    required this.session,
    required this.bucket,
    required this.onTap,
    required this.onDelete,
  });

  String _time() => switch (bucket) {
    .today => TimeFormat.clock(session.updatedAt),
    .last7 => TimeFormat.weekdayShort(session.updatedAt),
    .earlier => TimeFormat.relative(session.updatedAt),
  };

  Future<bool> _confirmDelete(BuildContext context) async {
    final l10n = context.l10n;
    return MAlert.confirm(
      context,
      title: l10n.common.delete,
      message: sessionTitle(session, l10n),
      confirmLabel: l10n.common.delete,
      isDestructive: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = context.theme.colors;
    final typography = context.theme.typography;
    final l10n = context.l10n;
    return Dismissible(
      key: ValueKey(session.id),
      direction: .endToStart,
      confirmDismiss: (_) => _confirmDelete(context),
      onDismissed: (_) => onDelete(),
      background: ColoredBox(
        color: scheme.danger.subtle,
        child: Align(
          alignment: .centerRight,
          child: Padding(
            padding: const .only(right: 20),
            child: Icon(
              LucideIcons.trash2,
              size: 20,
              color: scheme.danger.onSubtle,
            ),
          ),
        ),
      ),
      child: MInkWell(
        onTap: onTap,
        child: Padding(
          padding: const .symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  sessionTitle(session, l10n),
                  maxLines: 1,
                  overflow: .ellipsis,
                  style: typography.bodyMedium.text,
                ),
              ),
              const SizedBox(width: 12),
              Text(_time(), style: typography.labelSmall.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}
