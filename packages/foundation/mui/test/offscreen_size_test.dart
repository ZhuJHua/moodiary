import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

Widget _block({required bool expanded, required double screenWidth}) =>
    Container(
      constraints: BoxConstraints(maxWidth: screenWidth * 0.82),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(width: 120, height: 30),
          if (expanded)
            const Padding(
              padding: EdgeInsets.fromLTRB(12, 0, 12, 10),
              child: Text(
                '这是一段很长的思考过程，长到必须换很多行才放得下。'
                '它的高度完全取决于可用宽度：宽度给窄了，行数就多，量出来的高度就偏大。'
                '这条测试要钉住的就是——离屏量出来的展开高度差，必须等于真实渲染出来的差值。',
              ),
            ),
        ],
      ),
    );

void main() {
  const screenWidth = 400.0;
  late BuildContext hostContext;

  Future<void> pumpHost(
    WidgetTester tester, {
    MuiRadii radii = const MuiRadii(),
  }) async {
    await tester.pumpWidget(
      MuiTestApp(
        radii: radii,
        home: MScaffold(
          body: Builder(
            builder: (context) {
              hostContext = context;
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );
  }

  Size measureOnce(Widget widget, {required Size viewSize}) {
    final measurer = OffscreenMeasurer(hostContext, viewSize: viewSize);
    try {
      return measurer.measure(widget);
    } finally {
      measurer.dispose();
    }
  }

  testWidgets(
    'measures fixed and wrapped text sizes without mounting in the tree',
    (tester) async {
      await pumpHost(tester);
      expect(
        measureOnce(
          const SizedBox(width: 120, height: 48),
          viewSize: const Size(400, double.infinity),
        ),
        const Size(120, 48),
      );
      expect(find.byType(SizedBox), findsOneWidget);

      const text = Text('这是一段会换行的长文本，用来验证高度是量出来的而不是估出来的。');
      final narrow = measureOnce(
        text,
        viewSize: const Size(120, double.infinity),
      );
      final wide = measureOnce(
        text,
        viewSize: const Size(600, double.infinity),
      );
      expect(narrow.width, lessThanOrEqualTo(120));
      expect(narrow.height, greaterThan(wide.height));
    },
  );

  testWidgets('propagates host theme into offscreen measurements', (
    tester,
  ) async {
    await pumpHost(tester, radii: const MuiRadii(lg: 37));
    final size = measureOnce(
      Builder(
        builder: (context) =>
            SizedBox(height: 10, width: context.theme.radii.lg),
      ),
      viewSize: const Size(400, double.infinity),
    );
    expect(size.width, 37);
  });

  testWidgets('reuses scaffold across measurements without leaking State', (
    tester,
  ) async {
    await pumpHost(tester);
    final log = <int>[];
    final measurer = OffscreenMeasurer(
      hostContext,
      viewSize: const Size(400, double.infinity),
    );
    addTearDown(measurer.dispose);

    expect(
      measurer.measure(_InitProbe(id: 1, height: 30, log: log)).height,
      30,
    );
    expect(
      measurer.measure(_InitProbe(id: 2, height: 70, log: log)).height,
      70,
    );
    expect(
      measurer
          .measure(const MSelectionArea(child: SizedBox(width: 50, height: 44)))
          .height,
      44,
    );
    expect(log, [1, 2, -1, -2]);
    expect(find.byType(_InitProbe), findsNothing);
  });

  testWidgets('offscreen expansion delta matches rendered height delta', (
    tester,
  ) async {
    Future<double> realHeight(bool expanded) async {
      await tester.pumpWidget(
        MuiTestApp(
          home: MScaffold(
            body: SizedBox(
              width: screenWidth,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Builder(
                  builder: (context) {
                    hostContext = context;
                    return _block(expanded: expanded, screenWidth: screenWidth);
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return tester.getSize(find.byType(Column)).height;
    }

    final realDelta = await realHeight(true) - await realHeight(false);
    expect(realDelta, greaterThan(0));

    final measurer = OffscreenMeasurer(
      hostContext,
      viewSize: const Size(screenWidth, double.infinity),
    );
    addTearDown(measurer.dispose);
    final offscreenDelta =
        measurer
            .measure(_block(expanded: true, screenWidth: screenWidth))
            .height -
        measurer
            .measure(_block(expanded: false, screenWidth: screenWidth))
            .height;
    expect(offscreenDelta, moreOrLessEquals(realDelta, epsilon: 0.5));
  });
}

class _InitProbe extends StatefulWidget {
  const _InitProbe({required this.id, required this.height, required this.log});

  final int id;
  final double height;
  final List<int> log;

  @override
  State<_InitProbe> createState() => _InitProbeState();
}

class _InitProbeState extends State<_InitProbe> {
  @override
  void initState() {
    super.initState();
    widget.log.add(widget.id);
  }

  @override
  void dispose() {
    widget.log.add(-widget.id);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      SizedBox(width: 100, height: widget.height);
}
