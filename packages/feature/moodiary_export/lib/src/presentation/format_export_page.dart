import 'dart:io';

import 'package:fast_press/fast_press.dart' as press;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/desktop.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:share_plus/share_plus.dart';

import '../data/export_options.dart';
import '../data/export_scope.dart';
import '../data/export_service.dart';
import 'desktop_export_footer.dart';
import 'desktop_files.dart';
import 'export_page.dart';
import 'export_warnings.dart';
import 'image_card/card_style.dart';
import 'image_export_page.dart';
import 'pdf_font_page.dart';
import 'scope_picker_page.dart';

part 'desktop_format_export_page.dart';

class FormatExportPage extends ConsumerStatefulWidget {
  final ExportFormat format;

  final ExportScope? lockedScope;

  const FormatExportPage({super.key, required this.format, this.lockedScope});

  factory FormatExportPage.fromRoute(GoRouterState state) =>
      FormatExportPage(format: .byId(state.params['format'] as String));

  @override
  ConsumerState<FormatExportPage> createState() => _FormatExportPageState();
}

class _FormatExportPageState extends ConsumerState<FormatExportPage> {
  late ExportSettings _settings = .decode(
    MoodiaryKVs.exportSettings.get() ?? '',
  );

  late ExportScope _scope = widget.lockedScope ?? const AllDiariesScope();
  int? _scopeCount;
  bool _running = false;
  ExportProgress? _progress;
  press.CancelToken? _cancel;

  @override
  void initState() {
    super.initState();
    _refreshCount();
  }

  Future<void> _refreshCount() async {
    final scope = _scope;
    final diaries = await ref.read(exportServiceProvider).resolve(scope);
    if (mounted && identical(scope, _scope)) {
      setState(() => _scopeCount = diaries.length);
    }
  }

  void _update(ExportSettings next) {
    setState(() => _settings = next);
    MoodiaryKVs.exportSettings.set(next.encode());
  }

  ExportCommon get _common => _settings.common;

  LayoutExportOptions get _layout =>
      widget.format == .pdf ? _settings.pdf : _settings.docx;

  void _updateLayout(LayoutExportOptions next) => _update(
    widget.format == .pdf
        ? _settings.copyWith(pdf: next)
        : _settings.copyWith(docx: next),
  );

  String _titleOf(Translations l10n) => switch (widget.format) {
    .markdown => l10n.export.titleMarkdown,
    .docx => l10n.export.titleDocx,
    .pdf => l10n.export.titlePdf,
    .image => l10n.export.titleImage,
  };

  bool get _isImage => widget.format == ExportFormat.image;

  static const List<Brightness?> _brightnessValues = [
    null,
    Brightness.light,
    Brightness.dark,
  ];
  static const List<(double, int)> _imageSizeCombos = [
    (360.0, 2),
    (360.0, 3),
    (480.0, 2),
    (480.0, 3),
  ];
  static const List<double> _fontSizes = [9.0, 10.0, 11.0, 12.0, 14.0, 16.0];
  static const List<double> _lineSpacings = [1.0, 1.15, 1.5, 1.75, 2.0];

  @override
  Widget build(BuildContext context) {
    return MScaffold(
      appBar: MAppBar(title: Text(_titleOf(context.l10n))),
      body: Padding(
        padding: const .symmetric(horizontal: 8),
        child: CustomScrollView(
          slivers: [
            if (widget.lockedScope == null) _scopeSection(),
            _contentSection(),
            if (_isImage) _imageSection(),
            if (widget.format == .docx || widget.format == .pdf)
              _layoutSection(),
            const SliverToBoxAdapter(child: SizedBox(height: 16)),
          ],
        ),
      ),
      bottomBar: _actionBar(),
    );
  }

  Widget _scopeSection({bool desktop = false}) {
    final l10n = context.l10n;
    final theme = context.theme;
    return MSliverSettingGroup(
      first: desktop,
      title: l10n.export.sectionScope,
      children: [
        MListTile(
          title: l10n.export.selectDiaries,
          subtitle: _scopeLabel(l10n),
          leading: const Icon(LucideIcons.calendarRange),
          trailing: Row(
            mainAxisSize: .min,
            children: [
              Text(
                _scopeCount == null
                    ? l10n.export.counting
                    : l10n.export.entryCount(count: _scopeCount!),
                style: theme.typography.bodySmall.textMuted,
              ),
              const Icon(LucideIcons.chevronRight),
            ],
          ),
          onTap: _pickScope,
        ),
        MListTile.switchTile(
          value: _common.merge,
          title: _isImage
              ? l10n.export.imageMerge
              : l10n.export.mergeIntoOneFile,
          subtitle: _isImage
              ? l10n.export.imageMergeSubtitle
              : l10n.export.mergeSubtitle,
          leading: const Icon(LucideIcons.package),
          onChanged: (v) =>
              _update(_settings.copyWith(common: _common.copyWith(merge: v))),
        ),
        if (!_common.merge)
          MListTile(
            title: l10n.common.fileName,
            subtitle: _common.nameTemplate,
            leading: const Icon(LucideIcons.type),
            trailing: const Icon(LucideIcons.chevronRight),
            onTap: _editNameTemplate,
          ),
      ],
    );
  }

