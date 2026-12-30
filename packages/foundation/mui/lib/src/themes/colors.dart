import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/widgets.dart';
import 'package:mui/src/themes/value.dart';

abstract final class MColors {
  static Color readableOn(Color fill) =>
      fill.computeLuminance() > 0.179 ? black : white;

  static const transparent = Color(0x00000000);
  static const black = Color(0xFF000000);
  static const black38 = Color(0x61000000);
  static const white = Color(0xFFFFFFFF);
  static const white54 = Color(0x8AFFFFFF);
  static const white70 = Color(0xB3FFFFFF);
}

/// Premultiplied, so opaque to translucent has no luminance spike.
@internal
Color lerpPremultiplied(Color a, Color b, double t) {
  if (t <= 0) return a;
  if (t >= 1) return b;
  final s = 1 - t;
  final alpha = (a.a * s + b.a * t).clamp(0.0, 1.0);
  if (alpha <= 0) return MColors.transparent;
  final inv = 1 / alpha;
  return Color.from(
    alpha: alpha,
    red: ((a.r * a.a * s + b.r * b.a * t) * inv).clamp(0.0, 1.0),
    green: ((a.g * a.a * s + b.g * b.a * t) * inv).clamp(0.0, 1.0),
    blue: ((a.b * a.a * s + b.b * b.a * t) * inv).clamp(0.0, 1.0),
    colorSpace: a.colorSpace,
  );
}

enum MuiStatus { info, success, warning, danger }

@immutable
class MuiStatusColors with MuiValue {
  const MuiStatusColors({
    required this.solid,
    required this.solidHover,
    required this.solidPressed,
    required this.onSolid,
    required this.subtle,
    required this.subtleHover,
    required this.subtlePressed,
    required this.onSubtle,
    required this.text,
    required this.border,
  });

  final Color solid;
  final Color solidHover;
  final Color solidPressed;
  final Color onSolid;
  final Color subtle;
  final Color subtleHover;
  final Color subtlePressed;
  final Color onSubtle;
  final Color text;
  final Color border;

  MuiStatusColors copyWith({
    Color? solid,
    Color? solidHover,
    Color? solidPressed,
    Color? onSolid,
    Color? subtle,
    Color? subtleHover,
    Color? subtlePressed,
    Color? onSubtle,
    Color? text,
    Color? border,
  }) => MuiStatusColors(
    solid: solid ?? this.solid,
    solidHover: solidHover ?? this.solidHover,
    solidPressed: solidPressed ?? this.solidPressed,
    onSolid: onSolid ?? this.onSolid,
    subtle: subtle ?? this.subtle,
    subtleHover: subtleHover ?? this.subtleHover,
    subtlePressed: subtlePressed ?? this.subtlePressed,
    onSubtle: onSubtle ?? this.onSubtle,
    text: text ?? this.text,
    border: border ?? this.border,
  );

  static MuiStatusColors lerp(MuiStatusColors a, MuiStatusColors b, double t) =>
      MuiStatusColors(
        solid: Color.lerp(a.solid, b.solid, t)!,
        solidHover: Color.lerp(a.solidHover, b.solidHover, t)!,
        solidPressed: Color.lerp(a.solidPressed, b.solidPressed, t)!,
        onSolid: Color.lerp(a.onSolid, b.onSolid, t)!,
        subtle: Color.lerp(a.subtle, b.subtle, t)!,
        subtleHover: Color.lerp(a.subtleHover, b.subtleHover, t)!,
        subtlePressed: Color.lerp(a.subtlePressed, b.subtlePressed, t)!,
        onSubtle: Color.lerp(a.onSubtle, b.onSubtle, t)!,
        text: Color.lerp(a.text, b.text, t)!,
        border: Color.lerp(a.border, b.border, t)!,
      );

  @override
  List<Object?> get props => [
    solid,
    solidHover,
    solidPressed,
    onSolid,
    subtle,
    subtleHover,
    subtlePressed,
    onSubtle,
    text,
    border,
  ];
}

@immutable
class MuiBlockColors with MuiValue {
  const MuiBlockColors({
    required this.canvas,
    required this.group,
    required this.fill,
    required this.fillHover,
    required this.fillPressed,
    required this.soft,
    required this.onSoft,
    required this.selected,
    required this.selectedHover,
    required this.selectedPressed,
    required this.onSelected,
    required this.border,
  });

  final Color canvas;
  final Color group;
  final Color fill;
  final Color fillHover;
  final Color fillPressed;
  final Color soft;
  final Color onSoft;
  final Color selected;
  final Color selectedHover;
  final Color selectedPressed;
  final Color onSelected;
  final Color border;

