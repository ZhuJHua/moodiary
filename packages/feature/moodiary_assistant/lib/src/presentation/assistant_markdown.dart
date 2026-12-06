import 'package:gpt_markdown/gpt_markdown.dart';
import 'package:moodiary_assistant/src/presentation/markdown_code_block.dart';
import 'package:mui/mui.dart';

/// Markdown drawn with mui colors and controls.
class AssistantMarkdown extends StatelessWidget {
  const AssistantMarkdown(this.data, {super.key, required this.style});

  final String data;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return GptMarkdownTheme(
      gptThemeData: _themes[theme] ??= _themeOf(theme),
      child: GptMarkdown(
        data,
        style: style,
        codeBuilder: (_, name, code, _) =>
            MarkdownCodeBlock(name: name, code: code),
        checkboxBuilder: (_, checked, label, _) =>
            _Marker(checked: checked, label: label),
        radioOptionBuilder: (_, selected, label, _) =>
            _Marker(checked: selected, label: label, radio: true),
      ),
    );
  }
}

final _themes = Expando<GptMarkdownThemeData>('assistant markdown');

// Every color is set here: the package resolves missing ones against a
// Material theme, which the app does not have.
GptMarkdownThemeData _themeOf(MuiThemeData theme) {
  final colors = theme.colors;
  final text = theme.typography;
  final dark = theme.isDark;
  AlertStyle alert(Color color, IconData icon) => AlertStyle(
    color: color,
    backgroundColor: color.withValues(alpha: dark ? 0.12 : 0.08),
    icon: icon,
  );
  return GptMarkdownThemeData(
    brightness: theme.brightness,
    highlightColor: colors.onSurfaceVariant.withAlpha(50),
    h1: text.headlineLarge.onSurface,
    h2: text.headlineMedium.onSurface,
    h3: text.headlineSmall.onSurface,
    h4: text.titleLarge.onSurface,
    h5: text.titleMedium.onSurface,
    h6: text.titleSmall.onSurface,
    hrLineColor: colors.outlineVariant,
    linkColor: colors.primary,
    linkHoverColor: colors.primary,
    inlineCode: InlineCodeStyle(
      color: colors.onSurface,
      backgroundColor: colors.onSurface.withValues(alpha: dark ? 0.14 : 0.10),
      borderColor: colors.onSurface.withValues(alpha: dark ? 0.34 : 0.28),
    ),
    styleSheet: GptMarkdownStyleSheet(
      blockQuote: BlockQuoteStyle(barColor: colors.outlineVariant),
      table: TableStyle(
        borderColor: colors.outlineVariant,
        headerBackground: colors.surfaceContainerHighest,
      ),
      sourceTag: SourceTagStyle(
        backgroundColor: colors.surfaceContainerHighest,
        textStyle: text.labelSmall.onSurface,
      ),
      highlight: HighlightStyle(
        backgroundColor: colors.tertiaryContainer,
        color: colors.onTertiaryContainer,
      ),
      alert: AlertStyle(
        note: alert(theme.status(.info).color, LucideIcons.info),
        tip: alert(theme.status(.success).color, LucideIcons.lightbulb),
        important: alert(colors.primary, LucideIcons.messageSquareWarning),
        warning: alert(theme.status(.warning).color, LucideIcons.triangleAlert),
        caution: alert(colors.error, LucideIcons.octagonAlert),
      ),
    ),
  );
}

class _Marker extends StatelessWidget {
  const _Marker({
    required this.checked,
    required this.label,
    this.radio = false,
  });

  final bool checked, radio;
  final Widget label;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final border = Border.all(color: colors.outline, width: 1.5);
    return Row(
      mainAxisSize: .min,
      crossAxisAlignment: .baseline,
      textBaseline: .alphabetic,
      children: [
        Text.rich(
          WidgetSpan(
            alignment: .middle,
            child: Padding(
              padding: const .only(right: 8),
              child: Semantics(
                container: true,
                checked: checked,
                inMutuallyExclusiveGroup: radio,
                child: Container(
                  width: 18,
                  height: 18,
                  alignment: .center,
                  decoration: radio
                      ? BoxDecoration(
                          shape: .circle,
                          border: checked
                              ? .all(color: colors.onSurface, width: 5)
                              : border,
                        )
                      : BoxDecoration(
                          borderRadius: .circular(5),
                          color: checked ? colors.onSurface : null,
                          border: checked ? null : border,
                        ),
                  child: checked && !radio
                      ? Icon(LucideIcons.check, size: 14, color: colors.surface)
                      : null,
                ),
              ),
            ),
          ),
        ),
        Flexible(child: label),
      ],
    );
  }
}
