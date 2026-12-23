import 'package:fast_press/fast_press.dart' as press;
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_storage/moodiary_storage.dart';

import '../../data/export_options.dart';
import '../../data/export_scope.dart';
import '../../data/export_service.dart';
import '../image/card_style.dart';

class FormatExportController extends ChangeNotifier {
  late ExportSettings settings = .decode(
    MoodiaryKVs.exportSettings.get() ?? '',
  );

  ExportScope scope;
  int? scopeCount;
  bool running = false;
  ExportProgress? progress;
  press.CancelToken? _cancel;

  FormatExportController(this.service, this.format, {ExportScope? lockedScope})
    : scope = lockedScope ?? const AllDiariesScope();
  final ExportService service;
  final ExportFormat format;
  bool _disposed = false;
  int _revision = 0;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  Future<void> selectScope(ExportScope next) {
    scope = next;
    scopeCount = null;
    notifyListeners();
    return refreshCount();
  }

  Future<void> refreshCount() async {
    final revision = ++_revision;

    final diaries = await service.resolve(scope);
    if (!_disposed && revision == _revision) {
      scopeCount = diaries.length;
      notifyListeners();
    }
  }

  void update(ExportSettings next) {
    settings = next;
    notifyListeners();
    MoodiaryKVs.exportSettings.set(next.encode());
  }

  ExportCommon get common => settings.common;

  LayoutExportOptions get layout =>
      format == .pdf ? settings.pdf : settings.docx;

  void updateNameTemplate(String value) =>
      update(settings.copyWith(common: common.copyWith(nameTemplate: value)));

  void updateFontName(String value, {required bool eastAsia}) => updateLayout(
    eastAsia
        ? layout.copyWith(eastAsiaFont: value)
        : layout.copyWith(asciiFont: value),
  );

  void updateLayout(LayoutExportOptions next) => update(
    format == .pdf
        ? settings.copyWith(pdf: next)
        : settings.copyWith(docx: next),
  );

  bool get isImage => format == ExportFormat.image;

  bool get needsFont => format == .pdf && settings.pdf.eastAsiaFont.isEmpty;
  ExportScope? get previewScope =>
      isImage && !running && (scopeCount ?? 0) > 0 ? scope : null;

  String? progressLabel() {
    final p = progress;
    return p == null || p.total <= 0 ? null : '${p.done} / ${p.total}';
  }

  void cancelRun() => _cancel?.cancel();

  Future<void> run({
    required Translations l10n,
    required MoodPalette palette,
    required AppSettings? appSettings,
    required Brightness brightness,
    required VoidCallback? Function() register,
    required Future<void> Function(ExportOutcome, bool Function()) deliver,
  }) async {
    if (running || _disposed) return;
    await press.FastPress.ensureInitialized();
    if (running || _disposed) return;
    final token = press.CancelToken();
    running = true;
    _cancel = token;
    progress = const ExportProgress(.converting, 0, 1);
    notifyListeners();
    VoidCallback? finish;
    try {
      finish = register();
      final outcome = await service.run(
        palette: palette,
        cancel: token,
        format: format,
        scope: scope,
        settings: settings,
        imageStyle: isImage
            ? ImageCardStyle.resolve(
                settings: appSettings!,
                brightness: settings.image.brightness,
                fallback: brightness,
                widthDp: settings.image.widthDp,
                watermark: settings.image.watermark,
              )
            : null,
        videoLabel: l10n.common.video,
        audioLabel: l10n.common.audio,
        attachmentLabel: l10n.export.mediaAttachment,
        onProgress: (progress) {
          if (!_disposed) {
            this.progress = progress;
            notifyListeners();
          }
        },
      );

      if (!_disposed) await deliver(outcome, token.isCancelled);
    } finally {
      finish?.call();
      token.dispose();
      running = false;
      _cancel = null;
      progress = null;
      if (!_disposed) notifyListeners();
    }
  }
}
