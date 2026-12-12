import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

void main() {
  testWidgets(
    'padded hits stay available to touch and yield mouse clicks to the sibling behind',
    (tester) async {
      var expanded = 0;
      var behind = 0;
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await tester.pumpWidget(const SizedBox.expand());
      final point =
          tester.getCenter(find.byType(SizedBox)) - const Offset(16, 16);
      await mouse.addPointer(location: point);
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
                  child: const SizedBox(width: 24, height: 24),
                ),
              ),
            ],
          ),
        ),
      );
      expect(
        point,
        tester.getTopLeft(find.byType(MHitTarget)) - const Offset(4, 4),
      );
      await mouse.down(point);
      await mouse.up();
      expect(expanded, 0);
      expect(behind, 1);
      await tester.tapAt(point);
      expect(expanded, 1);
      expect(behind, 1);
      await mouse.down(point);
      await mouse.up();
      expect(expanded, 1);
      expect(behind, 2);
      await mouse.removePointer();
    },
  );

  testWidgets(
    'MHitTarget does not fire on pointer down alone or drag outside',
    (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        MuiTestApp(
          home: Center(
            child: MHitTarget(
              onTap: () => taps++,
              tapPadding: const EdgeInsets.all(12),
              child: const SizedBox(width: 24, height: 24),
            ),
          ),
        ),
      );
      final center = tester.getCenter(find.byType(MHitTarget));
      final downOnly = await tester.startGesture(center);
      await tester.pump();
      expect(taps, 0);
      await downOnly.cancel();
      expect(taps, 0);

      final dragOut = await tester.startGesture(center);
      await dragOut.moveBy(const Offset(40, 0));
      await dragOut.up();
      await tester.pump();
      expect(taps, 0);

      await tester.tapAt(center);
      expect(taps, 1);
    },
  );

  testWidgets(
    'MHitTarget does not hijack sibling button taps and survives empty size',
    (tester) async {
      var targetTaps = 0;
      var siblingTaps = 0;
      final childSize = ValueNotifier<double>(0);
      addTearDown(childSize.dispose);
      await tester.pumpWidget(
        MuiTestApp(
          home: Center(
            child: SizedBox(
              width: 200,
              height: 200,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  ValueListenableBuilder<double>(
                    valueListenable: childSize,
                    builder: (_, dim, _) => MHitTarget(
                      onTap: () => targetTaps++,
                      tapPadding: const EdgeInsets.all(20),
                      child: SizedBox.square(dimension: dim),
                    ),
                  ),
                  Positioned(
                    right: 0,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => siblingTaps++,
                      child: const SizedBox(width: 40, height: 40),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      // Empty child cannot be tapped, and tapPadding is not permanently wiped.
      await tester.tapAt(tester.getCenter(find.byType(MHitTarget)));
      expect(targetTaps, 0);

      // Grow child back to non-empty; expanded tapPadding still works.
      childSize.value = 24;
      await tester.pump();
      final padded =
          tester.getTopLeft(find.byType(MHitTarget)) - const Offset(10, 10);
      await tester.tapAt(padded);
      expect(targetTaps, 1);

      // Tapping sibling button fires sibling, never hijacked by MHitTarget.
      await tester.tap(find.byType(GestureDetector));
      expect(siblingTaps, 1);
      expect(targetTaps, 1);

      // Null child does not crash layout or hitTest.
      await tester.pumpWidget(
        MuiTestApp(
          home: Center(
            child: MHitTarget(
              onTap: () => targetTaps++,
              tapPadding: const EdgeInsets.all(12),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'navigation remains available to Shortcuts and pointer down clears focus-visible',
    (tester) async {
      var shortcuts = 0;
      late MPointerKind kind;
      late bool visible;
      await tester.pumpWidget(
        MuiTestApp(
          home: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.tab): () => shortcuts++,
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
      expect(shortcuts, 1);
      expect(visible, isTrue);
      await tester.tapAt(const Offset(30, 30));
      await tester.pump();
      expect(kind, MPointerKind.touch);
      expect(visible, isFalse);
    },
  );

  testWidgets(
    'MuiApp mounts one shared MInputScope and MWindowClassScope above builder',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(900, 700);
      addTearDown(tester.view.reset);

      MInputTracker? builderTracker;
      MWindowClass? builderClass;
      MInputTracker? homeTracker;
      MWindowClass? homeClass;

      await tester.pumpWidget(
        MuiTestApp(
          density: const MuiDensity.pointer(),
          builder: (context, child) {
            builderTracker = MInputScope.maybeOf(context);
            builderClass = MWindowClass.of(context);
            return child!;
          },
          home: Builder(
            builder: (context) {
              homeTracker = MInputScope.maybeOf(context);
              homeClass = MWindowClass.of(context);
              return const Text('Home');
            },
          ),
        ),
      );

      expect(find.byType(MInputScope), findsOneWidget);
      expect(find.byType(MWindowClassScope), findsOneWidget);
      expect(builderTracker, isNotNull);
      expect(homeTracker, same(builderTracker));
      expect(builderTracker!.pointerKind, MPointerKind.touch);
      expect(builderClass, MWindowClass.expanded);
      expect(homeClass, MWindowClass.expanded);
    },
  );

  group('cross-input accessibility', () {
    const touch = MuiDensity.touch();
    const pointer = MuiDensity.pointer();

    Widget host(MuiDensity density, Widget body) => MuiTestApp(
      density: density,
      home: MScaffold(body: Center(child: body)),
    );

    MListTile row(void Function(String) log) => MListTile(
      title: 'Row',
      onTap: () => log('tap'),
      contextMenu: [
        MMenuEntry(value: 0, label: 'Rename', onSelected: () => log('rename')),
      ],
    );

    testWidgets('a mobile bottom sheet closes with Escape', (tester) async {
      await tester.pumpWidget(host(touch, const Text('page')));
      final closed = MSheet.show<void>(
        tester.element(find.text('page')),
        builder: (_) => const Text('sheet'),
      );
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('sheet'), findsNothing);
      await closed;
    });

    testWidgets('a mobile row opens its context menu on right click', (
      tester,
    ) async {
      final log = <String>[];
      await tester.pumpWidget(host(touch, row(log.add)));
      await tester.tap(
        find.text('Row'),
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryMouseButton,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rename'));
      await tester.pumpAndSettle();
      expect(log, ['rename']);
    });

    testWidgets('a desktop row opens its context menu on long press', (
      tester,
    ) async {
      final log = <String>[];
      await tester.pumpWidget(host(pointer, row(log.add)));
      await tester.longPress(find.text('Row'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rename'));
      await tester.pumpAndSettle();
      expect(log, ['rename']);
    });

    for (final density in [touch, pointer]) {
      testWidgets('${density.mode.name} buttons answer touch, mouse and keys', (
        tester,
      ) async {
        var presses = 0;
        await tester.pumpWidget(
          host(
            density,
            MButton(variant: .plain, label: 'Go', onPressed: () => presses++),
          ),
        );
        await tester.tap(find.text('Go'));
        await tester.tap(find.text('Go'), kind: PointerDeviceKind.mouse);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect(presses, 3);
      });
    }
  });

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
    final isDesktop = switch (defaultTargetPlatform) {
      TargetPlatform.macOS ||
      TargetPlatform.windows ||
      TargetPlatform.linux => true,
      _ => false,
    };
    expect(kind, isDesktop ? MPointerKind.mouse : MPointerKind.touch);
  }, variant: TargetPlatformVariant.all());

  testWidgets(
    'caret keys inside EditableText do not enable focusVisible while Tab still does',
    (tester) async {
      final controller = TextEditingController(text: 'hello world');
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
      expect(visible, isFalse);

      for (final key in [
        LogicalKeyboardKey.arrowLeft,
        LogicalKeyboardKey.arrowRight,
        LogicalKeyboardKey.arrowUp,
        LogicalKeyboardKey.arrowDown,
        LogicalKeyboardKey.home,
        LogicalKeyboardKey.end,
        LogicalKeyboardKey.pageUp,
        LogicalKeyboardKey.pageDown,
      ]) {
        await tester.sendKeyEvent(key);
        await tester.pump();
        expect(visible, isFalse, reason: key.debugName);
      }

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(visible, isTrue);
    },
  );

  testWidgets(
    'MInputScope splits pointerKind and focusVisible subscriptions via InheritedModel',
    (tester) async {
      var pointerBuilds = 0;
      var focusBuilds = 0;
      await tester.pumpWidget(
        MuiTestApp(
          home: Column(
            children: [
              Builder(
                builder: (context) {
                  pointerBuilds++;
                  MInputScope.pointerKindOf(context);
                  return const SizedBox();
                },
              ),
              Builder(
                builder: (context) {
                  focusBuilds++;
                  MInputScope.focusVisibleOf(context);
                  return const SizedBox();
                },
              ),
            ],
          ),
        ),
      );
      expect(pointerBuilds, 1);
      expect(focusBuilds, 1);

      // Flipping focusVisible only rebuilds focusVisible subscribers.
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(pointerBuilds, 1);
      expect(focusBuilds, 2);

      // Switching pointerKind via hover (keeping focusVisible true) only
      // rebuilds pointerKind subscribers.
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(10, 10));
      addTearDown(mouse.removePointer);
      await tester.pump();
      expect(pointerBuilds, 2);
      expect(focusBuilds, 2);
    },
  );
}