  Future<void> _pickScope() async {
    final picked = await Navigator.of(context).push<ExportScope>(
      MPageRoute(
        builder: (_) => widget is DesktopFormatExportPage
            ? DesktopScopePickerPage(
                initial: _scope,
                parent: _titleOf(context.l10n),
              )
            : ScopePickerPage(initial: _scope),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _scope = picked;
      _scopeCount = null;
    });
    await _refreshCount();
  }

  Future<void> _editNameTemplate() async {
    final l10n = context.l10n;
    final value = await MAlert.prompt(
      context,
      title: l10n.export.fileNameTemplate,
      message: l10n.export.fileNameTemplateHint(
        date: '{date}',
        title: '{title}',
        id: '{id}',
      ),
      initialValue: _common.nameTemplate,
      validator: (v) => v.trim().isEmpty ? l10n.export.templateEmpty : null,
    );
    if (value == null) return;
    _update(_settings.copyWith(common: _common.copyWith(nameTemplate: value)));
  }

  Widget _contentSection() {
    final l10n = context.l10n;
    return MSliverSettingGroup(
      title: l10n.export.sectionContent,
      children: [
        MListTile.switchTile(
          value: _common.includeMeta,
          title: l10n.export.includeMeta,
          leading: const Icon(LucideIcons.info),
          onChanged: (v) => _update(
            _settings.copyWith(common: _common.copyWith(includeMeta: v)),
          ),
        ),
        MListTile.switchTile(
          value: _common.includePosition,
          title: l10n.export.includePosition,
          subtitle: l10n.export.includePositionSubtitle,
          leading: const Icon(LucideIcons.mapPin),
          onChanged: (v) => _update(
            _settings.copyWith(common: _common.copyWith(includePosition: v)),
          ),
        ),
        MListTile.select<ExportMediaPolicy>(
          title: l10n.common.media,
          leading: const Icon(LucideIcons.image),
          value: _common.media,
          options: [
            for (final policy in ExportMediaPolicy.values)
              MSelectOption(value: policy, label: _mediaLabel(l10n, policy)),
          ],
          onChanged: (picked) => _update(
            _settings.copyWith(common: _common.copyWith(media: picked)),
          ),
        ),
      ],
    );
  }

  static String _mediaLabel(Translations l10n, ExportMediaPolicy policy) =>
      switch (policy) {
        .embed => l10n.export.mediaEmbed,
        .placeholder => l10n.export.mediaPlaceholder,
        .none => l10n.export.mediaNone,
      };

  String _scopeLabel(Translations l10n) {
    final detail = _scope.detail;
    return switch (_scope.kind) {
      .all => l10n.export.scopeAll,
      .category => detail ?? l10n.export.scopeByCategory,
      .dateRange => detail ?? l10n.export.scopeByDate,
      .picked => l10n.export.scopePickedLabel(count: _scopeCount ?? 0),
    };
  }

  Widget _imageSection() {
    final l10n = context.l10n;
    final image = _settings.image;
    return MSliverSettingGroup(
      title: l10n.export.sectionImage,
      children: [
        MListTile.select<Brightness?>(
          title: l10n.export.imageBrightness,
          leading: const Icon(LucideIcons.sunMoon),
          value: image.brightness,
          options: [
            for (final value in _brightnessValues)
              MSelectOption(value: value, label: _brightnessLabel(l10n, value)),
          ],
          onChanged: (picked) => _update(
            _settings.copyWith(image: image.copyWith(brightness: picked)),
          ),
        ),
        MListTile.select<(double, int)>(
          title: l10n.export.imageSize,
          leading: const Icon(LucideIcons.ruler),
          value: (image.widthDp, image.scale),
          placeholder: l10n.export.imageSizeValue(
            width: image.widthDp.toStringAsFixed(0),
            scale: image.scale,
            pixels: (image.widthDp * image.scale).round(),
          ),
          options: [
            for (final combo in _imageSizeCombos)
              MSelectOption(
                value: combo,
                label: l10n.export.imageSizeValue(
                  width: combo.$1.toStringAsFixed(0),
                  scale: combo.$2,
                  pixels: (combo.$1 * combo.$2).round(),
                ),
              ),
          ],
          onChanged: (picked) => _update(
            _settings.copyWith(
              image: image.copyWith(widthDp: picked.$1, scale: picked.$2),
            ),
          ),
        ),
        MListTile.switchTile(
          value: image.watermark,
          title: l10n.export.imageWatermark,
          leading: const Icon(LucideIcons.bookOpen),
          onChanged: (v) =>
              _update(_settings.copyWith(image: image.copyWith(watermark: v))),
        ),
      ],
    );
  }

