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
  AlertStyle alert(Color foreground, Color fill, IconData icon) =>
      AlertStyle(color: foreground, backgroundColor: fill, icon: icon);
  return GptMarkdownThemeData(
    brightness: theme.brightness,
    highlightColor: colors.textMuted.withAlpha(50),
    h1: text.headlineLarge.text,
    h2: text.headlineMedium.text,
    h3: text.headlineSmall.text,
    h4: text.titleLarge.text,
    h5: text.titleMedium.text,
    h6: text.titleSmall.text,
    hrLineColor: colors.divider,
    linkColor: colors.accentText,
    linkHoverColor: colors.accentText,
    inlineCode: InlineCodeStyle(
      color: colors.text,
      backgroundColor: colors.text.withValues(alpha: dark ? 0.14 : 0.10),
      borderColor: colors.text.withValues(alpha: dark ? 0.34 : 0.28),
    ),
    styleSheet: GptMarkdownStyleSheet(
      blockQuote: BlockQuoteStyle(barColor: colors.divider),
      table: TableStyle(
        borderColor: colors.divider,
        headerBackground: colors.fillStronger,
      ),
      sourceTag: SourceTagStyle(
        backgroundColor: colors.fillStronger,
        textStyle: text.labelSmall.text,
      ),
      highlight: HighlightStyle(
        backgroundColor: colors.accent.withValues(alpha: .16),
        color: colors.text,
      ),
      alert: AlertStyle(
        note: alert(colors.info.onSubtle, colors.info.subtle, LucideIcons.info),
        tip: alert(
          colors.success.onSubtle,
          colors.success.subtle,
          LucideIcons.lightbulb,
        ),
        important: alert(
          colors.accentText,
          colors.accent.withValues(alpha: dark ? 0.12 : 0.08),
          LucideIcons.messageSquareWarning,
        ),
        warning: alert(
          colors.warning.onSubtle,
          colors.warning.subtle,
          LucideIcons.triangleAlert,
        ),
        caution: alert(
          colors.danger.onSubtle,
          colors.danger.subtle,
          LucideIcons.octagonAlert,
        ),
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
    final border = Border.all(color: colors.border, width: 1.5);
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
                              ? .all(color: colors.text, width: 5)
                              : border,
                        )
                      : BoxDecoration(
                          borderRadius: .circular(5),
                          color: checked ? colors.text : null,
                          border: checked ? null : border,
                        ),
                  child: checked && !radio
                      ? Icon(
                          LucideIcons.check,
                          size: 14,
                          color: colors.background,
                        )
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
