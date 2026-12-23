import 'package:flutter/foundation.dart';
import 'package:moodiary_assistant/src/application/model_selection.dart';
import 'package:moodiary_assistant/src/data/model_resolver.dart';
import 'package:moodiary_models/moodiary_models.dart';

typedef ModelGroup = ({
  ProviderModels group,
  List<ModelOption> options,
  String? missingId,
});

class ModelPickerController extends ChangeNotifier {
  ModelPickerController({
    required this.groups,
    required this.catalogUpdatedAt,
    required this.providerId,
    required this.modelId,
    required this.level,
    required this.onDownloadCatalog,
  });
  final Future<List<ProviderModels>> Function() onDownloadCatalog;
  List<ProviderModels> groups;
  int catalogUpdatedAt;
  String providerId, modelId;
  String? level;
  String _query = '';
  String get query => _query;
  GlobalModelChoice get choice =>
      (providerId: providerId, modelId: modelId, level: level);

  void search(String query) {
    _query = query;
    notifyListeners();
  }

  bool downloading = false;
  Object? downloadError;
  bool _disposed = false;
  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void reset(GlobalModelChoice choice) {
    providerId = choice.providerId;
    modelId = choice.modelId;
    level = choice.level;
    notifyListeners();
  }

  bool get catalogMissing =>
      groups.any((g) => g.provider.isPreset && g.options.isEmpty);

  int get totalOptions {
    var n = 0;
    for (final g in groups) {
      n += g.options.length;
    }
    return n;
  }

  ModelOption? optionOf(String providerId, String modelId) {
    for (final g in groups) {
      if (g.provider.id != providerId) continue;
      for (final o in g.options) {
        if (o.id == modelId) return o;
      }
    }
    return null;
  }

  List<ModelGroup> visibleGroups(String initialProvider, String initialModel) {
    final q = query.trim().toLowerCase();
    bool matches(ModelOption o) =>
        q.isEmpty ||
        o.id.toLowerCase().contains(q) ||
        o.label.toLowerCase().contains(q);
    final result = <ModelGroup>[];
    for (final g in groups) {
      final isCurrentProvider = g.provider.id == initialProvider;
      final matched = [
        for (final o in g.options)
          if (matches(o)) o,
      ];
      final pinnedMissing =
          isCurrentProvider &&
          initialModel.isNotEmpty &&
          optionOf(initialProvider, initialModel) == null &&
          matches(
            ModelOption(
              id: initialModel,
              label: initialModel,
              preset: null,
              levels: const [],
            ),
          );
      if (matched.isEmpty && !pinnedMissing && q.isNotEmpty) continue;
      if (pinnedMissing) {
        matched.insert(
          0,
          ModelOption(
            id: initialModel,
            label: initialModel,
            preset: null,
            levels: const [],
          ),
        );
      }
      final catalogLoaded = !g.provider.isPreset || g.options.isNotEmpty;
      result.add((
        group: g,
        options: matched,
        missingId: pinnedMissing && catalogLoaded ? initialModel : null,
      ));
    }
    return result;
  }

  void pick(LlmProvider provider, ModelOption option) {
    providerId = provider.id;
    modelId = option.id;
    notifyListeners();
  }

  void pickLevel(String? level) {
    this.level = level;
    notifyListeners();
  }

  Future<void> download() async {
    if (downloading) return;
    downloading = true;
    downloadError = null;
    notifyListeners();
    try {
      final next = await onDownloadCatalog();
      if (_disposed) return;
      groups = next;
      catalogUpdatedAt = DateTime.now().millisecondsSinceEpoch;
    } catch (e) {
      if (!_disposed) {
        downloadError = e;
      }
    } finally {
      if (!_disposed) {
        downloading = false;
        notifyListeners();
      }
    }
  }
}

List<ModelOption> filterModels(List<ModelOption> options, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return options;
  return [
    for (final o in options)
      if (o.id.toLowerCase().contains(q) || o.label.toLowerCase().contains(q))
        o,
  ];
}
