import 'package:mui/mui.dart';
import 'package:mui_example/kit.dart';

Future<void> showDemoSettings(BuildContext context) => MSheet.show<void>(
  context,
  builder: (_) => const MSheetScaffold<void>(
    title: '外观',
    icon: LucideIcons.slidersHorizontal,
    child: _Settings(),
  ),
);

class _Settings extends StatelessWidget {
  const _Settings();

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: settings,
    builder: (context, value, _) {
      void set({
        Brightness? Function()? brightness,
        MuiAccent? accent,
        MuiDensity? Function()? density,
        double? textScale,
      }) => settings.value = DemoSettings(
        brightness: brightness == null ? value.brightness : brightness(),
        accent: accent ?? value.accent,
        density: density == null ? value.density : density(),
        textScale: textScale ?? value.textScale,
      );
      final seed = value.accent.seed;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          const MFormSection('明暗'),
          MSegmentedControl<Brightness?>(
            options: const [
              MSegmentOption(value: null, label: '跟随系统'),
              MSegmentOption(value: Brightness.light, label: '浅色'),
              MSegmentOption(value: Brightness.dark, label: '深色'),
            ],
            selected: value.brightness,
            onChanged: (next) => set(brightness: () => next),
          ),
          const MFormSection('强调色'),
          MSwitchField(
            label: '黑白灰',
            value: seed == null,
            onChanged: (neutral) => set(
              accent: neutral
                  ? const MuiAccent.neutral()
                  : MuiAccent.seeded(kAccentSwatches[3]),
            ),
          ),
          MSwatchRow(
            swatches: kAccentSwatches,
            selected: seed ?? const Color(0x00000000),
            onSelected: (color) => set(accent: MuiAccent.seeded(color)),
          ),
          const MFormSection('密度'),
          MSegmentedControl<MuiDensityMode?>(
            options: const [
              MSegmentOption(value: null, label: '自动'),
              MSegmentOption(value: MuiDensityMode.touch, label: '触摸'),
              MSegmentOption(value: MuiDensityMode.pointer, label: '指针'),
            ],
            selected: value.density?.mode,
            onChanged: (mode) => set(
              density: () => switch (mode) {
                null => null,
                MuiDensityMode.touch => const MuiDensity.touch(),
                MuiDensityMode.pointer => const MuiDensity.pointer(),
              },
            ),
          ),
          const MFormSection('字号'),
          MSegmentedControl<double>(
            options: const [
              MSegmentOption(value: 1, label: '1×'),
              MSegmentOption(value: 1.3, label: '1.3×'),
              MSegmentOption(value: 2, label: '2×'),
            ],
            selected: value.textScale,
            onChanged: (scale) => set(textScale: scale),
          ),
        ],
      );
    },
  );
}
