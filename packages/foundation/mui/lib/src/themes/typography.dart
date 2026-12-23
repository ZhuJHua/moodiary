import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, internal;
import 'package:flutter/widgets.dart';
import 'package:mui/src/themes/colors.dart';
import 'package:mui/src/themes/value.dart';

@immutable
class MuiFontConfig with MuiValue {
  const MuiFontConfig({this.family, this.wghtAxis = const {}});

  final String? family;
  final Map<String, double> wghtAxis;

  double get regular => wghtAxis['Regular'] ?? 400;
  double get medium => wghtAxis['Medium'] ?? 500;
  double get semiBold => wghtAxis['SemiBold'] ?? 600;
  double get bold => wghtAxis['Bold'] ?? 700;

  static MuiFontConfig lerp(MuiFontConfig a, MuiFontConfig b, double t) {
    if (a == b || t == 0) return a;
    if (t == 1) return b;
    final selected = t < 0.5 ? a : b;
    return MuiFontConfig(
      family: selected.family,
      wghtAxis: {
        ...selected.wghtAxis,
        for (final (name, start, end) in [
          ('Regular', a.regular, b.regular),
          ('Medium', a.medium, b.medium),
          ('SemiBold', a.semiBold, b.semiBold),
          ('Bold', a.bold, b.bold),
        ])
          if (start != end) name: lerpDouble(start, end, t)!,
      },
    );
  }

  @override
  List<Object?> get props => [family, wghtAxis];
}

@internal
TextStyle fileExtensionStyle(double size, {Color? color}) => TextStyle(
  fontFamily: 'Dosis',
  package: 'mui',
  fontSize: size,
  height: 1,
  color: color,
  letterSpacing: -0.045 * size,
  fontVariations: const [FontVariation('wght', 700)],
);

enum _MuiWeight {
  regular(FontWeight.w400),
  medium(FontWeight.w500),
  semiBold(FontWeight.w600),
  bold(FontWeight.w700);

  const _MuiWeight(this.value);

  final FontWeight value;

  double axis(MuiFontConfig font) => switch (this) {
    .regular => font.regular,
    .medium => font.medium,
    .semiBold => font.semiBold,
    .bold => font.bold,
  };
}

extension MuiTabularFigures on TextStyle {
  TextStyle get tabular => copyWith(fontFeatures: const [.tabularFigures()]);
}

extension MuiMonospace on TextStyle {
  TextStyle get mono => _applyMonospace(this, defaultTargetPlatform);
}

String _monospaceFamily(TargetPlatform platform) => switch (platform) {
  TargetPlatform.iOS || TargetPlatform.macOS => '.AppleSystemUIFontMonospaced',
  TargetPlatform.windows => 'Cascadia Mono',
  TargetPlatform.android ||
  TargetPlatform.fuchsia ||
  TargetPlatform.linux => 'monospace',
};

List<String>? _monospaceFallback(TargetPlatform platform) => switch (platform) {
  TargetPlatform.iOS ||
  TargetPlatform.macOS => const ['Menlo', 'PingFang SC', 'Apple Color Emoji'],
  TargetPlatform.windows => const [
    'Consolas',
    'Microsoft YaHei UI',
    'Segoe UI Emoji',
  ],
  TargetPlatform.android ||
  TargetPlatform.fuchsia ||
  TargetPlatform.linux => null,
};

TextStyle _applyMonospace(TextStyle style, TargetPlatform platform) =>
    style.copyWith(
      fontFamily: _monospaceFamily(platform),
      fontFamilyFallback: _monospaceFallback(platform),
      letterSpacing: 0,
    );

@immutable
class MuiTextRole {
  MuiTextRole._(this._base, this._colors, this._emphasis, this._platform);

  final TextStyle _base;

  final MuiColors _colors;

  final TextStyle _emphasis;

  final TargetPlatform _platform;

  late final MuiTextRole emphasized = identical(_base, _emphasis)
      ? this
      : MuiTextRole._(_emphasis, _colors, _emphasis, _platform);

  late final MuiTextRole mono = MuiTextRole._(
    _applyMonospace(_base, _platform),
    _colors,
    _applyMonospace(_emphasis, _platform),
    _platform,
  );

  TextStyle withColor(Color color) => _base.copyWith(color: color);

  late final TextStyle text = withColor(_colors.text);
  late final TextStyle textMuted = withColor(_colors.textMuted);
  late final TextStyle accentText = withColor(_colors.accentText);
  late final TextStyle onAccent = withColor(_colors.onAccent);
  late final TextStyle onAccentSoft = withColor(_colors.onAccentSoft);
  late final TextStyle onSelected = withColor(_colors.onSelected);
  late final TextStyle dangerText = withColor(_colors.danger.text);
  late final TextStyle onDangerSubtle = withColor(_colors.danger.onSubtle);
  late final TextStyle onInverse = withColor(_colors.onInverse);
  late final TextStyle onMedia = withColor(_colors.onMedia);
}

