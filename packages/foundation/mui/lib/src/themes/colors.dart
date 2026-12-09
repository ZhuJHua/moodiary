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

enum MuiStatus { info, success, warning, danger }

@immutable
class MuiStatusColors with MuiValue {
  const MuiStatusColors({
    required this.solid,
    required this.onSolid,
    required this.subtle,
    required this.onSubtle,
    required this.text,
    required this.border,
  });

  final Color solid;
  final Color onSolid;
  final Color subtle;
  final Color onSubtle;
  final Color text;
  final Color border;

  MuiStatusColors copyWith({
    Color? solid,
    Color? onSolid,
    Color? subtle,
    Color? onSubtle,
    Color? text,
    Color? border,
  }) => MuiStatusColors(
    solid: solid ?? this.solid,
    onSolid: onSolid ?? this.onSolid,
    subtle: subtle ?? this.subtle,
    onSubtle: onSubtle ?? this.onSubtle,
    text: text ?? this.text,
    border: border ?? this.border,
  );

  static MuiStatusColors lerp(MuiStatusColors a, MuiStatusColors b, double t) =>
      MuiStatusColors(
        solid: Color.lerp(a.solid, b.solid, t)!,
        onSolid: Color.lerp(a.onSolid, b.onSolid, t)!,
        subtle: Color.lerp(a.subtle, b.subtle, t)!,
        onSubtle: Color.lerp(a.onSubtle, b.onSubtle, t)!,
        text: Color.lerp(a.text, b.text, t)!,
        border: Color.lerp(a.border, b.border, t)!,
      );

  @override
  List<Object?> get props => [solid, onSolid, subtle, onSubtle, text, border];
}

@immutable
class MuiColors with MuiValue {
  const MuiColors({
    required this.brightness,
    required this.background,
    required this.fillSubtle,
    required this.fill,
    required this.fillStrong,
    required this.fillStronger,
    required this.fillRaised,
    required this.fillTrack,
    required this.raised,
    required this.overlay,
    required this.onMedia,
    required this.selected,
    required this.onSelected,
    required this.thumb,
    required this.text,
    required this.textMuted,
    required this.border,
    required this.divider,
    required this.accent,
    required this.onAccent,
    required this.accentHover,
    required this.accentText,
    required this.accentSubtle,
    required this.onAccentSubtle,
    required this.selection,
    required this.focus,
    required this.inverse,
    required this.onInverse,
    required this.scrim,
    required this.shadow,
    required this.chartIncoming,
    required this.chartOutgoing,
    required this.danger,
    required this.success,
    required this.info,
    required this.warning,
  });

  final Brightness brightness;
  final Color background;
  final Color fillSubtle;
  final Color fill;
  final Color fillStrong;
  final Color fillStronger;

  /// Group and track fill on raised surfaces (sheets, menus, popovers): the
  /// page groups' gray in light, one step above the raised surface in dark.
  final Color fillRaised;

  /// Tracks and wells on a [fillSubtle] panel whose selection is a [thumb]
  /// (the editor's format and insert panels).
  final Color fillTrack;
  final Color raised;
  final Color overlay;
  final Color onMedia;
  final Color selected;
  final Color onSelected;
  final Color thumb;
  final Color text;
  final Color textMuted;
  final Color border;
  final Color divider;
  final Color accent;
  final Color onAccent;
  final Color accentHover;
  final Color accentText;
  final Color accentSubtle;
  final Color onAccentSubtle;

