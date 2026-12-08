import 'package:dynamic_color/dynamic_color.dart' show DynamicColorPlugin;
import 'package:flutter/services.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:mui/mui.dart';

import 'app_color_scheme.dart';
import 'font_manager.dart';

class BuiltTheme {
  const BuiltTheme({
    required this.lightTheme,
    required this.darkTheme,
    required this.highContrastLightTheme,
    required this.highContrastDarkTheme,
    required this.systemAccentSeed,
    required this.fontConfig,
    required this.editorFont,
  });

  final MuiThemeData lightTheme;
  final MuiThemeData darkTheme;
  final MuiThemeData highContrastLightTheme;
  final MuiThemeData highContrastDarkTheme;
  final Color? systemAccentSeed;
  final MuiFontConfig fontConfig;
  final ({String family, String path})? editorFont;

  bool get supportDynamic => systemAccentSeed != null;
  MuiThemeData exportTheme(Brightness brightness) => buildMuiTheme(
    brightness: brightness,
    font: fontConfig,
    density: const MuiDensity.touch(),
  );
}

class ThemeBuilder {
  ThemeBuilder({MuiDensity? density})
    : density = density ?? const MuiDensity.touch();

  final MuiDensity density;
  Future<Color?>? _systemSeed;
  Color? _lastSystemSeed;

  Future<Color?> refreshSystemSeed() {
    late final Future<Color?> query;
    query = _findDynamicColor().then((result) {
      if (query == _systemSeed && result != null) {
        _lastSystemSeed = result.seed;
      }
      return _lastSystemSeed;
    });
    return _systemSeed = query;
  }

  Map<String, double> _unifyFontWeights(Map<String, double> fontWeights) {
    final regular = fontWeights['default'] ?? 400;
    const Map<String, String> nameMapping = {
      "Thin": "Thin",
      "Hairline": "Thin",
      "ExtraLight": "ExtraLight",
      "UltraLight": "ExtraLight",
      "Light": "Light",
      "Normal": "Regular",
      "Regular": "Regular",
      "Book": "Regular",
      "Medium": "Medium",
      "Demibold": "SemiBold",
      "DemiBold": "SemiBold",
      "Semibold": "SemiBold",
      "SemiBold": "SemiBold",
      "Bold": "Bold",
      "Heavy": "Bold",
      "ExtraBold": "ExtraBold",
      "UltraBold": "ExtraBold",
      "Black": "Black",
      "HeavyBlack": "Black",
      "ExtraBlack": "Black",
    };

    final Map<String, double> unified = {};

    for (final entry in fontWeights.entries) {
      final String originalName = entry.key;
      final double weight = entry.value;
      final String unifiedName = nameMapping[originalName] ?? originalName;

      if (unified.containsKey(unifiedName)) {
        final double existingWeight = unified[unifiedName]!;
        unified[unifiedName] =
            (weight - regular).abs() < (existingWeight - regular).abs()
            ? weight
            : existingWeight;
      } else {
        unified[unifiedName] = weight;
      }
    }
    return unified;
  }

  Future<BuiltTheme> buildTheme({ActiveFontDescriptor? customFont}) async {
    final editorFont = customFont == null
        ? null
        : (
            family: customFont.family,
            path: AppFiles.getRealPath('font', customFont.fileName),
          );
    if (editorFont != null) {
      await FontManager.loadFont(
        fontName: editorFont.family,
        fontPath: editorFont.path,
      );
    }
    final font = MuiFontConfig(
      family: customFont?.family,
      wghtAxis: customFont == null
          ? const {}
          : Map.unmodifiable(
              _unifyFontWeights(customFont.wghtAxis.cast<String, double>()),
            ),
    );
    // A resume can replace an in-flight platform query while fonts are loading.
    var query = _systemSeed ?? refreshSystemSeed();
    var seed = await query;
    while (query != _systemSeed) {
      query = _systemSeed!;
      seed = await query;
    }
    final accent = _resolveAccent(seed);
    return _buildThemes(
      accent: accent,
      font: font,
      systemAccentSeed: seed,
      editorFont: editorFont,
    );
  }

  BuiltTheme buildFallbackTheme() => _buildThemes();

  BuiltTheme _buildThemes({
    MuiAccent accent = const MuiAccent.neutral(),
    MuiFontConfig font = const MuiFontConfig(),
    Color? systemAccentSeed,
    ({String family, String path})? editorFont,
  }) {
    MuiThemeData theme(Brightness brightness, {double contrast = 0}) =>
        buildMuiTheme(
          brightness: brightness,
          accent: accent,
          font: font,
          density: density,
          contrastLevel: contrast,
        );
    return BuiltTheme(
      lightTheme: theme(.light),
      darkTheme: theme(.dark),
      highContrastLightTheme: theme(.light, contrast: 1),
      highContrastDarkTheme: theme(.dark, contrast: 1),
      systemAccentSeed: systemAccentSeed,
      fontConfig: font,
      editorFont: editorFont,
    );
  }

  MuiAccent _resolveAccent(Color? seed) {
    final index = MoodiaryKVs.themeAccentMode.get()!;
    final mode = AccentMode.fromIndex(index);
    const neutral = MuiAccent.neutral();
    return switch (mode) {
      .neutral => neutral,
      .system => switch (seed) {
        final seed? => MuiAccent.seeded(seed),
        _ => neutral,
      },
      .custom => MuiAccent.seeded(Color(MoodiaryKVs.themeAccentColor.get()!)),
    };
  }

  // A null result represents a failed query. A successful query may have no seed.
  Future<({Color? seed})?> _findDynamicColor() async {
    var corePaletteFailed = false;
    try {
      final corePalette = await DynamicColorPlugin.getCorePalette();
      if (corePalette != null) {
        return (seed: Color(corePalette.primary.get(50)));
      }
    } on PlatformException {
      corePaletteFailed = true;
      logger.d('dynamic_color: Failed to obtain core palette.');
    }

    try {
      final accentColor = await DynamicColorPlugin.getAccentColor();
      if (accentColor != null) {
        return (seed: accentColor);
      }
    } on PlatformException {
      logger.d('dynamic_color: Failed to obtain accent color.');
      return null;
    }

    if (corePaletteFailed) return null;
    logger.d('dynamic_color: Dynamic color not detected on this device.');
    return (seed: null);
  }
}
