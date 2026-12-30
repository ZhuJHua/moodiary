import 'dart:math';

import 'package:mui/mui.dart';

import 'mobile_toolbar_button.dart';

class MobilePanel extends StatelessWidget {
  const MobilePanel({super.key, required this.rows});

  final List<Widget> rows;

  static bool largeText(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(12) >= 12 * 1.3;

  static const gap = 6.0;

  static Widget cells(List<Widget> cells) => Row(
    spacing: gap,
    crossAxisAlignment: .stretch,
    children: [for (final cell in cells) Expanded(child: cell)],
  );

  static Widget row(double height, List<Widget> children) =>
      SizedBox(height: height, child: cells(children));

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      primary: false,
      padding: .fromLTRB(
        8,
        0,
        8,
        max(12, MediaQuery.viewPaddingOf(context).bottom),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(spacing: gap, children: rows),
        ),
      ),
    );
  }
}

class MobilePanelAction extends StatelessWidget {
  const MobilePanelAction({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
    this.horizontal = false,
    this.selected = false,
    this.primary = false,
    this.prominent = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final bool horizontal;
  final bool selected;
  final bool primary;
  final bool prominent;

  @override
  Widget build(BuildContext context) {
    final glyph = Icon(icon, size: prominent ? 28 : 20);
    final text = LayoutBuilder(
      builder: (context, constraints) {
        final narrow =
            constraints.maxWidth < MediaQuery.textScalerOf(context).scale(80);
        return FittedBox(
          fit: .scaleDown,
          child: Text(
            narrow ? label.replaceFirst(' ', '\n') : label,
            textAlign: .center,
          ),
        );
      },
    );
    return MobileToolbarButton(
      label: label,
      selected: selected,
      primary: primary,
      textRole: prominent || horizontal
          ? context.theme.typography.labelLarge
          : null,
      onTap: onTap,
      child: Padding(
        padding: const .all(4),
        child: horizontal
            ? Row(
                mainAxisAlignment: .center,
                spacing: 4,
                children: [
                  glyph,
                  Flexible(child: text),
                ],
              )
            : Column(
                mainAxisAlignment: .center,
                spacing: 5,
                children: [
                  glyph,
                  Flexible(child: text),
                ],
              ),
      ),
    );
  }
}
