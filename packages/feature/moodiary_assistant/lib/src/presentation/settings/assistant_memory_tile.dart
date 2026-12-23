import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_assistant/src/application/assistant_settings.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:mui/mui.dart';

class AssistantMemoryTile extends ConsumerWidget {
  const AssistantMemoryTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(
      kvValueProvider(MoodiaryKVs.assistantMemoryEnabled),
    );
    return MListSubgroup(
      parent: MListTile.switchTile(
        title: context.l10n.assistant.memoryTitle,
        subtitle: context.l10n.assistant.memoryTileSubtitle,
        leading: const Icon(LucideIcons.brain),
        value: enabled,
        onChanged: MoodiaryKVs.assistantMemoryEnabled.set,
      ),
      children: [
        if (enabled)
          MListTile(
            title: context.l10n.assistant.savedMemories,
            secondaryTrailing: switch (ref.watch(memoryCountProvider).value) {
              final count? => Text(
                context.l10n.assistant.memoryCount(count: count),
                style: context.theme.typography.bodyMedium.textMuted,
              ),
              null => null,
            },
            trailing: const Icon(LucideIcons.chevronRight),
            onTap: () async {
              await const AssistantMemoriesRoute().push(context);
              if (context.mounted) ref.invalidate(memoryCountProvider);
            },
          ),
      ],
    );
  }
}
