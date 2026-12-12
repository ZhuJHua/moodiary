import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:mui/mui.dart';

import 'font_manager.dart';

class BuiltTheme {
  const BuiltTheme({
    required this.lightTheme,
    required this.darkTheme,
    required this.highContrastLightTheme,
    required this.highContrastDarkTheme,
    required this.fontConfig,
    required this.editorFont,
  });

  final MuiThemeData lightTheme;
  final MuiThemeData darkTheme;
  final MuiThemeData highContrastLightTheme;
  final MuiThemeData highContrastDarkTheme;
  final MuiFontConfig fontConfig;
  final ({String family, String path})? editorFont;

  /// Neutral monochrome ([MuiAccent.gray]) touch-density theme used for
  /// exported share cards and documents so exports stay independent of the
  /// user's UI accent and device density.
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
    return _buildThemes(
      accent: _resolveAccent(),
      font: font,
      editorFont: editorFont,
    );
  }

  BuiltTheme buildFallbackTheme() => _buildThemes();

  BuiltTheme _buildThemes({
    MuiAccent accent = MuiAccent.gray,
    MuiFontConfig font = const MuiFontConfig(),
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
      fontConfig: font,
      editorFont: editorFont,
    );
  }

  MuiAccent _resolveAccent() =>
      MuiAccent.fromName(MoodiaryKVs.themeAccent.get());
}
