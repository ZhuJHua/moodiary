import 'dart:io';
import 'dart:ui' as ui;

import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_platform/moodiary_platform.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:path/path.dart' as p;

import '../../data/export_doc.dart';
import '../../data/export_options.dart';
import '../../data/export_scope.dart';
import '../../data/export_service.dart';
import '../../data/image_composer.dart';
import 'card_style.dart';

class ImageExportController extends ChangeNotifier {
  ImageExportController(
    this.service, {
    this.scope,
    this.diaryId,
    this.repository,
  });
  final ExportService service;
  final ExportScope? scope;
  final String? diaryId;
  final DiaryRepository? repository;
  int _revision = 0;
  late final ExportSettings settings = .decode(
    MoodiaryKVs.exportSettings.get() ?? '',
  );

  List<ExportDoc>? _docs;
  ImagePreviewBands? _preview;
  Object? error;

  // For this page only; null follows the app's brightness.
  Brightness? _brightness;

  List<ui.Image> get bands => _preview?.bands ?? const [];

  @override
  void dispose() {
    _revision++;
    _disposeBands();
    super.dispose();
  }

  void _disposeBands() {
    _preview?.dispose();
    _preview = null;
  }

  Brightness effectiveBrightness(Brightness fallback) =>
      _brightness ?? fallback;

  void toggleBrightness(Brightness fallback) {
    _brightness = effectiveBrightness(fallback) == Brightness.dark
        ? Brightness.light
        : Brightness.dark;
    notifyListeners();
  }

  ImageCardStyle style(AppSettings appSettings, Brightness fallback) =>
      ImageCardStyle.resolve(
        settings: appSettings,
        brightness: effectiveBrightness(fallback),
        fallback: fallback,
        widthDp: settings.image.widthDp,
        watermark: settings.image.watermark,
      );

  Future<void> render({
    required double devicePixelRatio,
    required MoodPalette palette,
    required ImageCardStyle style,
  }) async {
    final revision = ++_revision;
    try {
      final docs = _docs ?? await _loadDocs();
      if (revision != _revision) return;
      _docs = docs;
      if (docs.isEmpty) {
        error = EmptyImageScope();
        notifyListeners();
        return;
      }
      final preview = await ImageComposer.renderBands(
        palette: palette,
        docs: docs,
        common: settings.common,
        style: style,
        devicePixelRatio: devicePixelRatio,
      );
      if (revision != _revision) {
        preview.dispose();
        return;
      }
      _disposeBands();
      _preview = preview;
      notifyListeners();
    } catch (e) {
      if (revision == _revision) {
        error = e;
        notifyListeners();
      }
    }
  }

  Future<List<ExportDoc>> _loadDocs() async {
    final scope = this.scope;
    final diaries = scope != null
        ? await service.resolve(scope)
        : [?await repository!.getDiaryByBusinessId(diaryId ?? '')];
    final picked = scope != null ? diaries.take(1).toList() : diaries;
    return service.previewDocs(
      picked,
      includePosition: settings.common.includePosition,
    );
  }

  Future<String?> composeFile(MoodPalette palette, ImageCardStyle style) async {
    final docs = _docs;
    if (docs == null || docs.isEmpty) return null;

    final dir = Directory(
      p.join(PlatformService.get().applicationCachePath, 'export', 'share'),
    );
    if (dir.existsSync()) await dir.delete(recursive: true);
    await dir.create(recursive: true);
    final result = await ImageComposer.composeToFile(
      palette: palette,
      docs: docs,
      common: settings.common,
      options: settings.image,
      style: style,
      outPath: p.join(
        dir.path,
        'moodiary-${DateTime.now().millisecondsSinceEpoch}.png',
      ),
    );
    return File(result.path).existsSync() ? result.path : null;
  }
}

class EmptyImageScope implements Exception {}