  MuiBlockColors copyWith({
    Color? canvas,
    Color? group,
    Color? fill,
    Color? fillHover,
    Color? fillPressed,
    Color? soft,
    Color? onSoft,
    Color? selected,
    Color? selectedHover,
    Color? selectedPressed,
    Color? onSelected,
    Color? border,
  }) => MuiBlockColors(
    canvas: canvas ?? this.canvas,
    group: group ?? this.group,
    fill: fill ?? this.fill,
    fillHover: fillHover ?? this.fillHover,
    fillPressed: fillPressed ?? this.fillPressed,
    soft: soft ?? this.soft,
    onSoft: onSoft ?? this.onSoft,
    selected: selected ?? this.selected,
    selectedHover: selectedHover ?? this.selectedHover,
    selectedPressed: selectedPressed ?? this.selectedPressed,
    onSelected: onSelected ?? this.onSelected,
    border: border ?? this.border,
  );

  static MuiBlockColors lerp(MuiBlockColors a, MuiBlockColors b, double t) =>
      MuiBlockColors(
        canvas: Color.lerp(a.canvas, b.canvas, t)!,
        group: Color.lerp(a.group, b.group, t)!,
        fill: Color.lerp(a.fill, b.fill, t)!,
        fillHover: Color.lerp(a.fillHover, b.fillHover, t)!,
        fillPressed: Color.lerp(a.fillPressed, b.fillPressed, t)!,
        soft: Color.lerp(a.soft, b.soft, t)!,
        onSoft: Color.lerp(a.onSoft, b.onSoft, t)!,
        selected: Color.lerp(a.selected, b.selected, t)!,
        selectedHover: Color.lerp(a.selectedHover, b.selectedHover, t)!,
        selectedPressed: Color.lerp(a.selectedPressed, b.selectedPressed, t)!,
        onSelected: Color.lerp(a.onSelected, b.onSelected, t)!,
        border: Color.lerp(a.border, b.border, t)!,
      );

  @override
  List<Object?> get props => [
    canvas,
    group,
    fill,
    fillHover,
    fillPressed,
    soft,
    onSoft,
    selected,
    selectedHover,
    selectedPressed,
    onSelected,
    border,
  ];
}

@immutable
class MuiColors with MuiValue {
  const MuiColors({
    required this.brightness,
    required this.background,
    required this.fillSubtle,
    required this.fillTint,
    required this.fill,
    required this.fillHover,
    required this.fillPressed,
    required this.raised,
    required this.overlay,
    required this.onMedia,
    required this.selected,
    required this.onSelected,
    required this.thumb,
    required this.switchThumb,
    required this.text,
    required this.textMuted,
    required this.border,
    required this.borderHover,
    required this.divider,
    required this.accent,
    required this.onAccent,
    required this.accentHover,
    required this.accentPressed,
    required this.accentText,
    required this.accentSoftSubtle,
    required this.accentSoft,
    required this.accentSoftHover,
    required this.accentSoftPressed,
    required this.onAccentSoft,
    required this.chipSelected,
    required this.chipSelectedHover,
    required this.chipSelectedPressed,
    required this.onChipSelected,
    required this.accentBorder,
    required this.accentBorderHover,
    required this.selection,
    required this.focus,
    required this.inverse,
    required this.onInverse,
    required this.scrim,
    required this.shadow,
    required this.chartIncoming,
    required this.chartOutgoing,
    required this.chartLow,
    required this.chartHigh,
    required this.blocks,
    required this.danger,
    required this.success,
    required this.info,
    required this.warning,
  });

  final Brightness brightness;
  final Color background;
  final Color fillSubtle;
  final Color fillTint;
  final Color fill;
  final Color fillHover;
  final Color fillPressed;
  final Color raised;
  final Color overlay;
  final Color onMedia;
  final Color selected;
  final Color onSelected;
  final Color thumb;
  final Color switchThumb;
  final Color text;
  final Color textMuted;
  final Color border;
  final Color borderHover;
  final Color divider;

  final Color accent;
  final Color onAccent;
  final Color accentHover;
  final Color accentPressed;
  final Color accentText;
  final Color accentSoftSubtle;
  final Color accentSoft;
  final Color accentSoftHover;
  final Color accentSoftPressed;
  final Color onAccentSoft;
  final Color chipSelected;
  final Color chipSelectedHover;
  final Color chipSelectedPressed;
  final Color onChipSelected;
  final Color accentBorder;
  final Color accentBorderHover;

  final Color selection;
  final Color focus;
  final Color inverse;
  final Color onInverse;
  final Color scrim;
  final Color shadow;
  final Color chartIncoming;
  final Color chartOutgoing;

  /// Opaque endpoints of the heatmap color scale.
  final Color chartLow;
  final Color chartHigh;
  final MuiBlockColors blocks;
  final MuiStatusColors danger;
  final MuiStatusColors success;
  final MuiStatusColors info;
  final MuiStatusColors warning;

