import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../data/export_scope.dart';
import '../../data/export_service.dart';
import 'card_style.dart';
import 'image_export_controller.dart';
import 'image_export_preview.dart';

class MobileImageExportPage extends ConsumerStatefulWidget {
  final String? diaryId;

  final ExportScope? scope;

  const MobileImageExportPage({super.key, this.diaryId}) : scope = null;

  factory MobileImageExportPage.fromRoute(GoRouterState state) =>
      MobileImageExportPage(diaryId: state.params['diary_id'] as String?);

  const MobileImageExportPage.sample({
    super.key,
    required ExportScope this.scope,
  }) : diaryId = null;

  bool get isSample => scope != null;

  @override
  ConsumerState<MobileImageExportPage> createState() =>
      _MobileImageExportPageState();
}

class _MobileImageExportPageState extends ConsumerState<MobileImageExportPage> {
  late final controller = ImageExportController(
    ref.read(exportServiceProvider),
    scope: widget.scope,
    diaryId: widget.diaryId,
    repository: widget.isSample ? null : ref.read(diaryRepositoryProvider),
  )..addListener(_refresh);

  void _refresh() => setState(() {});

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _render();
    });
  }

  ImageCardStyle _style() => controller.style(
    ref.read(appSettingsControllerProvider),
    context.theme.brightness,
  );

  void _toggleBrightness() {
    controller.toggleBrightness(context.theme.brightness);
    _render();
  }

  Future<void> _render() => controller.render(
    devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
    palette: MoodPalette.of(context),
    style: _style(),
  );

  Future<void> _deliver(
    Future<void> Function(String, Translations) save,
  ) async {
    final l10n = context.l10n;
    final finish = TransferScope.begin(context, .export);
    setState(() => _busy = true);
    try {
      final path = await controller.composeFile(
        MoodPalette.of(context),
        _style(),
      );
      if (path == null) {
        toast.error(message: l10n.export.artifactMissing);
        return;
      }
      await save(path, l10n);
    } catch (e) {
      toast.error(message: l10n.share.renderFailed(error: '$e'));
    } finally {
      finish?.call();
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveToAlbum() => _deliver((path, l10n) async {
    final ok = await MediaManager.saveToGallery(path: path, type: .image);
    if (ok) {
      toast.success(message: l10n.share.savedToAlbum);
    } else {
      toast.error(message: l10n.share.saveToAlbumFailed);
    }
  });

  Future<void> _share() => _deliver((path, l10n) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(path, mimeType: 'image/png')],
        text: l10n.share.subject,
      ),
    );
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return MScaffold(
      appBar: MAppBar(
        title: Text(
          widget.isSample
              ? l10n.share.previewSampleTitle
              : l10n.share.previewTitle,
        ),
        actions: [
          MIconButton(
            onPressed: _busy ? null : _toggleBrightness,
            tooltip: l10n.app.settingsAppearance,
            icon: Icon(
              controller.effectiveBrightness(context.theme.brightness) ==
                      Brightness.dark
                  ? LucideIcons.sun
                  : LucideIcons.moon,
            ),
          ),
        ],
      ),
      body: imageExportPreview(context, controller),
      bottomBar: SafeArea(
        minimum: const .fromLTRB(16, 12, 16, 20),
        child: Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 52,
                child: MButton(
                  variant: .neutral,
                  label: l10n.share.saveToAlbum,
                  onPressed: controller.bands.isEmpty || _busy
                      ? null
                      : _saveToAlbum,
                  icon: const Icon(LucideIcons.image, size: 18),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: SizedBox(
                height: 52,
                child: MButton(
                  label: l10n.share.share,
                  busy: _busy,
                  onPressed: controller.bands.isEmpty ? null : _share,
                  icon: const Icon(LucideIcons.share2, size: 18),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
