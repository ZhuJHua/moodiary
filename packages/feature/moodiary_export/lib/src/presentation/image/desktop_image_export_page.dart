import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';

import '../../data/export_scope.dart';
import '../../data/export_service.dart';
import '../export/desktop_export_files.dart';
import 'card_style.dart';
import 'image_export_controller.dart';
import 'image_export_preview.dart';

class DesktopImageExportPage extends ConsumerStatefulWidget {
  const DesktopImageExportPage.sample({
    super.key,
    required this.scope,
    required this.files,
  });
  final ExportScope scope;
  final DesktopExportFiles files;

  @override
  ConsumerState<DesktopImageExportPage> createState() =>
      _DesktopImageExportPageState();
}

class _DesktopImageExportPageState
    extends ConsumerState<DesktopImageExportPage> {
  late final controller = ImageExportController(
    ref.read(exportServiceProvider),
    scope: widget.scope,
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

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return DesktopSettingsPage(
      title: l10n.share.previewSampleTitle,
      parents: [l10n.export.pageTitle, l10n.export.titleImage],
      action: MIconButton(
        onPressed: _busy ? null : _toggleBrightness,
        tooltip: l10n.app.settingsAppearance,
        icon: Icon(
          controller.effectiveBrightness(context.theme.brightness) ==
                  Brightness.dark
              ? LucideIcons.sun
              : LucideIcons.moon,
        ),
      ),
      footer: DesktopSettingsFooter(
        actions: [
          MButton(
            label: l10n.common.save,
            busy: _busy,
            onPressed: controller.bands.isEmpty
                ? null
                : () =>
                      _deliver((path, l10n) => widget.files.save([path], l10n)),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(32, 12, 32, 28),
        child: imageExportPreview(context, controller),
      ),
    );
  }
}
