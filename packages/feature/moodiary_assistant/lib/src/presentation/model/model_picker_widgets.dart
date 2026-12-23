import 'package:moodiary_assistant/src/data/assistant_defs.dart';
import 'package:moodiary_assistant/src/presentation/widget/provider_logo.dart';
import 'package:moodiary_assistant/src/presentation/widget/reasoning_label.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:mui/mui.dart';

class CatalogRow extends StatelessWidget {
  final bool busy;
  final String? error;
  final VoidCallback onDownload;

  const CatalogRow({
    super.key,
    required this.busy,
    required this.error,
    required this.onDownload,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = context.theme.colors;
    final typography = context.theme.typography;
    return Padding(
      padding: const .only(bottom: 8),
      child: MSurface(
        color: scheme.fill,
        padding: const .symmetric(horizontal: 12, vertical: 10),
        onTap: busy ? null : onDownload,
        child: Row(
          children: [
            if (busy)
              const MSpinner(size: MSpinner.sm)
            else
              Icon(
                LucideIcons.cloudDownload,
                size: 18,
                color: scheme.accentText,
              ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: .start,
                mainAxisSize: .min,
                children: [
                  Text(
                    l10n.assistant.modelCatalogDownload,
                    style: typography.labelLarge.emphasized.text,
                  ),
                  Text(
                    error ?? l10n.assistant.modelCatalogMissing,
                    style: error == null
                        ? typography.bodySmall.textMuted
                        : typography.bodySmall.dangerText,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ProviderHeader extends StatelessWidget {
  final LlmProvider provider;
  final bool hasKey;
  final bool empty;
  final VoidCallback onFillKey;

  const ProviderHeader({
    super.key,
    required this.provider,
    required this.hasKey,
    required this.empty,
    required this.onFillKey,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final typography = context.theme.typography;
    return Padding(
      padding: const .only(top: 8, bottom: 6, left: 2),
      child: Row(
        children: [
          ProviderLogo(
            logoUrl: ProviderLogo.urlOf(provider.presetId),
            size: 20,
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              provider.name,
              maxLines: 1,
              overflow: .ellipsis,
              style: typography.labelLarge.emphasized.textMuted,
            ),
          ),
          if (empty && !provider.isPreset) ...[
            const SizedBox(width: 6),
            Text(
              l10n.assistant.modelListEmpty,
              style: typography.labelSmall.textMuted,
            ),
          ],
          if (!hasKey) ...[
            const SizedBox(width: 6),
            MTag(
              icon: LucideIcons.keyRound,
              label: l10n.assistant.modelProviderNoKey,
            ),
            MInkWell.fade(
              onTap: onFillKey,
              child: Padding(
                padding: const .symmetric(horizontal: 6, vertical: 4),
                child: Text(
                  '${l10n.assistant.modelProviderFillKey} →',
                  style: typography.labelSmall.emphasized.accentText,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class LevelChips extends StatelessWidget {
  final List<String> levels;
  final String? stored;
  final ValueChanged<String?> onChanged;

  const LevelChips({
    super.key,
    required this.levels,
    required this.stored,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final effective = effectiveReasoningLevel(stored: stored, levels: levels);
    final off = stored == reasoningOffValue;
    return Padding(
      padding: const .only(top: 8),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final level in levels)
            MChip(
              label: reasoningLevelLabel(level, l10n),
              selected: !off && level == effective,
              onTap: () => onChanged(level),
            ),
          MChip(
            label: l10n.assistant.reasoningOff,
            selected: off,
            onTap: () => onChanged(reasoningOffValue),
          ),
        ],
      ),
    );
  }
}

String? formatContext(int? n) {
  if (n == null || n <= 0) return null;
  if (n >= 1000000) {
    final m = n / 1000000;
    return '${m == m.roundToDouble() ? m.toStringAsFixed(0) : m.toStringAsFixed(1)}M';
  }
  if (n >= 1000) return '${(n / 1000).round()}K';
  return '$n';
}

String? formatPrice(num? input, num? output) {
  if (input == null && output == null) return null;
  String f(num? v) => v == null ? '?' : '\$${_trimNum(v)}';
  return '${f(input)}/${f(output)}';
}

String _trimNum(num v) {
  var s = v.toStringAsFixed(2);
  if (s.contains('.')) {
    s = s.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
  }
  return s;
}