  MuiStatusColors status(MuiStatus status) => switch (status) {
    .danger => danger,
    .success => success,
    .info => info,
    .warning => warning,
  };

  MuiColors copyWith({
    Brightness? brightness,
    Color? background,
    Color? fillSubtle,
    Color? fillTint,
    Color? fill,
    Color? fillHover,
    Color? fillPressed,
    Color? raised,
    Color? overlay,
    Color? onMedia,
    Color? selected,
    Color? onSelected,
    Color? thumb,
    Color? switchThumb,
    Color? text,
    Color? textMuted,
    Color? border,
    Color? borderHover,
    Color? divider,
    Color? accent,
    Color? onAccent,
    Color? accentHover,
    Color? accentPressed,
    Color? accentText,
    Color? accentSoftSubtle,
    Color? accentSoft,
    Color? accentSoftHover,
    Color? accentSoftPressed,
    Color? onAccentSoft,
    Color? chipSelected,
    Color? chipSelectedHover,
    Color? chipSelectedPressed,
    Color? onChipSelected,
    Color? accentBorder,
    Color? accentBorderHover,
    Color? selection,
    Color? focus,
    Color? inverse,
    Color? onInverse,
    Color? scrim,
    Color? shadow,
    Color? chartIncoming,
    Color? chartOutgoing,
    Color? chartLow,
    Color? chartHigh,
    MuiBlockColors? blocks,
    MuiStatusColors? danger,
    MuiStatusColors? success,
    MuiStatusColors? info,
    MuiStatusColors? warning,
  }) => MuiColors(
    brightness: brightness ?? this.brightness,
    background: background ?? this.background,
    fillSubtle: fillSubtle ?? this.fillSubtle,
    fillTint: fillTint ?? this.fillTint,
    fill: fill ?? this.fill,
    fillHover: fillHover ?? this.fillHover,
    fillPressed: fillPressed ?? this.fillPressed,
    raised: raised ?? this.raised,
    overlay: overlay ?? this.overlay,
    onMedia: onMedia ?? this.onMedia,
    selected: selected ?? this.selected,
    onSelected: onSelected ?? this.onSelected,
    thumb: thumb ?? this.thumb,
    switchThumb: switchThumb ?? this.switchThumb,
    text: text ?? this.text,
    textMuted: textMuted ?? this.textMuted,
    border: border ?? this.border,
    borderHover: borderHover ?? this.borderHover,
    divider: divider ?? this.divider,
    accent: accent ?? this.accent,
    onAccent: onAccent ?? this.onAccent,
    accentHover: accentHover ?? this.accentHover,
    accentPressed: accentPressed ?? this.accentPressed,
    accentText: accentText ?? this.accentText,
    accentSoftSubtle: accentSoftSubtle ?? this.accentSoftSubtle,
    accentSoft: accentSoft ?? this.accentSoft,
    accentSoftHover: accentSoftHover ?? this.accentSoftHover,
    accentSoftPressed: accentSoftPressed ?? this.accentSoftPressed,
    onAccentSoft: onAccentSoft ?? this.onAccentSoft,
    chipSelected: chipSelected ?? this.chipSelected,
    chipSelectedHover: chipSelectedHover ?? this.chipSelectedHover,
    chipSelectedPressed: chipSelectedPressed ?? this.chipSelectedPressed,
    onChipSelected: onChipSelected ?? this.onChipSelected,
    accentBorder: accentBorder ?? this.accentBorder,
    accentBorderHover: accentBorderHover ?? this.accentBorderHover,
    selection: selection ?? this.selection,
    focus: focus ?? this.focus,
    inverse: inverse ?? this.inverse,
    onInverse: onInverse ?? this.onInverse,
    scrim: scrim ?? this.scrim,
    shadow: shadow ?? this.shadow,
    chartIncoming: chartIncoming ?? this.chartIncoming,
    chartOutgoing: chartOutgoing ?? this.chartOutgoing,
    chartLow: chartLow ?? this.chartLow,
    chartHigh: chartHigh ?? this.chartHigh,
    blocks: blocks ?? this.blocks,
    danger: danger ?? this.danger,
    success: success ?? this.success,
    info: info ?? this.info,
    warning: warning ?? this.warning,
  );

