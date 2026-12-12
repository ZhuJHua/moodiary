import 'package:mui/mui.dart';
import 'package:mui_example/kit.dart';

class Feedbacks extends StatefulWidget {
  const Feedbacks({super.key});

  @override
  State<Feedbacks> createState() => _FeedbacksState();
}

class _FeedbacksState extends State<Feedbacks> {
  var _skeleton = true;
  var _done = false;

  @override
  Widget build(BuildContext context) => DemoPage(
    sections: [
      Section(
        'Toast 与 Snackbar',
        children: [
          Specimens([
            Opener('info', (_) {
              toast.info(message: '已复制到剪贴板');
              return null;
            }),
            Opener('success', (_) {
              toast.success(message: '已保存');
              return null;
            }),
            Opener('error', (_) {
              toast.error(message: '保存失败');
              return null;
            }),
            Opener('带撤销', (c) {
              MSnackbar.show(
                c,
                message: '已移入回收站',
                icon: LucideIcons.trash2,
                action: MSnackbarAction(
                  label: '撤销',
                  onPressed: () => say('撤销'),
                ),
              );
              return null;
            }),
            Opener('常驻可关', (c) {
              MSnackbar.show(c, message: '常驻通知：键盘可聚焦关闭按钮', duration: null);
              return null;
            }),
            Opener('阻塞任务', (c) async {
              final task = MBlockingTask.run(c, label: '正在处理');
              await Future<void>.delayed(const Duration(seconds: 2));
              task.done();
              return '完成';
            }),
          ]),
        ],
      ),
      Section(
        '触感反馈',
        children: [
          Specimens([
            for (final type in MHapticType.values)
              MChip(
                label: type.name,
                onTap: () {
                  MHaptics.trigger(context, type);
                  say('haptic: ${type.name}');
                },
              ),
          ]),
        ],
      ),
      Section(
        'MCallout',
        children: [
          for (final level in MCalloutLevel.values)
            MCallout(
              level: level,
              title: level.name,
              message: '这里是一条${level.name}说明，文字较长时会换行显示在图标右侧。',
              actionLabel: level == MCalloutLevel.warning ? '处理' : null,
              onAction: level == MCalloutLevel.warning
                  ? () => say('callout')
                  : null,
              onDismiss: level == MCalloutLevel.info
                  ? () => say('dismiss')
                  : null,
            ),
        ],
      ),
      Section(
        '进度',
        children: [
          Specimens([
            const MSpinner(size: MSpinner.xs),
            const MSpinner(),
            MSpinner(done: _done),
            MButton(
              label: _done ? '重置' : '完成',
              variant: MButtonVariant.plain,
              onPressed: () => setState(() => _done = !_done),
            ),
          ]),
          const MProgressBar(value: .6),
          const MProgressBar(),
          const MProgressBar.thin(value: .3),
        ],
      ),
      const Section(
        'MBadge',
        children: [
          Specimens([
            MBadge(child: Icon(LucideIcons.bell)),
            MBadge(count: 3, child: Icon(LucideIcons.bell)),
            MBadge(count: 120, child: Icon(LucideIcons.bell)),
            MBadge(
              count: 8,
              tone: MBadgeTone.neutral,
              child: Icon(LucideIcons.bell),
            ),
            MBadge.inline(count: 12),
          ]),
        ],
      ),
      Section(
        'MSkeleton',
        children: [
          Specimens([
            MSwitch(
              value: _skeleton,
              semanticLabel: '骨架',
              onChanged: (next) => setState(() => _skeleton = next),
            ),
            const Text('加载中'),
          ]),
          MSkeleton(
            enabled: _skeleton,
            child: Column(
              children: [
                for (var index = 0; index < 3; index++)
                  MListTile(
                    leading: const Icon(LucideIcons.fileText),
                    title: '这里是标题 $index',
                    subtitle: '这里是稍长一点的副标题',
                    isFirst: index == 0,
                    isLast: index == 2,
                  ),
              ],
            ),
          ),
        ],
      ),
      const Section(
        'MDivider',
        children: [
          MDivider(),
          MDivider(label: '更早'),
        ],
      ),
    ],
  );
}