  /// Translucent fill behind selected text.
  final Color selection;
  final Color focus;
  final Color inverse;
  final Color onInverse;
  final Color scrim;
  final Color shadow;
  final Color chartIncoming;
  final Color chartOutgoing;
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
    Color? fill,
    Color? fillStrong,
    Color? fillStronger,
    Color? fillRaised,
    Color? fillTrack,
    Color? raised,
    Color? overlay,
    Color? onMedia,
    Color? selected,
    Color? onSelected,
    Color? thumb,
    Color? text,
    Color? textMuted,
    Color? border,
    Color? divider,
    Color? accent,
    Color? onAccent,
    Color? accentHover,
    Color? accentText,
    Color? accentSubtle,
    Color? onAccentSubtle,
    Color? selection,
    Color? focus,
    Color? inverse,
    Color? onInverse,
    Color? scrim,
    Color? shadow,
    Color? chartIncoming,
    Color? chartOutgoing,
    MuiStatusColors? danger,
    MuiStatusColors? success,
    MuiStatusColors? info,
    MuiStatusColors? warning,
  }) => MuiColors(
    brightness: brightness ?? this.brightness,
    background: background ?? this.background,
    fillSubtle: fillSubtle ?? this.fillSubtle,
    fill: fill ?? this.fill,
    fillStrong: fillStrong ?? this.fillStrong,
    fillStronger: fillStronger ?? this.fillStronger,
    fillRaised: fillRaised ?? this.fillRaised,
    fillTrack: fillTrack ?? this.fillTrack,
    raised: raised ?? this.raised,
    overlay: overlay ?? this.overlay,
    onMedia: onMedia ?? this.onMedia,
    selected: selected ?? this.selected,
    onSelected: onSelected ?? this.onSelected,
    thumb: thumb ?? this.thumb,
    text: text ?? this.text,
    textMuted: textMuted ?? this.textMuted,
    border: border ?? this.border,
    divider: divider ?? this.divider,
    accent: accent ?? this.accent,
    onAccent: onAccent ?? this.onAccent,
    accentHover: accentHover ?? this.accentHover,
    accentText: accentText ?? this.accentText,
    accentSubtle: accentSubtle ?? this.accentSubtle,
    onAccentSubtle: onAccentSubtle ?? this.onAccentSubtle,
    selection: selection ?? this.selection,
    focus: focus ?? this.focus,
    inverse: inverse ?? this.inverse,
    onInverse: onInverse ?? this.onInverse,
    scrim: scrim ?? this.scrim,
    shadow: shadow ?? this.shadow,
    chartIncoming: chartIncoming ?? this.chartIncoming,
    chartOutgoing: chartOutgoing ?? this.chartOutgoing,
    danger: danger ?? this.danger,
    success: success ?? this.success,
    info: info ?? this.info,
    warning: warning ?? this.warning,
  );

  static MuiColors lerp(MuiColors a, MuiColors b, double t) => MuiColors(
    brightness: t < 0.5 ? a.brightness : b.brightness,
    background: Color.lerp(a.background, b.background, t)!,
    fillSubtle: Color.lerp(a.fillSubtle, b.fillSubtle, t)!,
    fill: Color.lerp(a.fill, b.fill, t)!,
    fillStrong: Color.lerp(a.fillStrong, b.fillStrong, t)!,
    fillStronger: Color.lerp(a.fillStronger, b.fillStronger, t)!,
    fillRaised: Color.lerp(a.fillRaised, b.fillRaised, t)!,
    fillTrack: Color.lerp(a.fillTrack, b.fillTrack, t)!,
    raised: Color.lerp(a.raised, b.raised, t)!,
    overlay: Color.lerp(a.overlay, b.overlay, t)!,
    onMedia: Color.lerp(a.onMedia, b.onMedia, t)!,
    selected: Color.lerp(a.selected, b.selected, t)!,
    onSelected: Color.lerp(a.onSelected, b.onSelected, t)!,
    thumb: Color.lerp(a.thumb, b.thumb, t)!,
    text: Color.lerp(a.text, b.text, t)!,
    textMuted: Color.lerp(a.textMuted, b.textMuted, t)!,
    border: Color.lerp(a.border, b.border, t)!,
    divider: Color.lerp(a.divider, b.divider, t)!,
    accent: Color.lerp(a.accent, b.accent, t)!,
    onAccent: Color.lerp(a.onAccent, b.onAccent, t)!,
    accentHover: Color.lerp(a.accentHover, b.accentHover, t)!,
    accentText: Color.lerp(a.accentText, b.accentText, t)!,
    accentSubtle: Color.lerp(a.accentSubtle, b.accentSubtle, t)!,
    onAccentSubtle: Color.lerp(a.onAccentSubtle, b.onAccentSubtle, t)!,
    selection: Color.lerp(a.selection, b.selection, t)!,
    focus: Color.lerp(a.focus, b.focus, t)!,
    inverse: Color.lerp(a.inverse, b.inverse, t)!,
    onInverse: Color.lerp(a.onInverse, b.onInverse, t)!,
    scrim: Color.lerp(a.scrim, b.scrim, t)!,
    shadow: Color.lerp(a.shadow, b.shadow, t)!,
    chartIncoming: Color.lerp(a.chartIncoming, b.chartIncoming, t)!,
    chartOutgoing: Color.lerp(a.chartOutgoing, b.chartOutgoing, t)!,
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
    fill,
    fillStrong,
    fillStronger,
    fillRaised,
    fillTrack,
    raised,
    overlay,
    onMedia,
    selected,
    onSelected,
    thumb,
    text,
    textMuted,
    border,
    divider,
    accent,
    onAccent,
    accentHover,
    accentText,
    accentSubtle,
    onAccentSubtle,
    selection,
    focus,
    inverse,
    onInverse,
    scrim,
    shadow,
    chartIncoming,
    chartOutgoing,
    danger,
    success,
    info,
    warning,
  ];
}
