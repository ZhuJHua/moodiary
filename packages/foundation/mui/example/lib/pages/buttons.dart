import 'package:mui/mui.dart';
import 'package:mui_example/kit.dart';

class Buttons extends StatelessWidget {
  const Buttons({super.key});

  @override
  Widget build(BuildContext context) => DemoPage(
    sections: [
      Section(
        'MButton 样式',
        children: [
          Specimens([
            for (final variant in MButtonVariant.values)
              MButton(
                label: variant.name,
                variant: variant,
                onPressed: () => say(variant.name),
              ),
          ]),
          Specimens([
            for (final variant in MButtonVariant.values)
              MButton(label: variant.name, variant: variant, onPressed: null),
          ]),
          Specimens([
            for (final variant in MButtonVariant.values)
              MButton(
                label: variant.name,
                variant: variant,
                busy: true,
                onPressed: () {},
              ),
          ]),
        ],
      ),
      Section(
        'MButton 尺寸',
        children: [
          Specimens([
            for (final size in MButtonSize.values)
              MButton(
                label: size.name,
                size: size,
                onPressed: () => say(size.name),
              ),
            for (final size in MButtonSize.values)
              MButton(
                label: size.name,
                size: size,
                variant: MButtonVariant.tonal,
                icon: const Icon(LucideIcons.plus),
                onPressed: () => say(size.name),
              ),
          ]),
          MButton(label: '撑满宽度', expand: true, onPressed: () => say('expand')),
        ],
      ),
      Section(
        'MIconButton',
        children: [
          Specimens([
            for (final size in MIconButtonSize.values)
              for (final shape in MIconButtonShape.values)
                MIconButton(
                  size: size,
                  shape: shape,
                  tooltip: '${size.name} ${shape.name}',
                  icon: const Icon(LucideIcons.star),
                  onPressed: () => say('icon ${size.name}'),
                ),
            const MIconButton(icon: Icon(LucideIcons.star), onPressed: null),
          ]),
        ],
      ),
      Section(
        'MCircleButton',
        children: [
          Specimens([
            for (final tone in MCircleButtonTone.values)
              MCircleButton(
                tone: tone,
                tooltip: tone.name,
                icon: const Icon(LucideIcons.arrowUp),
                onPressed: () => say(tone.name),
              ),
            const MCircleButton(icon: Icon(LucideIcons.arrowUp)),
            MCircleButtonGroup(
              axis: Axis.horizontal,
              items: [
                for (final (icon, tooltip) in [
                  (LucideIcons.plus, '放大'),
                  (LucideIcons.minus, '缩小'),
                  (LucideIcons.locate, '定位'),
                ])
                  MCircleButtonItem(
                    icon: Icon(icon),
                    tooltip: tooltip,
                    onPressed: () => say(tooltip),
                  ),
              ],
            ),
          ]),
        ],
      ),
      Section(
        'MFab',
        children: [
          Specimens([
            for (final tone in MFabTone.values) ...[
              for (final size in [MFabSize.regular, MFabSize.small])
                MFab(
                  heroTag: null,
                  tone: tone,
                  size: size,
                  tooltip: '${tone.name} ${size.name}',
                  icon: const Icon(LucideIcons.plus),
                  onPressed: () => say('fab'),
                ),
              MFab(
                heroTag: null,
                tone: tone,
                size: MFabSize.extended,
                icon: const Icon(LucideIcons.plus),
                label: const Text('新建'),
                onPressed: () => say('fab'),
              ),
            ],
          ]),
        ],
      ),
    ],
  );
}
