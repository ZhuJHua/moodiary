import 'package:moodiary_i18n/moodiary_i18n.dart';

import '../models/local_models.dart';

extension ModelStatusLabels on ModelStatus {
  String label(Translations l10n, int total) {
    final size = modelSize(total);
    final progress = '${(received / 1e9).toStringAsFixed(1)} / $size';
    final rate = l10n.diary.modelSpeed(
      speed: (speed / 1048576).toStringAsFixed(1),
    );
    return switch (phase) {
      .absent || .installed => size,
      .waiting => l10n.diary.modelWaiting,
      .downloading =>
        '${l10n.diary.modelDownloading} · $progress${speed > 0 ? ' · $rate' : ''}',
      .paused => '${l10n.diary.modelPaused} · $progress',
      .verifying => l10n.diary.modelVerifying,
      .deleting => l10n.diary.modelDeleting,
      .networkError => '${l10n.diary.modelNetwork} · $progress',
      .damaged => l10n.diary.modelDamaged,
      .diskFull => l10n.diary.modelDisk(size: modelSize(missing)),
      .fileError => l10n.diary.modelFileError,
    };
  }

  double? fraction(int total) => switch (phase) {
    .downloading => total > 0 ? (received / total).clamp(0.0, 1.0) : null,
    .paused when received > 0 && total > 0 => (received / total).clamp(
      0.0,
      1.0,
    ),
    _ => null,
  };

  String actionLabel(Translations l10n) => switch (phase) {
    .paused || .networkError => l10n.diary.modelResume,
    .absent => l10n.diary.modelDownload,
    _ when phase.busy => l10n.diary.modelPause,
    _ => l10n.common.retry,
  };
}
