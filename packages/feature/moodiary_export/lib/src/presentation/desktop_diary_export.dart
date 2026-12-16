import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_content/moodiary_content.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:path/path.dart' as p;

import '../data/export_doc.dart';
import '../data/export_options.dart';
import '../data/export_scope.dart';
import '../data/export_service.dart';
import '../data/image_composer.dart';
import '../data/markdown_writer.dart';
import 'export_warnings.dart';
import 'image_card/card_style.dart';
import 'pdf_font_page.dart';

class DesktopDiaryExport extends ConsumerStatefulWidget {
  const DesktopDiaryExport({
    super.key,
    required this.ids,
    required this.canDeliver,
    required this.copyImage,
    required this.saveFile,
  });
  final Set<String> ids;
  final bool Function() canDeliver;
  final bool Function(String path) copyImage;
  final Future<bool> Function(
    String path,
    String name,
    bool Function() canDeliver,
  )
  saveFile;

  @override
  ConsumerState<DesktopDiaryExport> createState() => _DesktopDiaryExportState();
}

class _DesktopDiaryExportState extends ConsumerState<DesktopDiaryExport> {
  late final _defaults = ExportSettings.decode(
    MoodiaryKVs.exportSettings.get() ?? '',
  );
  late bool location = _defaults.common.includePosition;
  late bool watermark = _defaults.image.watermark;
  late Brightness? brightness = _defaults.image.brightness;
  late String font = _defaults.pdf.eastAsiaFont;
  ExportFormat format = .image;
  bool busy = false;
  late final _scope = PickedScope(widget.ids);
  ExportDoc? sample;
  int? wordCount;
  String title = '', body = '', markdownSource = '';
  Object? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final service = ref.read(exportServiceProvider);
      final ordered = await service.resolve(_scope);
      if (!mounted) return;
      if (ordered.isEmpty) throw const ExportException(.emptyScope);
      final diaries = [ordered.first];
      final docs = await service.previewDocs(diaries, includePosition: true);
      if (!mounted) return;
      final markdown =
          _defaults.common.includePosition || docs.single.place == null
          ? docs.single
          : (await service.previewDocs(diaries, includePosition: false)).single;
      if (!mounted) return;
      setState(() {
        sample = docs.single;
        if (widget.ids.length == 1) {
          wordCount = TiptapContent.countCharacters(diaries.single.contentText);
        }
        markdownSource = MarkdownWriter.write(
          markdown,
          MarkdownOptions(
            media: _defaults.common.media,
            includeMetaLine: _defaults.common.includeMeta,
          ),
        );
        body = MediaMarkup.body(diaries.single.contentText).trim();
        final heading = TiptapContent.extractLeadHeading(
          diaries.single.content,
        );
        title = heading.isEmpty ? body.split('\n').first : heading;
      });
    } catch (e) {
      if (mounted) setState(() => error = e);
    }
  }

  ExportSettings get settings => _defaults.copyWith(
    common: _defaults.common.copyWith(
      merge: true,
      includeMeta: format == .image || _defaults.common.includeMeta,
      includePosition: format == .image
          ? location
          : _defaults.common.includePosition,
    ),
    image: _defaults.image.copyWith(
      brightness: brightness,
      watermark: watermark,
    ),
    pdf: _defaults.pdf.copyWith(eastAsiaFont: font),
  );

  ImageCardStyle _style() => ImageCardStyle.resolve(
    settings: ref.read(appSettingsControllerProvider),
    brightness: brightness,
    fallback: context.theme.brightness,
    widthDp: settings.image.widthDp,
    watermark: watermark,
    includeWeather: location,
    wordCount: wordCount,
  );

  Future<void> _pickFont() async {
    final picked = await MSheet.show<String>(
      context,
      height: 520,
      builder: (context) => Stack(
        children: [
          DesktopPdfFontPage(selected: font, standalone: true),
          PositionedDirectional(
            top: 12,
            end: 16,
            child: MIconButton(
              icon: const Icon(LucideIcons.x),
              tooltip: context.l10n.common.close,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
        ],
      ),
    );
    if (mounted && picked != null) setState(() => font = picked);
  }

  Future<void> _export({bool copy = false}) async {
    if (busy) return;
    if (format == .pdf && font.isEmpty) {
      await _pickFont();
      if (!mounted || font.isEmpty) return;
    }
    final t = context.l10n;
    var cancelled = false;
    Future<bool>? saving;
    bool canDeliver() => !cancelled && mounted && widget.canDeliver();
    final finish = TransferScope.begin(
      context,
      .export,
      cancel: () async {
        cancelled = true;
        // The save future settles only after its staging handles and files are gone.
        await saving;
      },
    );
    setState(() => busy = true);
    try {
      final result = await ref
          .read(exportServiceProvider)
          .run(
            format: format,
            scope: _scope,
            settings: settings,
            videoLabel: t.common.video,
            audioLabel: t.common.audio,
            attachmentLabel: t.export.mediaAttachment,
            palette: MoodPalette.of(context),
            imageStyle: format == .image ? _style() : null,
          );
      if (!mounted || !canDeliver()) return;
      final notes = result.warnings(t, _scope);
      if (notes.isNotEmpty) {
        final proceed = await MAlert.confirm(
          context,
          title: t.export.partialTitle,
          message: notes.join('\n'),
          confirmLabel: copy ? t.media.copyImage : t.desktop.saveFile,
        );
        if (!proceed || !canDeliver()) return;
      }
      if (copy) {
        if (widget.copyImage(result.path)) {
          toast.success(message: t.common.copied);
        } else {
          toast.error(message: t.media.copyFailed);
        }
      } else {
        saving = widget.saveFile(
          result.path,
          p.basename(result.path),
          canDeliver,
        );
        if (await saving && canDeliver()) toast.success(message: t.diary.saved);
      }
    } on ExportException catch (e) {
      if (!canDeliver()) return;
      toast.error(
        message: e.error == .emptyScope
            ? t.export.scopeEmpty
            : t.export.cancelled,
      );
    } catch (e) {
      if (!canDeliver()) return;
      toast.error(message: t.export.failed(error: '$e'));
    } finally {
      finish?.call();
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final theme = context.theme;
    final type = theme.typography;
    final single = widget.ids.length == 1;
    final time = sample?.time;
    final caption = time == null
        ? ''
        : [
            if (title.isNotEmpty) title,
            '${time.year}/${time.month}/${time.day}',
          ].join(' · ');
    void close() {
      if (!busy) Navigator.of(context).maybePop();
    }

    return PopScope(
      canPop: !busy,
      child: CallbackShortcuts(
        bindings: {const SingleActivator(LogicalKeyboardKey.escape): close},
        child: Focus(
          autofocus: true,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              spacing: 18,
              children: [
                Row(
                  spacing: 12,
                  children: [
                    Icon(
                      LucideIcons.share,
                      size: 32,
                      color: theme.colors.textMuted,
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: .start,
                        children: [
                          Text(
                            single
                                ? t.share.sheetTitle
                                : t.desktop.selectedEntries(
                                    count: widget.ids.length,
                                  ),
                            style: type.titleLarge.emphasized.text,
                          ),
                          Text(
                            single ? caption : t.desktop.batchPreview,
                            maxLines: 1,
                            overflow: .ellipsis,
                            style: type.bodySmall.textMuted,
                          ),
                        ],
                      ),
                    ),
                    MIconButton(
                      icon: const Icon(LucideIcons.x),
                      tooltip: t.common.close,
                      onPressed: busy ? null : close,
                    ),
                  ],
                ),
                Expanded(
                  child: Row(
                    crossAxisAlignment: .stretch,
                    spacing: 24,
                    children: [
                      SizedBox(
                        width: 264,
                        child: Column(
                          children: [
                            Expanded(
                              child: ListView(
                                primary: false,
                                padding: EdgeInsets.zero,
                                children: [
                                  Text(
                                    t.editor.toolbar.format,
                                    style: type.bodySmall.emphasized.textMuted,
                                  ),
                                  const SizedBox(height: 6),
                                  _option(
                                    .image,
                                    LucideIcons.image,
                                    '${t.share.optionImage} (PNG)',
                                    t.desktop.pngHint,
                                  ),
                                  _option(
                                    .markdown,
                                    LucideIcons.fileText,
                                    'Markdown',
                                    t.share.optionMarkdownSubtitle,
                                  ),
                                  _option(
                                    .docx,
                                    LucideIcons.fileType,
                                    t.export.formatDocx,
                                    t.share.optionDocxSubtitle,
                                  ),
                                  _option(
                                    .pdf,
                                    LucideIcons.fileType2,
                                    'PDF',
                                    t.share.optionPdfSubtitle,
                                  ),
                                  const SizedBox(height: 16),
                                  if (format == .image) ...[
                                    Text(
                                      t.desktop.imageOptions,
                                      style:
                                          type.bodySmall.emphasized.textMuted,
                                    ),
                                    _setting(
                                      t.desktop.settingsAppearance,
                                      SizedBox(
                                        width: 132,
                                        child: MSegmentedControl<Brightness>(
                                          options: [
                                            MSegmentOption(
                                              value: .light,
                                              label:
                                                  t.export.imageBrightnessLight,
                                            ),
                                            MSegmentOption(
                                              value: .dark,
                                              label:
                                                  t.export.imageBrightnessDark,
                                            ),
                                          ],
                                          selected:
                                              brightness ?? theme.brightness,
                                          onChanged: busy
                                              ? null
                                              : (v) => setState(
                                                  () => brightness = v,
                                                ),
                                        ),
                                      ),
                                    ),
                                    _setting(
                                      t.desktop.locationWeather,
                                      MSwitch(
                                        value: location,
                                        semanticLabel:
                                            t.desktop.locationWeather,
                                        onChanged: busy
                                            ? null
                                            : (v) =>
                                                  setState(() => location = v),
                                      ),
                                    ),
                                    _setting(
                                      t.desktop.watermark,
                                      MSwitch(
                                        value: watermark,
                                        semanticLabel: t.desktop.watermark,
                                        onChanged: busy
                                            ? null
                                            : (v) =>
                                                  setState(() => watermark = v),
                                      ),
                                    ),
                                  ],
                                  if (format == .pdf)
                                    MListTile(
                                      title: t.export.pdfFontPageTitle,
                                      subtitle: font.isEmpty
                                          ? t.export.noFontSelected
                                          : font,
                                      onTap: busy ? null : _pickFont,
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              spacing: 8,
                              children: [
                                if (format == .image)
                                  Expanded(
                                    child: MButton(
                                      label: t.media.copyImage,
                                      variant: .tonal,
                                      onPressed: sample == null || busy
                                          ? null
                                          : () => _export(copy: true),
                                    ),
                                  ),
                                Expanded(
                                  child: MButton(
                                    label: t.desktop.saveFile,
                                    busy: busy,
                                    onPressed: sample == null ? null : _export,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: MClip.circular(
                          radius: theme.containerRadius(.group),
                          child: ColoredBox(
                            color: theme.colors.fillSubtle,
                            child: _preview(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _setting(String label, Widget control) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 42),
    child: Row(
      spacing: 6,
      children: [
        Expanded(
          child: Text(label, style: context.theme.typography.bodyMedium.text),
        ),
        control,
      ],
    ),
  );

  Widget _option(
    ExportFormat value,
    IconData icon,
    String label,
    String subtitle,
  ) {
    final theme = context.theme;
    final selected = value == format;
    return Semantics(
      checked: selected,
      inMutuallyExclusiveGroup: true,
      child: MInkWell(
        semanticButton: false,
        focusIndicator: .inset,
        borderRadius: BorderRadius.circular(MuiRadius.forHeight(56)),
        backgroundColor: selected ? theme.colors.fill : MColors.transparent,
        hoverColor: theme.colors.fillHover,
        pressedColor: theme.colors.fillPressed,
        onTap: busy ? null : () => setState(() => format = value),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            spacing: 10,
            children: [
              Icon(icon, size: 18, color: theme.colors.textMuted),
              Expanded(
                child: Column(
                  crossAxisAlignment: .start,
                  children: [
                    Text(
                      label,
                      style: theme.typography.bodyMedium.emphasized.text,
                    ),
                    Text(subtitle, style: theme.typography.bodySmall.textMuted),
                  ],
                ),
              ),
              MSelectMark(selected: selected),
            ],
          ),
        ),
      ),
    );
  }

  Widget _preview() {
    final doc = sample;
    final t = context.l10n;
    if (error != null) {
      return Center(
        child: Text(
          error is ExportException ? t.share.empty : t.common.loadFailed,
        ),
      );
    }
    if (doc == null) return const Center(child: MSpinner());
    if (format == .image) {
      return _ImagePreview(
        key: ValueKey((
          brightness ?? context.theme.brightness,
          location,
          watermark,
        )),
        doc: doc,
        style: _style(),
        common: settings.common,
      );
    }
    final markdown = format == .markdown;
    final type = context.theme.typography;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: .stretch,
        spacing: 12,
        children: [
          Text(
            '${format.extension.toUpperCase()} · ${t.desktop.contentPreview}',
            style: type.bodySmall.textMuted,
          ),
          Text(
            markdown ? markdownSource : body,
            style: markdown
                ? type.bodySmall.text.copyWith(fontFamily: 'monospace')
                : type.bodyLarge.text,
          ),
        ],
      ),
    );
  }
}

class _ImagePreview extends StatefulWidget {
  const _ImagePreview({
    super.key,
    required this.doc,
    required this.style,
    required this.common,
  });
  final ExportDoc doc;
  final ImageCardStyle style;
  final ExportCommon common;

  @override
  State<_ImagePreview> createState() => _ImagePreviewState();
}

class _ImagePreviewState extends State<_ImagePreview> {
  ImagePreviewBands? preview;
  Object? error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _render();
    });
  }

  Future<void> _render() async {
    try {
      final result = await ImageComposer.renderBands(
        palette: MoodPalette.of(context),
        docs: [widget.doc],
        common: widget.common,
        style: widget.style,
        devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
      );
      if (!mounted) return result.dispose();
      setState(() => preview = result);
    } catch (e) {
      if (mounted) setState(() => error = e);
    }
  }

  @override
  void dispose() {
    preview?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (error != null) {
      return Center(
        child: Text(context.l10n.share.renderFailed(error: '$error')),
      );
    }
    if (preview == null) return const Center(child: MSpinner());
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          for (final band in preview!.bands)
            RawImage(
              image: band,
              width: widget.style.widthDp,
              fit: .fitWidth,
              filterQuality: .medium,
            ),
        ],
      ),
    );
  }
}
