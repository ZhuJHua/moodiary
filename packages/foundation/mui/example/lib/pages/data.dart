import 'package:mui/mui.dart';
import 'package:mui_example/kit.dart';

class DataDisplay extends StatefulWidget {
  const DataDisplay({super.key});

  @override
  State<DataDisplay> createState() => _DataDisplayState();
}

class _DataDisplayState extends State<DataDisplay> {
  DateTime? _day;
  static final _end = DateTime(2026, 12, 3);
  static final _levels = {
    for (var offset = 0; offset < 365; offset++)
      if ((offset * 7919) % 11 > 3)
        DateTime(2026, 12, 3 - offset): (offset * 7919) % 5,
  };

  @override
  Widget build(BuildContext context) => DemoPage(
    sections: [
      Section(
        'MHeatmap',
        children: [
          MSurface(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                MHeatmap(
                  endDate: _end,
                  levels: _levels,
                  selected: _day,
                  monthLabel: (month) => '${month.month}月',
                  semanticsLabel: '过去一年',
                  onDaySelected: (day) => setState(() => _day = day),
                ),
                const Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: MHeatmapLegend(lessLabel: '少', moreLabel: '多'),
                ),
              ],
            ),
          ),
        ],
      ),
      Section(
        'MLineChart',
        children: [
          MSurface(
            padding: const EdgeInsets.all(16),
            child: MLineChart(
              values: const [3, 4, null, 2, 3, 5, 4, 4, 3, 5],
              yMin: 1,
              yMax: 5,
              baseline: 3,
              yLabelBuilder: (tick) => Text('$tick'),
              xLabels: const [(0, '周一'), (4, '周五'), (9, '周三')],
              pointColor: (_, _) => context.theme.colors.accent,
              semanticsLabel: '心情曲线',
            ),
          ),
        ],
      ),
      Section(
        'MEmptyState',
        children: [
          MEmptyState(
            icon: LucideIcons.bookOpen,
            title: '还没有日记',
            description: '写下今天想记住的事。',
            action: MButton(label: '写日记', onPressed: () => say('写日记')),
          ),
        ],
      ),
      const Section(
        'MTag',
        children: [
          Specimens([
            MTag(label: '草稿'),
            MTag(label: '已选', icon: LucideIcons.check, tone: .selected),
            MTag(label: '失败', tone: .danger),
            MTag(label: '预览', tone: .inverse),
          ]),
        ],
      ),
      Section(
        'MSurface',
        children: [
          Specimens([
            for (final level in MSurfaceLevel.values)
              SizedBox(
                width: 112,
                child: MSurface(
                  level: level,
                  padding: const EdgeInsets.all(16),
                  onTap: () => say(level.name),
                  child: Text(level.name),
                ),
              ),
          ]),
        ],
      ),
      const Section(
        'MNoticeItem 与文件图标',
        children: [
          MNoticeItem(
            icon: LucideIcons.shieldCheck,
            title: '本地优先',
            body: '日记只保存在这台设备上。',
          ),
          Specimens([
            FileTypeIcon('pdf'),
            FileTypeIcon('docx'),
            FileTypeIcon('md'),
            FileTypeIcon('png'),
          ]),
        ],
      ),
    ],
  );
}
