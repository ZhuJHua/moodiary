import 'dart:async';

import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_ml/moodiary_ml.dart';
import 'package:moodiary_storage/moodiary_storage.dart';

import '../../application/embedding_transfer.dart';

Future<void> applyEndpoint(
  BuildContext tileContext,
  String endpoint,
  bool custom,
) async {
  if (!custom) {
    MoodiaryKVs.modelDownloadEndpoint.set('');
  } else {
    final result = await MAlert.prompt(
      tileContext,
      title: l10n.app.servicesHfCustomAddress,
      message: l10n.app.servicesHfEndpointHelp,
      initialValue: endpoint,
      hintText: HfHub.officialEndpoint,
      keyboardType: TextInputType.url,
    );
    final value = result?.trim() ?? '';
    if (value.isEmpty) return;
    MoodiaryKVs.modelDownloadEndpoint.set(value);
  }
  toast.success(message: l10n.app.servicesSaved);
}

extension ProgressLabel on DownloadProgress {
  double get fraction {
    final bytes = total > 0 ? total : spec.sizeBytes;
    return bytes > 0 ? (received / bytes).clamp(0.0, 1.0) : 0;
  }

  int get percent => (fraction * 100).round();
  String label(Translations t) => total <= 0
      ? t.app.semanticDownloading(percent: percent)
      : t.app.semanticDownloadProgress(
          percent: percent,
          received: (received / (1 << 20)).round(),
          total: (total / (1 << 20)).round(),
        );
}

class EmbeddingModelTile extends StatelessWidget {
  const EmbeddingModelTile({
    super.key,
    required this.spec,
    required this.manager,
    required this.progress,
    required this.isActive,
    required this.onDelete,
    required this.onActivate,
  });
  final EmbeddingModelSpec spec;
  final EmbeddingModelManager manager;
  final DownloadProgress? progress;
  final bool isActive;
  final VoidCallback onDelete, onActivate;
  @override
  Widget build(BuildContext context) {
    final scheme = context.theme.colors;
    final downloading = progress?.spec.id == spec.id;
    final downloaded = manager.isDownloaded(spec);
    final sizeMb = (spec.sizeBytes / (1024 * 1024)).round();
    final cancel = progress?.cancel;
    final subtitle = !downloading
        ? '$sizeMb MB · ${_descOf(context, spec)}'
        : cancel == null
        ? context.l10n.app.semanticVerifying
        : progress!.label(context.l10n);
    return MListTile(
      leading: Icon(
        isActive ? LucideIcons.circleCheck : LucideIcons.box,
        color: isActive ? scheme.accentText : scheme.textMuted,
      ),
      title: spec.displayName,
      subtitle: subtitle,
      trailing: downloading && cancel != null
          ? MButton(
              label: context.l10n.app.semanticCancelDownload,
              variant: .danger,
              size: .small,
              onPressed: cancel.cancel,
            )
          : downloading
          ? const MSpinner()
          : (downloaded && !isActive)
          ? MIconButton(
              tooltip: context.l10n.common.delete,
              icon: const Icon(LucideIcons.trash2),
              onPressed: onDelete,
            )
          : null,
      onTap: (isActive || progress?.spec.id != null) ? null : onActivate,
    );
  }

  String _descOf(BuildContext context, EmbeddingModelSpec spec) {
    return switch (spec.id) {
      'qwen3-embedding-0.6b-int8' => context.l10n.app.semanticDescQwen3,
      _ => '',
    };
  }
}