  static MuiColors lerp(MuiColors a, MuiColors b, double t) => MuiColors(
    brightness: t < 0.5 ? a.brightness : b.brightness,
    background: Color.lerp(a.background, b.background, t)!,
    fillSubtle: Color.lerp(a.fillSubtle, b.fillSubtle, t)!,
    fillTint: Color.lerp(a.fillTint, b.fillTint, t)!,
    fill: Color.lerp(a.fill, b.fill, t)!,
    fillHover: Color.lerp(a.fillHover, b.fillHover, t)!,
    fillPressed: Color.lerp(a.fillPressed, b.fillPressed, t)!,
    raised: Color.lerp(a.raised, b.raised, t)!,
    overlay: Color.lerp(a.overlay, b.overlay, t)!,
    onMedia: Color.lerp(a.onMedia, b.onMedia, t)!,
    selected: Color.lerp(a.selected, b.selected, t)!,
    onSelected: Color.lerp(a.onSelected, b.onSelected, t)!,
    thumb: Color.lerp(a.thumb, b.thumb, t)!,
    switchThumb: Color.lerp(a.switchThumb, b.switchThumb, t)!,
    text: Color.lerp(a.text, b.text, t)!,
    textMuted: Color.lerp(a.textMuted, b.textMuted, t)!,
    border: Color.lerp(a.border, b.border, t)!,
    borderHover: Color.lerp(a.borderHover, b.borderHover, t)!,
    divider: Color.lerp(a.divider, b.divider, t)!,
    accent: Color.lerp(a.accent, b.accent, t)!,
    onAccent: Color.lerp(a.onAccent, b.onAccent, t)!,
    accentHover: Color.lerp(a.accentHover, b.accentHover, t)!,
    accentPressed: Color.lerp(a.accentPressed, b.accentPressed, t)!,
    accentText: Color.lerp(a.accentText, b.accentText, t)!,
    accentSoftSubtle: Color.lerp(a.accentSoftSubtle, b.accentSoftSubtle, t)!,
    accentSoft: Color.lerp(a.accentSoft, b.accentSoft, t)!,
    accentSoftHover: Color.lerp(a.accentSoftHover, b.accentSoftHover, t)!,
    accentSoftPressed: Color.lerp(a.accentSoftPressed, b.accentSoftPressed, t)!,
    onAccentSoft: Color.lerp(a.onAccentSoft, b.onAccentSoft, t)!,
    chipSelected: Color.lerp(a.chipSelected, b.chipSelected, t)!,
    chipSelectedHover: Color.lerp(a.chipSelectedHover, b.chipSelectedHover, t)!,
    chipSelectedPressed: Color.lerp(
      a.chipSelectedPressed,
      b.chipSelectedPressed,
      t,
    )!,
    onChipSelected: Color.lerp(a.onChipSelected, b.onChipSelected, t)!,
    accentBorder: Color.lerp(a.accentBorder, b.accentBorder, t)!,
    accentBorderHover: Color.lerp(a.accentBorderHover, b.accentBorderHover, t)!,
    selection: Color.lerp(a.selection, b.selection, t)!,
    focus: Color.lerp(a.focus, b.focus, t)!,
    inverse: Color.lerp(a.inverse, b.inverse, t)!,
    onInverse: Color.lerp(a.onInverse, b.onInverse, t)!,
    scrim: Color.lerp(a.scrim, b.scrim, t)!,
    shadow: Color.lerp(a.shadow, b.shadow, t)!,
    chartIncoming: Color.lerp(a.chartIncoming, b.chartIncoming, t)!,
    chartOutgoing: Color.lerp(a.chartOutgoing, b.chartOutgoing, t)!,
    chartLow: Color.lerp(a.chartLow, b.chartLow, t)!,
    chartHigh: Color.lerp(a.chartHigh, b.chartHigh, t)!,
    blocks: MuiBlockColors.lerp(a.blocks, b.blocks, t),
    danger: MuiStatusColors.lerp(a.danger, b.danger, t),
    success: MuiStatusColors.lerp(a.success, b.success, t),
    info: MuiStatusColors.lerp(a.info, b.info, t),
    warning: MuiStatusColors.lerp(a.warning, b.warning, t),
  );

  @override
  List<Object?> get props => [
    brightness,
    background,
    fillSubtle,
    fillTint,
    fill,
    fillHover,
    fillPressed,
    raised,
    overlay,
    onMedia,
    selected,
    onSelected,
    thumb,
    switchThumb,
    text,
    textMuted,
    border,
    borderHover,
    divider,
    accent,
    onAccent,
    accentHover,
    accentPressed,
    accentText,
    accentSoftSubtle,
    accentSoft,
    accentSoftHover,
    accentSoftPressed,
    onAccentSoft,
    chipSelected,
    chipSelectedHover,
    chipSelectedPressed,
    onChipSelected,
    accentBorder,
    accentBorderHover,
    selection,
    focus,
    inverse,
    onInverse,
    scrim,
    shadow,
    chartIncoming,
    chartOutgoing,
    chartLow,
    chartHigh,
    blocks,
    danger,
    success,
    info,
    warning,
  ];
}
