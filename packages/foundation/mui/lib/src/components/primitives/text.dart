import 'package:mui/mui.dart';
import 'package:mui/src/themes/typography.dart';

class AdaptiveText extends StatelessWidget {
  final String text;
  final TextStyle? style;
  final double? maxWidth;

  const AdaptiveText(this.text, {super.key, this.style, this.maxWidth});

  @override
  Widget build(BuildContext context) {
    final textScaler = MediaQuery.textScalerOf(context);
    final textDirection = Directionality.of(context);
    final label = Text(text, style: style, maxLines: 1, overflow: .ellipsis);
    final plain = maxWidth == null
        ? label
        : ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth!),
            child: label,
          );
    final pointer = context.theme.density.mode == MuiDensityMode.pointer;
    if (text.isEmpty || (!pointer && MediaQuery.disableAnimationsOf(context))) {
      return plain;
    }
    final effectiveStyle = resolveAccessibleTextStyle(context, style);
    // Measure once: width changes can rerun the builder with the same text.
    late final naturalWidth = () {
      final painter = TextPainter(
        text: TextSpan(text: text, style: effectiveStyle),
        textDirection: textDirection,
        textScaler: textScaler,
        maxLines: 1,
      )..layout();
      final width = painter.didExceedMaxLines ? double.infinity : painter.width;
      painter.dispose();
      return width;
    }();
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.constrainWidth(maxWidth ?? double.infinity);
        if (!width.isFinite || naturalWidth <= width) return plain;
        // Pointer density truncates and reveals the full text on hover or
        // focus.
        if (pointer) {
          return MTooltip(
            message: text,
            excludeFromSemantics: true,
            child: plain,
          );
        }
        return SizedBox(
          width: width,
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
  static final _lineBreaks = RegExp(r'\s*[\r\n]+\s*');
  String removeLineBreaks() => replaceAll(_lineBreaks, ' ');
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
      duration: context.motion(context.theme.motion.medium),
      child: text.trim().isEmpty
          ? Text(placeholder, key: const ValueKey('empty'), style: style)
          : Text(text, key: const ValueKey('text'), style: style),
    );
  }
}
