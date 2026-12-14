import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  Future<void> pumpHost(
    WidgetTester tester, {
    Size size = const Size(400, 800),
    Widget? body,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);

    final navigatorKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MuiTestApp(
        navigatorKey: navigatorKey,
        builder: (_, child) =>
            MToastHost(navigatorKey: navigatorKey, child: child!),
        home: MScaffold(body: body ?? const SizedBox.expand()),
      ),
    );
  }

  group('toast', () {
    testWidgets('is a safe no-op without a mounted MToastHost', (tester) async {
      expect(() => toast.info(message: 'Hello'), returnsNormally);
      final task = toast.block();
      await task.done();
    });

    testWidgets('shows info, success, and error variants and replaces active', (
      tester,
    ) async {
      await pumpHost(tester);

      toast.info(message: 'Copied');
      await tester.pump();
      expect(find.text('Copied'), findsOneWidget);
      expect(find.byIcon(LucideIcons.info), findsOneWidget);

      toast.success(message: 'Saved');
      await tester.pump();
      expect(find.text('Copied'), findsNothing);
      expect(find.text('Saved'), findsOneWidget);
      expect(find.byIcon(LucideIcons.circleCheck), findsOneWidget);

      toast.error(message: 'Failed');
      await tester.pump();
      expect(find.text('Saved'), findsNothing);
      expect(find.text('Failed'), findsOneWidget);
      expect(find.byIcon(LucideIcons.circleAlert), findsOneWidget);
    });

    testWidgets('auto-dismisses after duration and pauses on hold or hover', (
      tester,
    ) async {
      await pumpHost(tester);

      toast.info(message: 'Auto');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 2500));
      expect(find.text('Auto'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(find.text('Auto'), findsNothing);

      toast.info(message: 'Hold me');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      final finger = await tester.startGesture(
        tester.getCenter(find.text('Hold me')),
      );
      await tester.pump(const Duration(seconds: 4));
      expect(find.text('Hold me'), findsOneWidget);
      await finger.up();
      await tester.pump(const Duration(milliseconds: 2700));
      await tester.pumpAndSettle();
      expect(find.text('Hold me'), findsNothing);

      toast.info(message: 'Hover me');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(find.text('Hover me')));
      await tester.pump(const Duration(seconds: 4));
      expect(find.text('Hover me'), findsOneWidget);
      await mouse.moveTo(Offset.zero);
      await tester.pump(const Duration(milliseconds: 2700));
      await tester.pumpAndSettle();
      expect(find.text('Hover me'), findsNothing);
    });

    testWidgets(
      'dismisses on tap or swipe and passes pointers through to page',
      (tester) async {
        var taps = 0;
        await pumpHost(
          tester,
          body: Center(
            child: MButton(label: 'Action', onPressed: () => taps++),
          ),
        );

        toast.success(message: 'Synced');
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text('Action'));
        await tester.pump();
        expect(taps, 1);
        expect(find.text('Synced'), findsOneWidget);

        await tester.tap(find.text('Synced'));
        await tester.pumpAndSettle();
        expect(find.text('Synced'), findsNothing);

        toast.info(message: 'Swipe up');
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.drag(find.text('Swipe up'), const Offset(0, -40));
        await tester.pumpAndSettle();
        expect(find.text('Swipe up'), findsNothing);
      },
    );
  });
}