const Map<String, _MuiWeight> _weights = {
  'displayLarge': .regular,
  'displayMedium': .regular,
  'displaySmall': .regular,
  'headlineLarge': .regular,
  'headlineMedium': .regular,
  'headlineSmall': .regular,
  'titleLarge': .regular,
  'titlePage': .medium,
  'titleMedium': .medium,
  'titleSmall': .medium,
  'bodyLarge': .regular,
  'bodyMedium': .regular,
  'bodySmall': .regular,
  'labelLarge': .medium,
  'labelMedium': .medium,
  'labelSmall': .medium,
};

const Map<String, (double, double, double)> _geometry = {
  'displayLarge': (57, 1.12, -0.25),
  'displayMedium': (45, 1.16, 0),
  'displaySmall': (36, 1.22, 0),
  'headlineLarge': (32, 1.25, 0),
  'headlineMedium': (28, 1.29, 0),
  'headlineSmall': (24, 1.33, 0),
  'titleLarge': (22, 1.27, 0),
  'titlePage': (18, 26 / 18, 0),
  'titleMedium': (16, 1.50, 0.15),
  'titleSmall': (14, 1.43, 0.1),
  'bodyLarge': (16, 1.50, 0.5),
  'bodyMedium': (14, 1.43, 0.25),
  'bodySmall': (12, 1.33, 0.4),
  'labelLarge': (14, 1.43, 0.1),
  'labelMedium': (12, 1.33, 0.5),
  'labelSmall': (11, 1.45, 0.5),
};

_MuiWeight _emphasisOf(double baseSize) =>
    baseSize >= 22 ? _MuiWeight.bold : _MuiWeight.semiBold;

String _platformFamily(double baseSize, TargetPlatform platform) =>
    switch (platform) {
      TargetPlatform.android ||
      TargetPlatform.fuchsia ||
      TargetPlatform.linux => 'Roboto',
      TargetPlatform.iOS =>
        baseSize >= 22 ? 'CupertinoSystemDisplay' : 'CupertinoSystemText',
      TargetPlatform.macOS => '.AppleSystemUIFont',
      TargetPlatform.windows => 'Segoe UI Variable',
    };

TextStyle _styleOf(
  String name,
  _MuiWeight weight,
  MuiFontConfig font,
  TargetPlatform platform,
) {
  final (baseSize, height, spacing) = _geometry[name]!;
  return TextStyle(
    inherit: false,
    fontFamily: font.family ?? _platformFamily(baseSize, platform),
    fontFamilyFallback: platform == TargetPlatform.windows
        ? [
            if (font.family != null) 'Segoe UI Variable',
            'Segoe UI',
            'Microsoft YaHei UI',
          ]
        : null,
    fontSize: baseSize,
    height: height,
    letterSpacing: spacing,
    fontWeight: weight.value,
    fontVariations: [FontVariation('wght', weight.axis(font))],
    textBaseline: TextBaseline.alphabetic,
    leadingDistribution: TextLeadingDistribution.even,
  );
}

@immutable
class MuiTypography with MuiValue {
  factory MuiTypography({
    required MuiColors colors,
    required MuiFontConfig font,
    TargetPlatform? platform,
  }) {
    final target = platform ?? defaultTargetPlatform;
    return MuiTypography._(colors, font, target, {
      for (final name in levels) name: _defaultStyles(name, font, target),
    });
  }

  final MuiColors _colors;
  final MuiFontConfig font;
  final TargetPlatform platform;

  final Map<String, (TextStyle, TextStyle)> _styles;

  MuiTypography._(this._colors, this.font, this.platform, this._styles);

  static (TextStyle, TextStyle) _defaultStyles(
    String name,
    MuiFontConfig font,
    TargetPlatform platform,
  ) {
    final base = _styleOf(name, _weights[name]!, font, platform);
    final weight = _emphasisOf(_geometry[name]!.$1);
    return (
      base,
      base.copyWith(
        fontWeight: weight.value,
        fontVariations: [FontVariation('wght', weight.axis(font))],
      ),
    );
  }

  MuiTypography copyWith({
    MuiColors? colors,
    MuiFontConfig? font,
    TargetPlatform? platform,
  }) {
    final nextColors = colors ?? _colors;
    final nextFont = font ?? this.font;
    final nextPlatform = platform ?? this.platform;
    if (nextFont != this.font || nextPlatform != this.platform) {
      return MuiTypography(
        colors: nextColors,
        font: nextFont,
        platform: nextPlatform,
      );
    }
    if (nextColors == _colors) return this;
    return MuiTypography._(nextColors, nextFont, nextPlatform, _styles);
  }

