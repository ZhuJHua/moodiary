import 'package:mui/mui.dart';

class AdaptiveText extends StatelessWidget {
  final String text;
  final TextStyle? style;
  final double? maxWidth;

  const AdaptiveText(this.text, {super.key, this.style, this.maxWidth});

  @override
  Widget build(BuildContext context) {
    final textScaler = MediaQuery.textScalerOf(context);
    final textDirection = Directionality.of(context);
    final effectiveStyle = DefaultTextStyle.of(context).style.merge(style);
    return LayoutBuilder(
      builder: (context, constraints) {
        final textPainter = TextPainter(
          text: TextSpan(text: text, style: effectiveStyle),
          textDirection: textDirection,
          maxLines: 1,
          textScaler: textScaler,
        )..layout(maxWidth: maxWidth ?? constraints.maxWidth);
        final overflows = textPainter.didExceedMaxLines;
        final height = textPainter.height;
        textPainter.dispose();
        if (!overflows) {
          return Text(text, style: style, maxLines: 1, overflow: .ellipsis);
        }
        // Under pointer density a scrolling marquee is noise in a dense
        // layout: truncate and reveal the full text on hover or focus.
        if (context.theme.density.mode == MuiDensityMode.pointer) {
          return MTooltip(
            message: text,
            excludeFromSemantics: true,
            child: Text(text, style: style, maxLines: 1, overflow: .ellipsis),
          );
        }
        return SizedBox(
          height: height,
          width: maxWidth ?? constraints.maxWidth,
          child: Marquee(
            text: text,
            textDirection: textDirection,
            velocity: 20,
            blankSpace: 20,
            textScaler: textScaler,
            pauseAfterRound: const Duration(seconds: 1),
            accelerationDuration: const Duration(seconds: 1),
            accelerationCurve: Curves.linear,
            decelerationDuration: const Duration(milliseconds: 300),
            decelerationCurve: Curves.easeOut,
            style: style,
          ),
        );
      },
    );
  }
}

extension StringExt on String {
  String removeLineBreaks() => replaceAll(RegExp(r'\s*[\r\n]+\s*'), ' ');
}

class AnimatedText extends StatelessWidget {
  const AnimatedText(
    this.text, {
    super.key,
    required this.style,
    this.placeholder = '...',
  });

  final String placeholder;
  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      child: text.trim().isEmpty
          ? Text(placeholder, key: const ValueKey('empty'), style: style)
          : Text(text, key: const ValueKey('text'), style: style),
    );
  }
}
