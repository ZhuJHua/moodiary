import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  late BuildContext page;
  late int taps;

  Future<void> pumpWindow(WidgetTester tester, {bool observe = false}) {
    taps = 0;
    return tester.pumpWidget(
      MuiTestApp(
        navigatorObservers: [
          if (observe)
            MBlockingTaskObserver(
              coversTasks: (route) => route.settings.name == '/lock',
            ),
        ],
        home: Builder(
          builder: (context) {
            page = context;
            return GestureDetector(
              behavior: .opaque,
              onTap: () => taps++,
              child: const SizedBox.expand(),
            );
          },
        ),
      ),
    );
  }

  group('MBlockingTask', () {
    testWidgets(
      'blocks taps, back navigation, and keyboard focus until done() completes',
      (tester) async {
        final node = FocusNode();
        addTearDown(node.dispose);
        var activations = 0;
        await tester.pumpWidget(
          MuiTestApp(
            home: MScaffold(
              body: MInkWell(
                focusNode: node,
                onTap: () => activations++,
                child: const Text('Run'),
              ),
            ),
          ),
        );
        node.requestFocus();
        await tester.pump();

        final task = MBlockingTask.run(
          tester.element(find.text('Run')),
          label: 'Saving',
        );
        await tester.pump();
        expect(find.text('Saving'), findsOneWidget);
        expect(find.byType(MSpinner), findsOneWidget);

        await tester.tapAt(tester.getCenter(find.text('Run')));
        await tester.binding.handlePopRoute();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect(activations, 0);
        expect(find.text('Saving'), findsOneWidget);

        // done() is idempotent and restores focus and input.
        final done = task.done();
        final again = task.done();
        await tester.pumpAndSettle();
        await Future.wait([done, again]);
        expect(find.text('Saving'), findsNothing);
        expect(node.hasPrimaryFocus, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        expect(activations, 1);
      },
    );

    testWidgets('cleans up blocking barrier when async work throws', (
      tester,
    ) async {
      await pumpWindow(tester);
      Object? error;
      final task = MBlockingTask.run(page, label: 'Uploading');
      await tester.pump();
      try {
        throw StateError('network failed');
      } catch (e) {
        error = e;
      } finally {
        final done = task.done();
        await tester.pumpAndSettle();
        await done;
      }

      expect(error, isStateError);
      expect(find.text('Uploading'), findsNothing);
      await tester.tapAt(const Offset(8, 8));
      expect(taps, 1);
    });

    testWidgets('manages concurrent tasks independently', (tester) async {
      await pumpWindow(tester);
      final first = MBlockingTask.run(page, label: 'First');
      final second = MBlockingTask.run(page, label: 'Second');
      await tester.pump();
      expect(find.text('Second'), findsOneWidget);
      final firstDone = first.done();
      await tester.pump();
      await firstDone;
      expect(find.text('Second'), findsOneWidget);
      final secondDone = second.done();
      await tester.pumpAndSettle();
      await secondDone;
      expect(Navigator.of(page).canPop(), isFalse);
    });

    testWidgets(
      'MBlockingTaskObserver blocks pushed routes and yields to covering routes',
      (tester) async {
        await pumpWindow(tester, observe: true);
        final navigator = Navigator.of(page);
        final task = MBlockingTask.run(page, label: 'Exporting');

        navigator.push<void>(
          MPageRoute(
            builder: (_) => MScaffold(
              body: GestureDetector(
                behavior: .opaque,
                onTap: () => taps++,
                child: const SizedBox.expand(child: Text('Next')),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        await tester.tapAt(const Offset(8, 8));
        expect(find.text('Exporting'), findsOneWidget);
        expect(taps, 0);

        navigator.push<void>(
          MPageRoute(
            settings: const RouteSettings(name: '/lock'),
            builder: (_) => const MScaffold(body: Text('Locked')),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Locked'), findsOneWidget);
        expect(find.text('Exporting'), findsNothing);

        final done = task.done();
        await tester.pumpAndSettle();
        await done;
        expect(find.text('Locked'), findsOneWidget);
      },
    );
  });
}
