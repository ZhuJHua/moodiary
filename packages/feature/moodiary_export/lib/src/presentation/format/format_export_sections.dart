import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';

import '../../data/export_options.dart';
import '../../data/export_service.dart';
import '../scope/scope_picker_tiles.dart';
import 'format_export_controller.dart';

String exportTitle(Translations l10n, ExportFormat format) => switch (format) {
  .markdown => l10n.export.titleMarkdown,
  .docx => l10n.export.titleDocx,
  .pdf => l10n.export.titlePdf,
  .image => l10n.export.titleImage,
};

class FormatExportSections {
  const FormatExportSections(this.controller);
  final FormatExportController controller;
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

  Future<String?> promptNameTemplate(BuildContext context) {
    final l10n = context.l10n;
    return MAlert.prompt(
      context,
      confirmLabel: l10n.common.save,
      title: l10n.export.fileNameTemplate,
      message: l10n.export.fileNameTemplateHint(
        date: '{date}',
        title: '{title}',
        id: '{id}',
      ),
      initialValue: controller.common.nameTemplate,
      validator: (v) => v.trim().isEmpty ? l10n.export.templateEmpty : null,
    );
  }

  Future<String?> promptFontName(
    BuildContext context, {
    required bool eastAsia,
  }) {
    final l10n = context.l10n;
    return MAlert.prompt(
      context,
      confirmLabel: l10n.common.save,
      title: eastAsia ? l10n.export.eastAsiaFont : l10n.export.asciiFont,
      message: l10n.export.fontNameHint,
      initialValue: eastAsia
          ? controller.layout.eastAsiaFont
          : controller.layout.asciiFont,
      validator: (v) => v.trim().isEmpty ? l10n.export.fontNameEmpty : null,
    );
  }

  Widget scopeSection(
    BuildContext context, {
    required VoidCallback pickScope,
    required VoidCallback editNameTemplate,
    bool first = false,
  }) {
    final l10n = context.l10n;
    final theme = context.theme;
    return MSliverSettingGroup(
      first: first,
      title: l10n.export.sectionScope,
      children: [
        MListTile(
          title: l10n.export.selectDiaries,
          subtitle: _scopeLabel(context),
          leading: const Icon(LucideIcons.calendarRange),
          secondaryTrailing: Text(
            controller.scopeCount == null
                ? l10n.export.counting
                : l10n.export.entryCount(count: controller.scopeCount!),
            style: theme.typography.bodySmall.textMuted,
          ),
          trailing: const Icon(LucideIcons.chevronRight),
          onTap: pickScope,
        ),
        MListTile.switchTile(
          value: controller.common.merge,
          title: controller.isImage
              ? l10n.export.imageMerge
              : l10n.export.mergeIntoOneFile,
          subtitle: controller.isImage
              ? l10n.export.imageMergeSubtitle
              : l10n.export.mergeSubtitle,
          leading: const Icon(LucideIcons.package),
          onChanged: (v) => controller.update(
            controller.settings.copyWith(
              common: controller.common.copyWith(merge: v),
            ),
          ),
        ),
        if (!controller.common.merge)
          MListTile(
            title: l10n.common.fileName,
            subtitle: controller.common.nameTemplate,
            leading: const Icon(LucideIcons.type),
            trailing: const Icon(LucideIcons.chevronRight),
            onTap: editNameTemplate,
          ),
      ],
    );
  }

  Widget contentSection(BuildContext context) {
    final l10n = context.l10n;
    return MSliverSettingGroup(
      title: l10n.export.sectionContent,
      children: [
        MListTile.switchTile(
          value: controller.common.includeMeta,
          title: l10n.export.includeMeta,
          leading: const Icon(LucideIcons.info),
          onChanged: (v) => controller.update(
            controller.settings.copyWith(
              common: controller.common.copyWith(includeMeta: v),
            ),
          ),
        ),
        MListTile.switchTile(
          value: controller.common.includePosition,
          title: l10n.export.includePosition,
          leading: const Icon(LucideIcons.mapPin),
          onChanged: (v) => controller.update(
            controller.settings.copyWith(
              common: controller.common.copyWith(includePosition: v),
            ),
          ),
        ),
        MListTile.select<ExportMediaPolicy>(
          title: l10n.common.media,
          leading: const Icon(LucideIcons.image),
          value: controller.common.media,
          options: [
            for (final policy in ExportMediaPolicy.values)
              MSelectOption(value: policy, label: _mediaLabel(l10n, policy)),
          ],
          onChanged: (picked) => controller.update(
            controller.settings.copyWith(
              common: controller.common.copyWith(media: picked),
            ),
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

  String _scopeLabel(BuildContext context) {
    final l10n = context.l10n;
    final scope = controller.scope;
    if (scope.kind == .picked) {
      return l10n.export.scopePickedLabel(count: controller.scopeCount ?? 0);
    }
    return scopeLabel(context, scope);
  }

  Widget imageSection(BuildContext context) {
    final l10n = context.l10n;
    final image = controller.settings.image;
    return MSliverSettingGroup(
      title: l10n.export.sectionImage,
      children: [
        MListTile.select<Brightness?>(
          title: l10n.app.settingsAppearance,
          leading: const Icon(LucideIcons.sunMoon),
          value: image.brightness,
          options: [
            for (final value in _brightnessValues)
              MSelectOption(value: value, label: _brightnessLabel(l10n, value)),
          ],
          onChanged: (picked) => controller.update(
            controller.settings.copyWith(
              image: image.copyWith(brightness: picked),
            ),
          ),
        ),
        MListTile.select<(double, int)>(
          title: l10n.export.imageSize,
          leading: const Icon(LucideIcons.ruler),
          value: (image.widthDp, image.scale),
          options: [
            for (final (width, scale) in _imageSizeCombos)
              MSelectOption(
                value: (width, scale),
                label: l10n.export.imageSizeValue(
                  width: width.toStringAsFixed(0),
                  scale: scale,
                ),
                subtitle: l10n.export.imagePixelWidth(
                  pixels: (width * scale).round(),
                ),
              ),
          ],
          onChanged: (picked) => controller.update(
            controller.settings.copyWith(
              image: image.copyWith(widthDp: picked.$1, scale: picked.$2),
            ),
          ),
        ),
        MListTile.switchTile(
          value: image.watermark,
          title: l10n.export.imageWatermark,
          leading: const Icon(LucideIcons.bookOpen),
          onChanged: (v) => controller.update(
            controller.settings.copyWith(image: image.copyWith(watermark: v)),
          ),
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

  Widget layoutSection(
    BuildContext context, {
    required VoidCallback pickPdfFont,
    required void Function({required bool eastAsia}) editFontName,
    VoidCallback? showLayout,
  }) {
    final l10n = context.l10n;
    final layout = controller.layout;
    final isPdf = controller.format == .pdf;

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
          onTap: isPdf ? pickPdfFont : () => editFontName(eastAsia: true),
        ),
        if (!isPdf)
          MListTile(
            title: l10n.export.asciiFont,
            subtitle: layout.asciiFont,
            leading: const Icon(LucideIcons.type),
            trailing: const Icon(LucideIcons.chevronRight),
            onTap: () => editFontName(eastAsia: false),
          ),
        if (isPdf && showLayout != null)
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
            onTap: showLayout,
          )
        else
          ...layoutControls(l10n, layout, controller.updateLayout),
      ],
    );
  }

  List<Widget> layoutControls(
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

  Widget progressBar(
    BuildContext context,
    ExportProgress progress,
    Translations l10n,
  ) {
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
    return Column(
      mainAxisSize: .min,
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
    );
  }
}
