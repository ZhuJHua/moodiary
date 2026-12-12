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
      final presets = {
        for (final accent in MuiAccent.values) accent.swatch: accent,
      };
      void set({
        Brightness? Function()? brightness,
        MuiAccent? accent,
        MuiDensity? Function()? density,
        double? textScale,
        bool? highContrast,
        bool? hapticsEnabled,
        TextDirection? textDirection,
      }) => settings.value = DemoSettings(
        brightness: brightness == null ? value.brightness : brightness(),
        accent: accent ?? value.accent,
        density: density == null ? value.density : density(),
        textScale: textScale ?? value.textScale,
        highContrast: highContrast ?? value.highContrast,
        hapticsEnabled: hapticsEnabled ?? value.hapticsEnabled,
        textDirection: textDirection ?? value.textDirection,
      );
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
          for (var start = 0; start < presets.length; start += 7)
            MSwatchRow(
              swatches: presets.keys.skip(start).take(7).toList(),
              selected: value.accent.swatch,
              labelFor: (color) => presets[color]!.name,
              onSelected: (color) => set(accent: presets[color]!),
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
          const MFormSection('高对比度与方向'),
          MSwitchField(
            label: '高对比度（contrastLevel = 1）',
            value: value.highContrast,
            onChanged: (next) => set(highContrast: next),
          ),
          MSwitchField(
            label: '触感反馈',
            value: value.hapticsEnabled,
            onChanged: (next) => set(hapticsEnabled: next),
          ),
          MSegmentedControl<TextDirection>(
            options: const [
              MSegmentOption(value: TextDirection.ltr, label: 'LTR'),
              MSegmentOption(value: TextDirection.rtl, label: 'RTL'),
            ],
            selected: value.textDirection,
            onChanged: (dir) => set(textDirection: dir),
          ),
        ],
      );
    },
  );
}
