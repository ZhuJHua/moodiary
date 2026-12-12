import 'dart:math' as math;

import 'package:mui/mui.dart';
import 'package:mui_example/kit.dart';

class Foundations extends StatelessWidget {
  const Foundations({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final c = theme.colors;
    final type = theme.typography;
    return DemoPage(
      sections: [
        Section(
          '强调色',
          children: [
            _Grid([
              _Swatch('accent', c.accent),
              _Swatch('onAccent', c.onAccent),
              _Swatch('accentHover', c.accentHover),
              _Swatch('accentText', c.accentText),
              _Swatch('accentSoftSubtle', c.accentSoftSubtle),
              _Swatch('accentSoft', c.accentSoft),
              _Swatch('accentSoftHover', c.accentSoftHover),
              _Swatch('accentSoftPressed', c.accentSoftPressed),
              _Swatch('onAccentSoft', c.onAccentSoft),
              _Swatch('chipSelected', c.chipSelected),
              _Swatch('chipSelectedHover', c.chipSelectedHover),
              _Swatch('chipSelectedPressed', c.chipSelectedPressed),
              _Swatch('onChipSelected', c.onChipSelected),
              _Swatch('accentBorder', c.accentBorder),
              _Swatch('accentBorderHover', c.accentBorderHover),
              _Swatch('selection', c.selection),
              _Swatch('focus', c.focus),
            ]),
            Specimens([
              _ContrastBadge('onAccent / accent', c.onAccent, c.accent),
              _ContrastBadge('accentText / bg', c.accentText, c.background),
              _ContrastBadge(
                'onChipSelected / chip',
                c.onChipSelected,
                Color.alphaBlend(c.chipSelected, c.background),
              ),
              _ContrastBadge('switchThumb / accent', c.switchThumb, c.accent),
              _ContrastBadge('text / bg', c.text, c.background),
              _ContrastBadge('textMuted / bg', c.textMuted, c.background),
            ]),
          ],
        ),
        Section(
          '表面与内容',
          children: [
            _Grid([
              _Swatch('background', c.background),
              _Swatch('fillSubtle', c.fillSubtle),
              _Swatch('fillTint', c.fillTint),
              _Swatch('fill', c.fill),
              _Swatch('fillHover', c.fillHover),
              _Swatch('fillPressed', c.fillPressed),
              _Swatch('raised', c.raised),
              _Swatch('overlay', c.overlay),
              _Swatch('onMedia', c.onMedia),
              _Swatch('selected', c.selected),
              _Swatch('onSelected', c.onSelected),
              _Swatch('thumb', c.thumb),
              _Swatch('switchThumb', c.switchThumb),
              _Swatch('text', c.text),
              _Swatch('textMuted', c.textMuted),
              _Swatch('border', c.border),
              _Swatch('borderHover', c.borderHover),
              _Swatch('divider', c.divider),
              _Swatch('inverse', c.inverse),
              _Swatch('onInverse', c.onInverse),
              _Swatch('scrim', c.scrim),
              _Swatch('shadow', c.shadow),
            ]),
          ],
        ),
        Section(
          '图表',
          children: [
            _Grid([
              _Swatch('chartIncoming', c.chartIncoming),
              _Swatch('chartOutgoing', c.chartOutgoing),
              _Swatch('chartLow', c.chartLow),
              _Swatch('chartHigh', c.chartHigh),
            ]),
          ],
        ),
        for (final status in MuiStatus.values)
          Section(
            status.name,
            children: [
              _Grid([
                _Swatch('solid', c.status(status).solid),
                _Swatch('solidHover', c.status(status).solidHover),
                _Swatch('onSolid', c.status(status).onSolid),
                _Swatch('subtle', c.status(status).subtle),
                _Swatch('subtleHover', c.status(status).subtleHover),
                _Swatch('subtlePressed', c.status(status).subtlePressed),
                _Swatch('onSubtle', c.status(status).onSubtle),
                _Swatch('text', c.status(status).text),
                _Swatch('border', c.status(status).border),
              ]),
            ],
          ),
        Section(
          '排版',
          children: [
            for (final (name, role) in [
              ('headlineMedium', type.headlineMedium),
              ('headlineSmall', type.headlineSmall),
              ('titleLarge', type.titleLarge),
              ('titleMedium', type.titleMedium),
              ('titleSmall', type.titleSmall),
              ('bodyLarge', type.bodyLarge),
              ('bodyMedium', type.bodyMedium),
              ('bodySmall', type.bodySmall),
              ('labelLarge', type.labelLarge),
              ('labelMedium', type.labelMedium),
              ('labelSmall', type.labelSmall),
            ])
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  SizedBox(
                    width: 128,
                    child: Text(name, style: type.labelSmall.textMuted),
                  ),
                  Expanded(child: Text('今天天气很好 Aa 123', style: role.text)),
                ],
              ),
          ],
        ),
        Section(
          '圆角与层级',
          children: [
            Specimens([
              for (final role in MuiContainer.values)
                SizedBox(
                  width: 112,
                  child: MSurface.outlined(
                    radius: theme.containerRadius(role),
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      '${role.name}\n${theme.containerRadius(role).round()}',
                    ),
                  ),
                ),
              const SizedBox(
                width: 112,
                child: MSurface.floating(
                  padding: EdgeInsets.all(16),
                  child: Text('floating'),
                ),
              ),
            ]),
          ],
        ),
      ],
    );
  }
}

class _Grid extends StatelessWidget {
  const _Grid(this.children);
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => GridView.extent(
    maxCrossAxisExtent: 180,
    mainAxisSpacing: 8,
    crossAxisSpacing: 8,
    childAspectRatio: 2.4,
    shrinkWrap: true,
    padding: EdgeInsets.zero,
    physics: const NeverScrollableScrollPhysics(),
    children: children,
  );
}

class _Swatch extends StatelessWidget {
  const _Swatch(this.name, this.color);
  final String name;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 8,
    children: [
      SizedBox.square(
        dimension: 24,
        child: MSurface.outlined(color: color, child: const SizedBox.expand()),
      ),
      Flexible(
        child: Text(name, style: context.theme.typography.labelMedium.text),
      ),
    ],
  );
}

class _ContrastBadge extends StatelessWidget {
  const _ContrastBadge(this.label, this.foreground, this.background);
  final String label;
  final Color foreground;
  final Color background;

  double _ratio() {
    final fg = Color.alphaBlend(foreground, background);
    final l1 = fg.computeLuminance();
    final l2 = background.computeLuminance();
    return (math.max(l1, l2) + 0.05) / (math.min(l1, l2) + 0.05);
  }

  @override
  Widget build(BuildContext context) {
    final ratio = _ratio();
    return MTag(
      label: '$label ${ratio.toStringAsFixed(2)}:1',
      tone: ratio >= 4.5 ? MTagTone.selected : MTagTone.neutral,
    );
  }
}
