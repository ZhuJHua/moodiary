import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_utils/moodiary_utils.dart';
import 'package:mui/mui.dart';

const List<String> _kCategories = ['preference', 'theme', 'goal', 'fact'];
String memoryMeta(Translations l10n, MemoryEntry m) => [
  TimeFormat.fullDate(m.updatedAt),
  ?memorySourceLabel(l10n, m.source),
].join(' · ');

String? memorySourceLabel(Translations l10n, String? source) =>
    switch (source) {
      'user_asked' => l10n.assistant.memorySourceAsked,
      'user_said' => l10n.assistant.memorySourceSaid,
      _ => null,
    };
String memoryCategoryLabel(BuildContext context, String category) {
  final l10n = context.l10n;
  return switch (category) {
    'preference' => l10n.assistant.memoryKindPreference,
    'theme' => l10n.assistant.memoryKindTheme,
    'goal' => l10n.assistant.memoryKindGoal,
    _ => l10n.assistant.memoryKindFact,
  };
}

class MemoryEditSheet extends ConsumerStatefulWidget {
  final MemoryEntry entry;

  const MemoryEditSheet({super.key, required this.entry});

  @override
  ConsumerState<MemoryEditSheet> createState() => _MemoryEditSheetState();
}

class _MemoryEditSheetState extends ConsumerState<MemoryEditSheet> {
  late final _text = TextEditingController(text: widget.entry.text);
  late String _category = widget.entry.category;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = _text.text.trim();
    return MSheetScaffold<MemoryEntry>(
      title: l10n.assistant.memoryEditTitle,
      showCloseButton: true,
      subtitle: context.theme.density.mode == .pointer
          ? memoryMeta(l10n, widget.entry)
          : null,
      icon: LucideIcons.squarePen,
      actions: [
        MAction(label: l10n.common.cancel, role: .cancel),
        MAction(
          label: l10n.common.save,
          role: .confirm,
          isPrimary: true,
          enabled: text.isNotEmpty,
          onPressed: () =>
              Navigator.of(context)
                  .pop(widget.entry.copyWith(text: text, category: _category)),
        ),
      ],
      child: Column(
        crossAxisAlignment: .stretch,
        mainAxisSize: .min,
        children: [
          MField(
            controller: _text,
            maxLines: 3,
            label: l10n.assistant.memoryFieldText,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 16),
          Text(
            l10n.assistant.memoryFieldKind,
            style: context.theme.typography.labelSmall.textMuted,
          ),
          const SizedBox(height: 8),
          MChipBar<String>(
            padding: .zero,
            items: [
              for (final c in _kCategories)
                MChipData(value: c, label: memoryCategoryLabel(context, c)),
            ],
            selected: _category,
            onSelected: (c) => setState(() => _category = c),
          ),
        ],
      ),
    );
  }
}
