import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:mui/mui.dart';

class PresetError extends StatelessWidget {
  final VoidCallback onRetry;

  const PresetError({super.key, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final scheme = context.theme.colors;
    final l10n = context.l10n;
    return Padding(
      padding: const .only(top: 32),
      child: Column(
        children: [
          Icon(LucideIcons.cloudOff, size: 40, color: scheme.textMuted),
          const SizedBox(height: 12),
          Text(
            l10n.assistant.llmPickerLoadFailed,
            style: context.theme.typography.bodyMedium.textMuted,
          ),
          const SizedBox(height: 12),
          MButton(
            variant: .tonal,
            label: l10n.common.retry,
            onPressed: onRetry,
            icon: const Icon(LucideIcons.rotateCw),
          ),
        ],
      ),
    );
  }
}