  static String _brightnessLabel(Translations l10n, Brightness? value) =>
      switch (value) {
        null => l10n.export.imageBrightnessSystem,
        Brightness.light => l10n.export.imageBrightnessLight,
        Brightness.dark => l10n.export.imageBrightnessDark,
      };

  Widget _layoutSection() {
    final l10n = context.l10n;
    final layout = _layout;
    final isPdf = widget.format == .pdf;

    return MSliverSettingGroup(
      title: l10n.export.sectionLayout,
      children: [
        MListTile(
          title: isPdf ? l10n.export.font : l10n.export.eastAsiaFont,
          subtitle: isPdf && layout.eastAsiaFont.isEmpty
              ? l10n.export.noFontSelected
              : layout.eastAsiaFont,
          leading: const Icon(LucideIcons.type),
          trailing: const Icon(LucideIcons.chevronRight),
          onTap: isPdf ? _pickPdfFont : () => _editFontName(eastAsia: true),
        ),
        if (!isPdf)
          MListTile(
            title: l10n.export.asciiFont,
            subtitle: layout.asciiFont,
            leading: const Icon(LucideIcons.type),
            trailing: const Icon(LucideIcons.chevronRight),
            onTap: () => _editFontName(eastAsia: false),
          ),
        if (isPdf && widget is DesktopFormatExportPage)
          MListTile(
            title: l10n.export.layoutOptions,
            subtitle: [
              l10n.export.fontSizeValue(
                size: layout.fontSizePt.toStringAsFixed(0),
              ),
              l10n.export.lineSpacingValue(
                value: layout.lineSpacing.toStringAsFixed(2),
              ),
              layout.paper.label,
            ].join(' · '),
            trailing: const Icon(LucideIcons.chevronRight),
            onTap: () => _showLayout(context),
          )
        else
          ..._layoutControls(l10n, layout, _updateLayout),
      ],
    );
  }

