import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  group('MHitTarget', () {
    testWidgets(
      'expands touch hit area, yields mouse clicks behind, and ignores drag-out',
      (tester) async {
        var expanded = 0;
        var behind = 0;
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        addTearDown(mouse.removePointer);
        await tester.pumpWidget(
          MInputScope(
            child: Stack(
              textDirection: TextDirection.ltr,
              children: [
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => behind++,
                  ),
                ),
                Center(
                  child: MHitTarget(
                    onTap: () => expanded++,
                    tapPadding: const EdgeInsets.all(12),
                    child: const SizedBox.square(dimension: 24),
                  ),
                ),
              ],
            ),
          ),
        );
        final padded =
            tester.getTopLeft(find.byType(MHitTarget)) - const Offset(4, 4);
        await mouse.addPointer(location: padded);
        await mouse.down(padded);
        await mouse.up();
        expect((expanded, behind), (0, 1));

        await tester.tapAt(padded);
        expect((expanded, behind), (1, 1));

        // Mouse yields again immediately after touch.
        await mouse.down(padded);
        await mouse.up();
        expect((expanded, behind), (1, 2));

        // Dragging outside or canceling does not fire onTap.
        final center = tester.getCenter(find.byType(MHitTarget));
        final drag = await tester.startGesture(center);
        await drag.moveBy(const Offset(40, 0));
        await drag.up();
        expect(expanded, 1);
      },
    );
  });

  group('MInputScope', () {
    testWidgets('initial pointerKind follows defaultTargetPlatform', (
      tester,
    ) async {
      late MPointerKind kind;
      await tester.pumpWidget(
        MuiTestApp(
          home: Builder(
            builder: (context) {
              kind = MInputScope.pointerKindOf(context);
              return const SizedBox();
            },
          ),
        ),
      );
      final desktop = const {
        TargetPlatform.macOS,
        TargetPlatform.windows,
        TargetPlatform.linux,
      }.contains(defaultTargetPlatform);
      expect(kind, desktop ? MPointerKind.mouse : MPointerKind.touch);
    }, variant: TargetPlatformVariant.all());

    testWidgets(
      'tracks pointer kind and focusVisible without swallowing Shortcuts',
      (tester) async {
        var shortcuts = 0;
        late MPointerKind kind;
        late bool visible;
        await tester.pumpWidget(
          MuiTestApp(
            home: CallbackShortcuts(
              bindings: {
                const SingleActivator(LogicalKeyboardKey.tab): () =>
                    shortcuts++,
              },
              child: Focus(
                autofocus: true,
                child: Builder(
                  builder: (context) {
                    kind = MInputScope.pointerKindOf(context);
                    visible = MInputScope.focusVisibleOf(context);
                    return const SizedBox.expand();
                  },
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        final mouse = await tester.startGesture(
          const Offset(10, 10),
          kind: PointerDeviceKind.mouse,
        );
        await tester.pump();
        expect(kind, MPointerKind.mouse);
        await mouse.up();

        await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
        await tester.pump();
        expect(visible, isFalse);

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect((shortcuts, visible), (1, true));

        await tester.tapAt(const Offset(30, 30));
        await tester.pump();
        expect((kind, visible), (MPointerKind.touch, false));
      },
    );

    testWidgets(
      'caret keys inside EditableText keep focusVisible off while Tab turns it on',
      (tester) async {
        final controller = TextEditingController(text: 'hello');
        addTearDown(controller.dispose);
        var visible = false;
        await tester.pumpWidget(
          MuiTestApp(
            home: Column(
              children: [
                MField(controller: controller),
                Builder(
                  builder: (context) {
                    visible = MInputScope.focusVisibleOf(context);
                    return const SizedBox();
                  },
                ),
              ],
            ),
          ),
        );
        await tester.tap(find.byType(EditableText));
        await tester.pump();
        for (final key in [
          LogicalKeyboardKey.arrowLeft,
          LogicalKeyboardKey.home,
        ]) {
          await tester.sendKeyEvent(key);
          await tester.pump();
          expect(visible, isFalse);
        }
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(visible, isTrue);
      },
    );
  });

  group('cross-input accessibility', () {
    testWidgets(
      'controls accept touch, mouse, right-click, long-press, and keys in any density',
      (tester) async {
        final log = <String>[];
        Widget rowHost(MuiDensity density) => MuiTestApp(
          density: density,
          home: MScaffold(
            body: Center(
              child: MListTile(
                title: 'Row',
                onTap: () => log.add('tap'),
                contextMenu: [
                  MMenuEntry(
                    value: 0,
                    label: 'Rename',
                    onSelected: () => log.add('rename'),
                  ),
                ],
              ),
            ),
          ),
        );

        // Touch density: right-click opens menu; Escape closes bottom sheet.
        await tester.pumpWidget(rowHost(const MuiDensity.touch()));
        await tester.tap(
          find.text('Row'),
          kind: PointerDeviceKind.mouse,
          buttons: kSecondaryMouseButton,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Rename'));
        await tester.pumpAndSettle();
        final closed = MSheet.show<void>(
          tester.element(find.text('Row')),
          builder: (_) => const Text('sheet'),
        );
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.text('sheet'), findsNothing);
        await closed;

        // Pointer density: long-press opens menu; button answers touch, mouse, and keyboard.
        await tester.pumpWidget(rowHost(const MuiDensity.pointer()));
        await tester.longPress(find.text('Row'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Rename'));
        await tester.pumpAndSettle();
        expect(log, ['rename', 'rename']);

        var presses = 0;
        await tester.pumpWidget(
          MuiTestApp(
            density: const MuiDensity.pointer(),
            home: MScaffold(
              body: Center(
                child: MButton(
                  variant: .plain,
                  label: 'Go',
                  onPressed: () => presses++,
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Go'));
        await tester.tap(find.text('Go'), kind: PointerDeviceKind.mouse);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect(presses, 3);
      },
    );
  });
}
