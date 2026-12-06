import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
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

enum MuiWeight {
  regular(FontWeight.w400),
  medium(FontWeight.w500),
  semiBold(FontWeight.w600),
  bold(FontWeight.w700);

  const MuiWeight(this.value);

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

@immutable
class MuiTextRole {
  const MuiTextRole._(this._base, this._colors, this._onMedia, this._emphasis);

  final TextStyle _base;

  final MuiColors _colors;

  final Color _onMedia;

  final TextStyle _emphasis;

  MuiTextRole get emphasized =>
      MuiTextRole._(_emphasis, _colors, _onMedia, _emphasis);

  TextStyle withColor(Color color) => _base.copyWith(color: color);

  TextStyle get onSurface => _base.copyWith(color: _colors.onSurface);
  TextStyle get onSurfaceVariant =>
      _base.copyWith(color: _colors.onSurfaceVariant);

  TextStyle get primary => _base.copyWith(color: _colors.primary);
  TextStyle get onPrimary => _base.copyWith(color: _colors.onPrimary);
  TextStyle get onPrimaryContainer =>
      _base.copyWith(color: _colors.onPrimaryContainer);

  TextStyle get onSecondary => _base.copyWith(color: _colors.onSecondary);
  TextStyle get onSecondaryContainer =>
      _base.copyWith(color: _colors.onSecondaryContainer);

  TextStyle get tertiary => _base.copyWith(color: _colors.tertiary);
  TextStyle get onTertiary => _base.copyWith(color: _colors.onTertiary);
  TextStyle get onTertiaryContainer =>
      _base.copyWith(color: _colors.onTertiaryContainer);

  TextStyle get error => _base.copyWith(color: _colors.error);
  TextStyle get onError => _base.copyWith(color: _colors.onError);
  TextStyle get onErrorContainer =>
      _base.copyWith(color: _colors.onErrorContainer);

  TextStyle get onInverseSurface =>
      _base.copyWith(color: _colors.onInverseSurface);
  TextStyle get inversePrimary => _base.copyWith(color: _colors.inversePrimary);

  TextStyle get onMedia => _base.copyWith(color: _onMedia);
}

const Map<String, MuiWeight> _weights = {
  'displayLarge': .regular,
  'displayMedium': .regular,
  'displaySmall': .regular,
  'headlineLarge': .regular,
  'headlineMedium': .regular,
  'headlineSmall': .regular,
  'titleLarge': .regular,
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
  'titleMedium': (16, 1.50, 0.15),
  'titleSmall': (14, 1.43, 0.1),
  'bodyLarge': (16, 1.50, 0.5),
  'bodyMedium': (14, 1.43, 0.25),
  'bodySmall': (12, 1.33, 0.4),
  'labelLarge': (14, 1.43, 0.1),
  'labelMedium': (12, 1.33, 0.5),
  'labelSmall': (11, 1.45, 0.5),
};

MuiWeight _emphasisOf(double baseSize) =>
    baseSize >= 22 ? MuiWeight.bold : MuiWeight.semiBold;

String _platformFamily(double baseSize, TargetPlatform platform) =>
    switch (platform) {
      TargetPlatform.android ||
      TargetPlatform.fuchsia ||
      TargetPlatform.linux => 'Roboto',
      TargetPlatform.iOS =>
        baseSize >= 22 ? 'CupertinoSystemDisplay' : 'CupertinoSystemText',
      TargetPlatform.macOS => '.AppleSystemUIFont',
      TargetPlatform.windows => 'Segoe UI',
    };

TextStyle _styleOf(
  String name,
  MuiWeight weight,
  MuiFontConfig font,
  TargetPlatform platform,
) {
  final (baseSize, height, spacing) = _geometry[name]!;
  return TextStyle(
    inherit: false,
    fontFamily: font.family ?? _platformFamily(baseSize, platform),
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
    required Color onMedia,
    required MuiFontConfig font,
    TargetPlatform? platform,
  }) {
    final target = platform ?? defaultTargetPlatform;
    return MuiTypography._(colors, onMedia, font, target, {
      for (final name in levels) name: _defaultStyles(name, font, target),
    });
  }

  final MuiColors _colors;
  final Color _onMedia;
  final MuiFontConfig font;
  final TargetPlatform platform;

  final Map<String, (TextStyle, TextStyle)> _styles;

  MuiTypography._(
    this._colors,
    this._onMedia,
    this.font,
    this.platform,
    this._styles,
  );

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
    Color? onMedia,
    MuiFontConfig? font,
    TargetPlatform? platform,
  }) {
    final nextColors = colors ?? _colors;
    final nextOnMedia = onMedia ?? _onMedia;
    final nextFont = font ?? this.font;
    final nextPlatform = platform ?? this.platform;
    if (nextFont != this.font || nextPlatform != this.platform) {
      return MuiTypography(
        colors: nextColors,
        onMedia: nextOnMedia,
        font: nextFont,
        platform: nextPlatform,
      );
    }
    if (nextColors == _colors && nextOnMedia == _onMedia) return this;
    return MuiTypography._(
      nextColors,
      nextOnMedia,
      nextFont,
      nextPlatform,
      _styles,
    );
  }

  static MuiTypography lerp(
    MuiTypography a,
    MuiTypography b,
    double t, {
    required MuiColors colors,
    required Color onMedia,
  }) {
    return MuiTypography._(
      colors,
      onMedia,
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
  late final MuiTextRole titleMedium = _role('titleMedium');
  late final MuiTextRole titleSmall = _role('titleSmall');
  late final MuiTextRole bodyLarge = _role('bodyLarge');
  late final MuiTextRole bodyMedium = _role('bodyMedium');
  late final MuiTextRole bodySmall = _role('bodySmall');
  late final MuiTextRole labelLarge = _role('labelLarge');
  late final MuiTextRole labelMedium = _role('labelMedium');
  late final MuiTextRole labelSmall = _role('labelSmall');

  MuiTextRole _role(String name) {
    final (base, emphasis) = _styles[name]!;
    return MuiTextRole._(base, _colors, _onMedia, emphasis);
  }

  static const List<String> levels = [
    'displayLarge',
    'displayMedium',
    'displaySmall',
    'headlineLarge',
    'headlineMedium',
    'headlineSmall',
    'titleLarge',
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
    'titleMedium' => titleMedium,
    'titleSmall' => titleSmall,
    'bodyLarge' => bodyLarge,
    'bodyMedium' => bodyMedium,
    'bodySmall' => bodySmall,
    'labelLarge' => labelLarge,
    'labelMedium' => labelMedium,
    'labelSmall' => labelSmall,
    _ => throw ArgumentError.value(level, 'level', '不是 M3 的排版角色'),
  };

  @override
  List<Object?> get props => [_colors, _onMedia, font, platform, _styles];
}