  static MuiTypography lerp(
    MuiTypography a,
    MuiTypography b,
    double t, {
    required MuiColors colors,
  }) {
    if (a.font == b.font && a.platform == b.platform) {
      return a.copyWith(colors: colors);
    }
    return MuiTypography._(
      colors,
      MuiFontConfig.lerp(a.font, b.font, t),
      t < .5 ? a.platform : b.platform,
      {
        for (final name in levels)
          name: (
            TextStyle.lerp(a._styles[name]!.$1, b._styles[name]!.$1, t)!,
            TextStyle.lerp(a._styles[name]!.$2, b._styles[name]!.$2, t)!,
          ),
      },
    );
  }

  late final MuiTextRole displayLarge = _role('displayLarge');
  late final MuiTextRole displayMedium = _role('displayMedium');
  late final MuiTextRole displaySmall = _role('displaySmall');
  late final MuiTextRole headlineLarge = _role('headlineLarge');
  late final MuiTextRole headlineMedium = _role('headlineMedium');
  late final MuiTextRole headlineSmall = _role('headlineSmall');
  late final MuiTextRole titleLarge = _role('titleLarge');
  late final MuiTextRole titlePage = _role('titlePage');
  late final MuiTextRole titleMedium = _role('titleMedium');
  late final MuiTextRole titleSmall = _role('titleSmall');
  late final MuiTextRole bodyLarge = _role('bodyLarge');
  late final MuiTextRole bodyMedium = _role('bodyMedium');
  late final MuiTextRole bodySmall = _role('bodySmall');
  late final MuiTextRole labelLarge = _role('labelLarge');
  late final MuiTextRole labelMedium = _role('labelMedium');
  late final MuiTextRole labelSmall = _role('labelSmall');

  String get monospaceFamily => _monospaceFamily(platform);
  List<String>? get monospaceFallback => _monospaceFallback(platform);
  TextStyle mono(TextStyle style) => _applyMonospace(style, platform);

  MuiTextRole _role(String name) {
    final (base, emphasis) = _styles[name]!;
    return MuiTextRole._(base, _colors, emphasis, platform);
  }

  static const List<String> levels = [
    'displayLarge',
    'displayMedium',
    'displaySmall',
    'headlineLarge',
    'headlineMedium',
    'headlineSmall',
    'titleLarge',
    'titlePage',
    'titleMedium',
    'titleSmall',
    'bodyLarge',
    'bodyMedium',
    'bodySmall',
    'labelLarge',
    'labelMedium',
    'labelSmall',
  ];

  MuiTextRole byLevel(String level) => switch (level) {
    'displayLarge' => displayLarge,
    'displayMedium' => displayMedium,
    'displaySmall' => displaySmall,
    'headlineLarge' => headlineLarge,
    'headlineMedium' => headlineMedium,
    'headlineSmall' => headlineSmall,
    'titleLarge' => titleLarge,
    'titlePage' => titlePage,
    'titleMedium' => titleMedium,
    'titleSmall' => titleSmall,
    'bodyLarge' => bodyLarge,
    'bodyMedium' => bodyMedium,
    'bodySmall' => bodySmall,
    'labelLarge' => labelLarge,
    'labelMedium' => labelMedium,
    'labelSmall' => labelSmall,
    _ => throw ArgumentError.value(
      level,
      'level',
      'Unsupported typography level',
    ),
  };

  @override
  List<Object?> get props => [_colors, font, platform, _styles];
}

/// Resolves [style] with the same ambient `DefaultTextStyle` and `MediaQuery`
/// accessibility overrides (`boldText`, line-height, letter/word spacing) that
/// Flutter's `Text.build` applies.
@internal
TextStyle resolveAccessibleTextStyle(BuildContext context, TextStyle? style) {
  final base = style == null || style.inherit
      ? DefaultTextStyle.of(context).style.merge(style)
      : style;
  var resolved = MediaQuery.boldTextOf(context)
      ? base.merge(const TextStyle(fontWeight: FontWeight.bold))
      : base;
  final lineHeight = MediaQuery.maybeLineHeightScaleFactorOverrideOf(context);
  final letterSpacing = MediaQuery.maybeLetterSpacingOverrideOf(context);
  final wordSpacing = MediaQuery.maybeWordSpacingOverrideOf(context);
  if (lineHeight != null || letterSpacing != null || wordSpacing != null) {
    resolved = resolved.copyWith(
      height: lineHeight ?? resolved.height,
      letterSpacing: letterSpacing ?? resolved.letterSpacing,
      wordSpacing: wordSpacing ?? resolved.wordSpacing,
    );
  }
  return resolved;
}
