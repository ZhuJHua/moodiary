import 'package:gpt_markdown/gpt_markdown.dart';
import 'package:moodiary_assistant/src/presentation/chat/markdown_code_block.dart';
import 'package:mui/mui.dart';

class AssistantMarkdown extends StatelessWidget {
  const AssistantMarkdown(
    this.data, {
    super.key,
    required this.style,
    this.images = true,
  });

  final String data;
  final TextStyle style;
  final bool images;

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
        imageBuilder: (_, url, width, height) => images
            ? _MarkdownImage(url: url, width: width, height: height)
            : const Icon(LucideIcons.imageOff, size: 18),
        checkboxBuilder: (_, checked, label, _) =>
            _Marker(checked: checked, label: label),
        radioOptionBuilder: (_, selected, label, _) =>
            _Marker(checked: selected, label: label, radio: true),
      ),
    );
  }
}

final _themes = Expando<GptMarkdownThemeData>('assistant markdown');

// Set every color: the package falls back to an absent Material theme.
GptMarkdownThemeData _themeOf(MuiThemeData theme) {
  final colors = theme.colors;
  final text = theme.typography;
  AlertStyle alert(Color foreground, Color fill, IconData icon) =>
      AlertStyle(color: foreground, backgroundColor: fill, icon: icon);
  return GptMarkdownThemeData(
    brightness: theme.brightness,
    highlightColor: colors.fill,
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
      backgroundColor: colors.fill,
      borderColor: colors.border,
    ),
    styleSheet: GptMarkdownStyleSheet(
      blockQuote: BlockQuoteStyle(barColor: colors.divider),
      table: TableStyle(
        borderColor: colors.divider,
        headerBackground: colors.fillSubtle,
      ),
      sourceTag: SourceTagStyle(
        backgroundColor: colors.fill,
        textStyle: text.labelSmall.text,
      ),
      highlight: HighlightStyle(
        backgroundColor: colors.accentSoft,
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
          colors.onAccentSoft,
          colors.accentSoft,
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
                      : MuiShape.decoration(
                          borderRadius: .circular(MuiRadius.forHeight(18)),
                          color: checked ? colors.text : null,
                          side: checked
                              ? BorderSide.none
                              : BorderSide(color: colors.border, width: 1.5),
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

class _MarkdownImage extends StatelessWidget {
  const _MarkdownImage({required this.url, this.width, this.height});

  final String url;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final colors = theme.colors;
    final radius = theme.containerBorderRadius(.group);
    return MClip(
      borderRadius: radius,
      child: Image.network(
        url,
        width: width,
        height: height,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => DecoratedBox(
          decoration: MuiShape.decoration(
            color: colors.fillSubtle,
            borderRadius: radius,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Icon(
              LucideIcons.imageOff,
              size: 18,
              color: colors.textMuted,
            ),
          ),
        ),
      ),
    );
  }
}
