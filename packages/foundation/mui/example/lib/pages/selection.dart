import 'package:mui/mui.dart';
import 'package:mui_example/kit.dart';

class Selection extends StatefulWidget {
  const Selection({super.key});

  @override
  State<Selection> createState() => _SelectionState();
}

class _SelectionState extends State<Selection> {
  var _on = true;
  var _busy = false;
  var _segment = 0;
  var _chip = 0;
  var _bar = 0;
  var _slider = .4;
  var _step = 3.0;
  var _count = 8.0;
  var _seek = .3;
  var _seeking = false;
  final _removable = ['散步', '读书', '雨天'];

  Future<void> _slowToggle(bool next) async {
    setState(() => _busy = true);
    await Future<void>.delayed(const Duration(seconds: 2));
    if (mounted) {
      setState(() {
        _busy = false;
        _on = next;
      });
    }
  }

  @override
  Widget build(BuildContext context) => DemoPage(
    sections: [
      Section(
        'MSwitch',
        children: [
          Specimens([
            MSwitch(
              value: _on,
              semanticLabel: '开关',
              onChanged: (next) => setState(() => _on = next),
            ),
            const MSwitch(value: true, onChanged: null),
            const MSwitch(value: false, onChanged: null),
            MSwitch(
              value: _on,
              busy: _busy,
              semanticLabel: '慢开关',
              onChanged: _slowToggle,
            ),
            const Text('← 等 2 秒生效'),
          ]),
        ],
      ),
      Section(
        'MSegmentedControl',
        children: [
          MSegmentedControl<int>(
            options: const [
              MSegmentOption(value: 0, label: '周'),
              MSegmentOption(value: 1, label: '月'),
              MSegmentOption(value: 2, label: '年'),
            ],
            selected: _segment,
            onChanged: (next) => setState(() => _segment = next),
          ),
        ],
      ),
      Section(
        'MChip',
        children: [
          Specimens([
            for (final size in MChipSize.values)
              for (final variant in MChipVariant.values)
                MChip(
                  label: '${size.name} ${variant.name}',
                  size: size,
                  variant: variant,
                  selected: _chip == size.index * 2 + variant.index,
                  onTap: () =>
                      setState(() => _chip = size.index * 2 + variant.index),
                ),
          ]),
          Specimens([
            for (final tag in _removable)
              MChip(
                label: tag,
                selected: true,
                removeTooltip: '移除',
                onRemove: () => setState(() => _removable.remove(tag)),
              ),
          ]),
          MChipBar<int>(
            items: [
              for (var index = 0; index < 20; index++)
                MChipData(value: index, label: '分类 $index'),
            ],
            selected: _bar,
            onSelected: (next) => setState(() => _bar = next),
          ),
        ],
      ),
      Section(
        'MSlider',
        children: [
          MSlider(
            value: _slider,
            label: '${(_slider * 100).round()}',
            onChanged: (next) => setState(() => _slider = next),
          ),
          MSlider(
            value: _step,
            max: 5,
            divisions: 5,
            tickLabel: (index) => '${index + 1} 档',
            onChanged: (next) => setState(() => _step = next),
          ),
          MSlider(
            value: _count,
            min: 1,
            max: 16,
            divisions: 15,
            label: '${_count.round()}',
            tickLabel: (index) => switch (index + 1) {
              1 || 8 || 16 => '${index + 1}',
              _ => null,
            },
            onChanged: (next) => setState(() => _count = next),
          ),
          MSlider(value: _slider, onChanged: null),
          MSlider.compact(value: _slider),
        ],
      ),
      Section(
        'MSeekLine',
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              void seek(Offset position, {bool seeking = true}) => setState(() {
                _seeking = seeking;
                _seek = (position.dx / constraints.maxWidth).clamp(0, 1);
              });
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (d) => seek(d.localPosition, seeking: false),
                onHorizontalDragStart: (d) => seek(d.localPosition),
                onHorizontalDragUpdate: (d) => seek(d.localPosition),
                onHorizontalDragEnd: (_) => setState(() => _seeking = false),
                child: MSeekLine(
                  value: _seek,
                  pressed: _seeking,
                  label: '${(_seek * 100).round()}%',
                ),
              );
            },
          ),
        ],
      ),
      Section(
        'MSelectMark',
        children: [
          Specimens([
            for (final selected in [false, true])
              for (final enabled in [true, false])
                MSelectMark(selected: selected, enabled: enabled, size: 20),
          ]),
        ],
      ),
    ],
  );
}
