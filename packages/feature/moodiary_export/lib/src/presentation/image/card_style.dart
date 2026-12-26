import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';

class ImageCardStyle {
  final Brightness brightness;

  final double widthDp;

  final bool watermark;
  final bool includeWeather;
  final int? wordCount;

  final Color background;
  final Color text;
  final Color muted;
  final Color outline;
  final Color hairline;
  final Color accent;

  final Color codeSurface;

  final Color highlight;

  final Color placeholder;

  final Color onMedia;

  final Color mediaScrim;

  final TextStyle body;

  final TextStyle bodyStrong;

  final TextStyle dateAnchor;

  final TextStyle meta;

  final TextStyle metaStrong;

  final TextStyle mono;

  final Map<String, TextStyle> codeTheme;

  const ImageCardStyle({
    required this.brightness,
    required this.widthDp,
    required this.watermark,
    this.includeWeather = true,
    this.wordCount,
    required this.background,
    required this.text,
    required this.muted,
    required this.outline,
    required this.hairline,
    required this.accent,
    required this.codeSurface,
    required this.highlight,
    required this.placeholder,
    required this.onMedia,
    required this.mediaScrim,
    required this.body,
    required this.bodyStrong,
    required this.dateAnchor,
    required this.meta,
    required this.metaStrong,
    required this.mono,
    required this.codeTheme,
  });

  factory ImageCardStyle.of(
    MuiThemeData theme, {
    required double widthDp,
    required bool watermark,
    bool includeWeather = true,
    int? wordCount,
  }) {
    final scheme = theme.colors;
    final typography = theme.typography;

    final body = typography.bodyLarge.text.copyWith(
      fontSize: 16,
      height: 1.7,
      letterSpacing: 0,
      color: scheme.text,
    );
    final bodyStrong = typography.bodyLarge.emphasized.text.copyWith(
      fontSize: 16,
      height: 1.7,
      letterSpacing: 0,
      color: scheme.text,
    );
    final bold = typography.titleLarge.emphasized.text;

    return ImageCardStyle(
      brightness: theme.brightness,
      widthDp: widthDp,
      watermark: watermark,
      includeWeather: includeWeather,
      wordCount: wordCount,
      background: scheme.background,
      text: scheme.text,
      muted: scheme.textMuted,
      outline: scheme.border,
      hairline: scheme.divider,
      accent: scheme.accentText,
      codeSurface: scheme.fill,
      highlight: scheme.accentSoft,
      placeholder: scheme.fill,
      onMedia: theme.colors.onMedia,
      mediaScrim: scheme.scrim.withValues(alpha: 0.45),
      body: body,
      bodyStrong: bodyStrong,
      dateAnchor: bold.copyWith(fontSize: 20, height: 1.3, color: scheme.text),
      meta: typography.bodySmall.textMuted.copyWith(
        height: 1.4,
        color: scheme.textMuted,
      ),
      metaStrong: typography.bodySmall.emphasized.textMuted.copyWith(
        height: 1.4,
        color: scheme.textMuted,
      ),
      mono: body.copyWith(
        fontSize: 14.08,
        height: 1.6,
        fontFamily: theme.platform == TargetPlatform.windows
            ? typography.monospaceFamily
            : 'monospace',
        fontFamilyFallback: theme.platform == TargetPlatform.windows
            ? typography.monospaceFallback
            : const [
                'Menlo',
                'Cascadia Mono',
                'Consolas',
                'Microsoft YaHei UI',
                'Courier New',
                'monospace',
              ],
      ),
      codeTheme: theme.brightness == Brightness.dark
          ? darkCodeTheme
          : lightCodeTheme,
    );
  }

  factory ImageCardStyle.resolve({
    required AppSettings settings,
    Brightness? brightness,
    required Brightness fallback,
    required double widthDp,
    required bool watermark,
    bool includeWeather = true,
    int? wordCount,
  }) {
    return ImageCardStyle.of(
      settings.exportTheme(brightness ?? fallback),
      widthDp: widthDp,
      watermark: watermark,
      includeWeather: includeWeather,
      wordCount: wordCount,
    );
  }

  double get contentWidth => widthDp - horizontalPadding * 2;

  static const double horizontalPadding = 24;
  static const double topPadding = 28;
  static const double bottomPadding = 20;
  static const BorderRadius blockRadius = BorderRadius.all(Radius.circular(8));
}