  void _showLayout(BuildContext context) {
    var draft = _layout;
    MSheet.show<void>(
      context,
      width: 440,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) => MSheetScaffold<void>(
          title: ctx.l10n.export.layoutOptions,
          actions: [
            MAction(label: ctx.l10n.common.cancel, role: .cancel),
            MAction(
              label: ctx.l10n.common.ok,
              role: .confirm,
              isPrimary: true,
              onPressed: () {
                if (mounted) _updateLayout(draft);
                Navigator.of(ctx).pop();
              },
            ),
          ],
          child: MListGroup(
            children: _layoutControls(
              ctx.l10n,
              draft,
              (value) => refresh(() => draft = value),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _layoutControls(
    Translations l10n,
    LayoutExportOptions layout,
    ValueChanged<LayoutExportOptions> update,
  ) => [
    MListTile.select<double>(
      title: l10n.export.fontSize,
      leading: const Icon(LucideIcons.aLargeSmall),
      value: layout.fontSizePt,
      placeholder: l10n.export.fontSizeValue(
        size: layout.fontSizePt.toStringAsFixed(0),
      ),
      options: [
        for (final size in _fontSizes)
          MSelectOption(
            value: size,
            label: l10n.export.fontSizeValue(size: size.toStringAsFixed(0)),
          ),
      ],
      onChanged: (picked) => update(layout.copyWith(fontSizePt: picked)),
    ),
    MListTile.select<double>(
      title: l10n.export.lineSpacing,
      leading: const Icon(LucideIcons.alignJustify),
      value: layout.lineSpacing,
      placeholder: l10n.export.lineSpacingValue(
        value: layout.lineSpacing.toStringAsFixed(2),
      ),
      options: [
        for (final spacing in _lineSpacings)
          MSelectOption(
            value: spacing,
            label: l10n.export.lineSpacingValue(
              value: spacing.toStringAsFixed(2),
            ),
          ),
      ],
      onChanged: (picked) => update(layout.copyWith(lineSpacing: picked)),
    ),
    MListTile.switchTile(
      value: layout.firstLineIndent,
      title: l10n.export.firstLineIndent,
      leading: const Icon(LucideIcons.indentIncrease),
      onChanged: (v) => update(layout.copyWith(firstLineIndent: v)),
    ),
    MListTile.select<ExportPaper>(
      title: l10n.export.paper,
      leading: const Icon(LucideIcons.layoutTemplate),
      value: layout.paper,
      options: [
        for (final paper in ExportPaper.values)
          MSelectOption(value: paper, label: paper.label),
      ],
      onChanged: (picked) => update(layout.copyWith(paper: picked)),
    ),
  ];
  Future<void> _editFontName({required bool eastAsia}) async {
    final l10n = context.l10n;
    final value = await MAlert.prompt(
      context,
      title: eastAsia ? l10n.export.eastAsiaFont : l10n.export.asciiFont,
      message: l10n.export.fontNameHint,
      initialValue: eastAsia ? _layout.eastAsiaFont : _layout.asciiFont,
      validator: (v) => v.trim().isEmpty ? l10n.export.fontNameEmpty : null,
    );
    if (value == null) return;
    _updateLayout(
      eastAsia
          ? _layout.copyWith(eastAsiaFont: value)
          : _layout.copyWith(asciiFont: value),
    );
  }

  Future<void> _pickPdfFont() async {
    final picked = await Navigator.of(context).push<String>(
      MPageRoute(
        builder: (_) => widget is DesktopFormatExportPage
            ? DesktopPdfFontPage(selected: _settings.pdf.eastAsiaFont)
            : PdfFontPage(selected: _settings.pdf.eastAsiaFont),
      ),
    );
    if (picked == null || !mounted) return;
    _update(
      _settings.copyWith(pdf: _settings.pdf.copyWith(eastAsiaFont: picked)),
    );
  }

  Widget _actionBar() {
    final l10n = context.l10n;
    final count = _scopeCount;
    final blocked = _pdfBlockedReason();
    return SafeArea(
      minimum: const .fromLTRB(16, 8, 16, 12),
      child: Column(
        mainAxisSize: .min,
        crossAxisAlignment: .stretch,
        children: [
          if (blocked != null)
            Padding(
              padding: const .only(bottom: 8),
              child: Text(
                blocked,
                textAlign: .center,
                style: context.theme.typography.bodySmall.dangerText,
              ),
            ),
          if (_running && _progress != null) _progressBar(_progress!, l10n),
          Row(
            children: [
              if (_isImage) ...[
                Expanded(
                  child: SizedBox(
                    height: 52,
                    child: MButton(
                      variant: .tonal,
                      label: l10n.export.previewSample,
                      onPressed: _running || count == null || count == 0
                          ? null
                          : _previewSample,
                      icon: const Icon(LucideIcons.eye, size: 18),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: SizedBox(
                  height: 52,
                  child: MButton(
                    label: _running
                        ? l10n.common.cancel
                        : (count == null
                              ? l10n.export.counting
                              : (count == 0
                                    ? l10n.export.scopeEmpty
                                    : l10n.export.runButton(count: count))),
                    onPressed: _running
                        ? _cancelRun
                        : ((count == null || count == 0 || blocked != null)
                              ? null
                              : _run),
                    icon: _running
                        ? const MSpinner(size: MSpinner.sm)
                        : const Icon(LucideIcons.download, size: 18),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _progressBar(ExportProgress progress, Translations l10n) {
    final label = switch (progress.phase) {
      .converting => l10n.export.progressConverting(
        done: progress.done,
        total: progress.total,
      ),
      .writing when progress.total == 0 => l10n.export.progressWriting,
      .writing => l10n.export.progressWritingCount(
        done: progress.done,
        total: progress.total,
      ),
      .serializing => l10n.export.progressSerializing,
    };
    return Padding(
      padding: const .only(bottom: 10),
      child: Column(
        crossAxisAlignment: .stretch,
        children: [
          Text(
            label,
            textAlign: .center,
            style: context.theme.typography.bodySmall.textMuted,
          ),
          const SizedBox(height: 6),
          MProgressBar(
            value: progress.total == 0 ? null : progress.done / progress.total,
          ),
        ],
      ),
    );
  }

  String? _pdfBlockedReason() {
    if (widget.format != .pdf) return null;
    if (_settings.pdf.eastAsiaFont.isEmpty) {
      return context.l10n.export.pickFontFirst;
    }
    return null;
  }

  void _cancelRun() => _cancel?.cancel();

  Future<void> _run() async {
    final l10n = context.l10n;
    if (_running) return;
    try {
      await press.FastPress.ensureInitialized();
    } catch (error) {
      toast.error(message: l10n.export.failed(error: '$error'));
      return;
    }
    if (!mounted || _running) return;
    final token = press.CancelToken();
    setState(() {
      _running = true;
      _cancel = token;
      _progress = const ExportProgress(.converting, 0, 1);
    });
    final finish = TransferScope.begin(
      context,
      .export,
      cancel: _cancelRun,
      progress: () {
        final p = _progress;
        return p == null || p.total <= 0 ? null : '${p.done} / ${p.total}';
      },
    );
    try {
      final outcome = await ref
          .read(exportServiceProvider)
          .run(
            palette: MoodPalette.of(context),
            cancel: token,
            format: widget.format,
            scope: _scope,
            settings: _settings,
            imageStyle: _isImage ? _imageStyle() : null,
            videoLabel: l10n.common.video,
            audioLabel: l10n.common.audio,
            attachmentLabel: l10n.export.mediaAttachment,
            onProgress: (progress) {
              if (mounted) setState(() => _progress = progress);
            },
          );
      if (mounted) await _reportAndShare(outcome, l10n, token);
    } on ExportException catch (e) {
      toast.error(
        message: switch (e.error) {
          .emptyScope => l10n.export.scopeEmpty,
          .cancelled => l10n.export.cancelled,
        },
      );
    } catch (e) {
      toast.error(message: l10n.export.failed(error: '$e'));
    } finally {
      finish?.call();
      token.dispose();
      if (mounted) {
        setState(() {
          _running = false;
          _cancel = null;
          _progress = null;
        });
      }
    }
  }

  ImageCardStyle _imageStyle() => ImageCardStyle.resolve(
    settings: ref.read(appSettingsControllerProvider),
    brightness: _settings.image.brightness,
    fallback: context.theme.brightness,
    widthDp: _settings.image.widthDp,
    watermark: _settings.image.watermark,
  );

  Future<void> _previewSample() async {
    await Navigator.of(context).push<void>(
      MPageRoute(builder: (_) => ImageExportPage.sample(scope: _scope)),
    );
  }

  Future<void> _reportAndShare(
    ExportOutcome outcome,
    Translations l10n,
    press.CancelToken token,
  ) async {
    final notes = outcome.warnings(l10n, _scope);
    if (notes.isNotEmpty && mounted) {
      await MAlert.notice(
        context,
        title: l10n.export.partialTitle,
        message: notes.join('\n'),
      );
    }
    if (!mounted) return;
    if (widget case DesktopFormatExportPage(:final files)) {
      await files.save(
        outcome.images.isEmpty ? [outcome.path] : outcome.images,
        l10n,
        isCancelled: token.isCancelled,
      );
      return;
    }
    if (outcome.images.isNotEmpty && mounted) {
      await _deliverImages(outcome.images, l10n);
      return;
    }
    await shareExported(outcome.path, l10n);
  }

  Future<void> _deliverImages(List<String> images, Translations l10n) async {
    List<String> alive() =>
        images.where((path) => File(path).existsSync()).toList();
    if (alive().isEmpty) {
      toast.error(message: l10n.export.artifactMissing);
      return;
    }

    final choice = await MAlert.show<int>(
      context,
      title: l10n.export.generated,
      icon: LucideIcons.image,
      showCloseButton: true,
      actions: [
        MAction(value: 0, label: l10n.share.saveToAlbum),
        MAction(value: 1, label: l10n.share.share, isPrimary: true),
      ],
    );
    if (choice == null) return;

    final files = alive();
    if (files.isEmpty) {
      toast.error(message: l10n.export.artifactMissing);
      return;
    }

    if (choice == 1) {
      await SharePlus.instance.share(
        ShareParams(
          files: [for (final path in files) XFile(path, mimeType: 'image/png')],
          text: l10n.share.subject,
        ),
      );
      return;
    }
    var saved = 0;
    for (final path in files) {
      if (await MediaManager.saveToGallery(path: path, type: .image)) saved++;
    }
    if (saved == 0) {
      toast.error(message: l10n.share.saveToAlbumFailed);
    } else if (saved == 1) {
      toast.success(message: l10n.share.savedToAlbum);
    } else {
      toast.success(message: l10n.share.savedToAlbumCount(count: saved));
    }
  }
}
