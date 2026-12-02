import 'dart:convert';
import 'dart:ui' show Brightness;

import 'package:freezed_annotation/freezed_annotation.dart';

part 'export_options.freezed.dart';

enum ExportFormat {
  markdown('markdown', 'md'),
  docx('docx', 'docx'),
  pdf('pdf', 'pdf'),
  image('image', 'png');

  final String id;
  final String extension;

  const ExportFormat(this.id, this.extension);

  static ExportFormat byId(String id) =>
      ExportFormat.values.firstWhere((f) => f.id == id, orElse: () => markdown);
}

enum ExportMediaPolicy { embed, placeholder, none }

enum ExportPaper {
  a4('A4', 11906, 16838),
  letter('Letter', 12240, 15840),
  a5('A5', 8391, 11906);

  final String label;
  final int width;
  final int height;

  const ExportPaper(this.label, this.width, this.height);

  // 1 twip = 1/1440 英寸
  double get widthMm => width * 25.4 / 1440;

  double get heightMm => height * 25.4 / 1440;

  static ExportPaper byLabel(String label) =>
      ExportPaper.values.firstWhere((p) => p.label == label, orElse: () => a4);
}

@Freezed(fromJson: false, toJson: false)
abstract class ExportCommon with _$ExportCommon {
  const ExportCommon._();

  const factory ExportCommon({
    @Default(true) bool includeMeta,
    @Default(ExportMediaPolicy.embed) ExportMediaPolicy media,
    @Default(true) bool merge,
    @Default('{date}') String nameTemplate,
    @Default(false) bool includePosition,
  }) = _ExportCommon;

  Map<String, dynamic> toJson() => {
    'includeMeta': includeMeta,
    'media': media.name,
    'merge': merge,
    'nameTemplate': nameTemplate,
    'includePosition': includePosition,
  };

  factory ExportCommon.fromJson(Map<String, dynamic> json) => ExportCommon(
    includeMeta: json['includeMeta'] as bool? ?? true,
    media: ExportMediaPolicy.values.firstWhere(
      (m) => m.name == json['media'],
      orElse: () => ExportMediaPolicy.embed,
    ),
    merge: json['merge'] as bool? ?? true,
    nameTemplate: json['nameTemplate'] as String? ?? '{date}',
    includePosition: json['includePosition'] as bool? ?? false,
  );
}

@Freezed(fromJson: false, toJson: false)
abstract class LayoutExportOptions with _$LayoutExportOptions {
  const LayoutExportOptions._();

  const factory LayoutExportOptions({
    @Default(ExportPaper.a4) ExportPaper paper,
    @Default(1440) int margin,
    @Default(11) double fontSizePt,
    @Default(1.5) double lineSpacing,
    @Default(true) bool firstLineIndent,
    @Default('') String eastAsiaFont,
    @Default('Georgia') String asciiFont,
  }) = _LayoutExportOptions;

  Map<String, dynamic> toJson() => {
    'paper': paper.label,
    'margin': margin,
    'fontSizePt': fontSizePt,
    'lineSpacing': lineSpacing,
    'firstLineIndent': firstLineIndent,
    'eastAsiaFont': eastAsiaFont,
    'asciiFont': asciiFont,
  };

  factory LayoutExportOptions.fromJson(Map<String, dynamic> json) =>
      LayoutExportOptions(
        paper: .byLabel(json['paper'] as String? ?? 'A4'),
        margin: json['margin'] as int? ?? 1440,
        fontSizePt: (json['fontSizePt'] as num?)?.toDouble() ?? 11,
        lineSpacing: (json['lineSpacing'] as num?)?.toDouble() ?? 1.5,
        firstLineIndent: json['firstLineIndent'] as bool? ?? true,
        eastAsiaFont: json['eastAsiaFont'] as String? ?? '',
        asciiFont: json['asciiFont'] as String? ?? 'Georgia',
      );
}

@Freezed(fromJson: false, toJson: false)
abstract class ImageExportOptions with _$ImageExportOptions {
  const ImageExportOptions._();

  const factory ImageExportOptions({
    Brightness? brightness,
    @Default(360) double widthDp,
    @Default(3) int scale,
    @Default(true) bool watermark,
  }) = _ImageExportOptions;

  Map<String, dynamic> toJson() => {
    'brightness': brightness?.name ?? 'system',
    'widthDp': widthDp,
    'scale': scale,
    'watermark': watermark,
  };

  factory ImageExportOptions.fromJson(Map<String, dynamic> json) =>
      ImageExportOptions(
        brightness: switch (json['brightness'] as String?) {
          'light' => Brightness.light,
          'dark' => Brightness.dark,
          _ => null,
        },
        widthDp: (json['widthDp'] as num?)?.toDouble() ?? 360,
        scale: (json['scale'] as num?)?.toInt() ?? 3,
        watermark: json['watermark'] as bool? ?? true,
      );
}

@Freezed(fromJson: false, toJson: false)
abstract class ExportSettings with _$ExportSettings {
  const ExportSettings._();

  const factory ExportSettings({
    @Default(ExportCommon()) ExportCommon common,
    @Default(LayoutExportOptions(eastAsiaFont: '宋体')) LayoutExportOptions docx,
    @Default(LayoutExportOptions()) LayoutExportOptions pdf,
    @Default(ImageExportOptions()) ImageExportOptions image,
  }) = _ExportSettings;

  String encode() => jsonEncode({
    'common': common.toJson(),
    'docx': docx.toJson(),
    'pdf': pdf.toJson(),
    'image': image.toJson(),
  });

  static ExportSettings decode(String raw) {
    if (raw.isEmpty) return const ExportSettings();
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      return ExportSettings(
        common: .fromJson(json['common'] as Map<String, dynamic>? ?? const {}),
        docx: .fromJson(json['docx'] as Map<String, dynamic>? ?? const {}),
        pdf: .fromJson(json['pdf'] as Map<String, dynamic>? ?? const {}),
        image: .fromJson(json['image'] as Map<String, dynamic>? ?? const {}),
      );
    } catch (_) {
      return const ExportSettings();
    }
  }
}
