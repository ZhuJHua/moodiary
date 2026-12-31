import 'package:moodiary_i18n/moodiary_i18n.dart';

import '../../data/export_scope.dart';
import '../../data/export_service.dart';

extension ExportWarnings on ExportOutcome {
  List<String> warnings(Translations l10n, ExportScope scope) => [
    if (scope is PickedScope && diaryCount < scope.diaryIds.length)
      l10n.export.partialEntries(
        actual: diaryCount,
        requested: scope.diaryIds.length,
      ),
    if (skippedMedia > 0) l10n.export.skippedMedia(count: skippedMedia),
    if (unsupportedNodes.isNotEmpty)
      l10n.export.unsupportedNodes(
        count: unsupportedNodes.length,
        types: unsupportedNodes.join(l10n.common.listSep),
      ),
  ];
}
