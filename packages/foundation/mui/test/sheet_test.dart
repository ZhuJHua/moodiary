import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

const _panelKey = Key('sheet content');
const _defaultContent = SizedBox(key: _panelKey, height: 240);

Future<List<T?>> _openSheet<T>(
  WidgetTester tester, {
  double width = 390,
  double height = 800,
  MuiDensity density = const MuiDensity.touch(),
  TargetPlatform? platform,
  double? sheetWidth,
  double? sheetHeight,
  bool enableDrag = true,
  bool barrierDismissible = true,
  FakeViewPadding padding = FakeViewPadding.zero,
  WidgetBuilder? builder,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, height);
  tester.view.padding = padding;
  tester.view.viewPadding = padding;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(const SizedBox.shrink());
  final results = <T?>[];
  await tester.pumpWidget(
    MuiTestApp(
      locale: const Locale('en'),
      density: density,
      platform: platform,
      home: MScaffold(
        body: Center(
          child: Builder(
            builder: (context) => MButton(
              variant: .plain,
              label: 'open',
              onPressed: () async {
                results.add(
                  sheetWidth == null
                      ? await MSheet.show<T>(
                          context,
                          enableDrag: enableDrag,
                          barrierDismissible: barrierDismissible,
                          builder: builder ?? (_) => _defaultContent,
                        )
                      : await MSheet.show<T>(
                          context,
                          width: sheetWidth,
                          height: sheetHeight,
                          enableDrag: enableDrag,
                          barrierDismissible: barrierDismissible,
                          builder: builder ?? (_) => _defaultContent,
                        ),
                );
              },
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return results;
}

void main() {
  testWidgets('long status wraps within the leading footer slot', (
    tester,
  ) async {
    await _openSheet<void>(
      tester,
      density: const MuiDensity.pointer(),
      builder: (_) => const MSheetScaffold<void>(
        showCloseButton: true,
        leadingAction: Text(
          'The download will continue in the background after closing this panel',
        ),
        actions: [MAction(label: 'Done')],
        child: Text('Model'),
      ),
    );
    expect(find.byIcon(LucideIcons.x), findsOneWidget);
    expect(
      tester.getRect(find.textContaining('background')).right,
      lessThan(tester.getRect(find.text('Done')).left),
    );
    await tester.tap(find.byIcon(LucideIcons.x));
    await tester.pumpAndSettle();
    expect(find.text('Model'), findsNothing);
  });

  testWidgets('wide dialogs shrink inside the shell margins on resize', (
    tester,
  ) async {
    await _openSheet<void>(
      tester,
      width: 1000,
      density: const MuiDensity.pointer(),
      sheetWidth: MSheet.wideWidth,
      sheetHeight: 620,
      builder: (_) => const MSheetScaffold<void>(
        key: _panelKey,
        title: 'Export',
        icon: LucideIcons.file,
        showCloseButton: true,
        headerPadding: EdgeInsets.fromLTRB(20, 20, 20, 14),
        bodyPadding: EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: SizedBox(height: 700, key: Key('split')),
      ),
    );
    final panel = find.byKey(_panelKey);
    expect(tester.getSize(panel), const Size(760, 620));
    expect(tester.getSize(find.byKey(const Key('split'))).width, 728);
    expect(
      tester.getTopLeft(find.byIcon(LucideIcons.file)).dy,
      tester.getTopLeft(panel).dy + 20,
    );
    tester.view.physicalSize = const Size(700, 500);
    await tester.pumpAndSettle();
    expect(tester.getRect(panel), const Rect.fromLTWH(40, 24, 620, 452));
    tester.view.physicalSize = const Size(390, 250);
    await tester.pumpAndSettle();
    expect(tester.getRect(panel), const Rect.fromLTWH(28, 24, 334, 202));
    expect(tester.takeException(), isNull);
  });

  for (final slivers in [false, true]) {
    testWidgets(
      'folding keeps custom header and close insets (slivers: $slivers)',
      (tester) async {
        const body = SizedBox(height: 400);
        await _openSheet<void>(
          tester,
          width: 1000,
          density: const MuiDensity.pointer(),
          sheetWidth: MSheet.wideWidth,
          sheetHeight: 620,
          builder: (_) => MSheetScaffold<void>(
            key: _panelKey,
            title: 'Export',
            icon: LucideIcons.file,
            showCloseButton: true,
            headerPadding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
            bodyPadding: EdgeInsets.zero,
            slivers: slivers ? const [SliverToBoxAdapter(child: body)] : null,
            child: slivers ? null : body,
          ),
        );
        for (final height in [800.0, 250.0]) {
          tester.view.physicalSize = Size(1000, height);
          await tester.pumpAndSettle();
          final panel = tester.getRect(find.byKey(_panelKey));
          expect(
            tester.getTopLeft(find.byIcon(LucideIcons.file)),
            panel.topLeft + const Offset(20, 20),
          );
          expect(
            tester.getCenter(find.byIcon(LucideIcons.x)),
            panel.topRight + const Offset(-34, 36),
          );
          expect(tester.takeException(), isNull);
        }
      },
    );
  }

  testWidgets('touch ignores dialog dimensions and padding overrides', (
    tester,
  ) async {
    await _openSheet<void>(
      tester,
      sheetWidth: MSheet.wideWidth,
      sheetHeight: 620,
      builder: (_) => const MSheetScaffold<void>(
        bodyPadding: EdgeInsets.zero,
        headerPadding: EdgeInsets.zero,
        child: _defaultContent,
      ),
    );
    expect(
      tester.getRect(find.byKey(_panelKey)),
      const Rect.fromLTWH(20, 540, 350, 240),
    );
  });

  testWidgets(
    'optional dialog controls flank pointer content and leave touch sheets unchanged',
    (tester) async {
      for (final pointer in [false, true]) {
        await _openSheet<void>(
          tester,
          density: pointer
              ? const MuiDensity.pointer()
              : const MuiDensity.touch(),
          builder: (_) => const MSheetScaffold<void>(
            title: 'Edit',
            showCloseButton: true,
            leadingAction: Text('Delete'),
            actions: [MAction(label: 'Save')],
            child: _defaultContent,
          ),
        );
        expect(
          find.byIcon(LucideIcons.x),
          pointer ? findsOneWidget : findsNothing,
        );
        expect(find.text('Delete'), pointer ? findsOneWidget : findsNothing);
        if (pointer) {
          expect(
            tester.getCenter(find.text('Delete')).dx,
            lessThan(tester.getCenter(find.text('Save')).dx),
          );
          await tester.tap(find.byIcon(LucideIcons.x));
          await tester.pumpAndSettle();
          expect(find.text('Edit'), findsNothing);
        }
      }
    },
  );

  final panel = find.byKey(_panelKey);

  group('presentation and dismissal', () {
    testWidgets(
      'MSheet.show returns tapped action and null on barrier tap or Escape',
      (tester) async {
        final results = await _openSheet<String>(
          tester,
          density: const MuiDensity.pointer(),
          width: 800,
          builder: (_) => const MSheetScaffold<String>(
            title: 'WebDAV',
            actions: [
              MAction(label: 'Cancel'),
              MAction(label: 'Save', value: 'saved', isPrimary: true),
            ],
            child: Text('Form body'),
          ),
        );

        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
        expect(results, ['saved']);

        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();
        expect(results, ['saved', null]);

        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(results, ['saved', null, null]);
      },
    );

    testWidgets(
      'barrierDismissible: false blocks scrim tap, drag, and Escape',
      (tester) async {
        final touchResults = await _openSheet<void>(
          tester,
          barrierDismissible: false,
        );
        final before = tester.getRect(panel);
        await tester.tapAt(const Offset(8, 8));
        await tester.dragFrom(
          before.topCenter + const Offset(0, 8),
          const Offset(0, 190),
        );
        await tester.pumpAndSettle();
        expect(tester.getRect(panel), before);
        expect(touchResults, isEmpty);

        final pointerResults = await _openSheet<void>(
          tester,
          width: 800,
          density: const MuiDensity.pointer(),
          platform: TargetPlatform.macOS,
          barrierDismissible: false,
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(panel, findsOneWidget);
        expect(pointerResults, isEmpty);
      },
    );

    testWidgets('MSheet.notice renders content and returns selected action', (
      tester,
    ) async {
      String? result;
      await _openSheet<void>(
        tester,
        builder: (context) => MButton(
          label: 'open notice',
          onPressed: () async {
            result = await MSheet.notice<String>(
              context,
              title: 'Notice',
              hero: const Text('Preview'),
              items: const [
                MNoticeItem(icon: LucideIcons.lock, title: 'Private'),
              ],
              footer: const Text('Footer'),
              actions: const [
                MAction(label: 'Continue', value: 'continued', isPrimary: true),
              ],
            );
          },
        ),
      );
      await tester.tap(find.text('open notice'));
      await tester.pumpAndSettle();
      expect(find.text('Preview'), findsOneWidget);
      expect(find.text('Private'), findsOneWidget);
      expect(find.text('Footer'), findsOneWidget);
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(result, 'continued');
    });
  });

  group('responsive modal and dialog presentation', () {
    testWidgets(
      'bottom-anchors in touch density and centers with focus loop in pointer density',
      (tester) async {
        await _openSheet<void>(tester, width: 390, height: 800);
        expect(tester.getRect(panel).bottom, 800);
        expect(tester.getSize(panel).width, 390);
        tester.view.physicalSize = const Size(1600, 800);
        await tester.pumpAndSettle();
        expect(tester.getSize(panel).width, 640);

        final first = FocusNode();
        final last = FocusNode();
        addTearDown(() {
          first.dispose();
          last.dispose();
        });
        await _openSheet<void>(
          tester,
          width: 900,
          height: 700,
          density: const MuiDensity.pointer(),
          sheetWidth: 400,
          builder: (_) => SizedBox(
            key: _panelKey,
            height: 160,
            child: Column(
              children: [
                Focus(
                  focusNode: first,
                  autofocus: true,
                  child: const Text('first'),
                ),
                Focus(focusNode: last, child: const Text('last')),
              ],
            ),
          ),
        );
        expect(tester.getRect(panel).center, const Offset(450, 350));
        expect(tester.getSize(panel).width, 400);
        tester.view.physicalSize = const Size(360, 700);
        await tester.pumpAndSettle();
        expect(tester.getSize(panel).width, 304);

        expect(first.hasPrimaryFocus, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(last.hasPrimaryFocus, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(first.hasPrimaryFocus, isTrue);
      },
    );

    testWidgets('MSheetScaffold pins action bar while content scrolls', (
      tester,
    ) async {
      await _openSheet<void>(
        tester,
        height: 600,
        builder: (_) => MSheetScaffold<void>(
          title: 'Long form',
          actions: const [MAction(label: 'Save', isPrimary: true)],
          child: Column(
            mainAxisSize: .min,
            children: [
              for (var i = 0; i < 40; i++)
                SizedBox(height: 40, child: Text('Row $i')),
            ],
          ),
        ),
      );
      final footer = tester.getRect(find.text('Save'));
      await tester.drag(find.text('Row 3'), const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(tester.getRect(find.text('Save')), footer);
    });
  });

  group('drag-to-dismiss and scrollable handoff', () {
    testWidgets(
      'drags down to dismiss, snaps back on short drag, and respects enableDrag and PopScope',
      (tester) async {
        final results = await _openSheet<int>(tester);
        final before = tester.getRect(panel);
        final shortDrag = await tester.startGesture(
          before.topCenter - const Offset(0, 24),
        );
        await shortDrag.moveBy(const Offset(0, 60));
        await tester.pump(const Duration(milliseconds: 250));
        await shortDrag.up();
        await tester.pumpAndSettle();
        expect(tester.getRect(panel), before);
        expect(results, isEmpty);

        await tester.dragFrom(
          before.topCenter - const Offset(0, 24),
          const Offset(0, 200),
        );
        await tester.pumpAndSettle();
        expect(results, [null]);

        final vetoed = await _openSheet<int>(
          tester,
          builder: (_) => const PopScope(canPop: false, child: _defaultContent),
        );
        final vetoRect = tester.getRect(panel);
        await tester.dragFrom(
          vetoRect.topCenter - const Offset(0, 24),
          const Offset(0, 200),
        );
        await tester.pumpAndSettle();
        expect(tester.getRect(panel), vetoRect);
        expect(vetoed, isEmpty);

        final noDrag = await _openSheet<int>(tester, enableDrag: false);
        final lockedRect = tester.getRect(panel);
        await tester.dragFrom(lockedRect.topCenter, const Offset(0, 180));
        await tester.pumpAndSettle();
        expect(tester.getRect(panel), lockedRect);
        await tester.tapAt(const Offset(8, 8));
        await tester.pumpAndSettle();
        expect(noDrag, [null]);
      },
    );

    testWidgets(
      'scrolls to top then hands drag to sheet while inner list stays independent',
      (tester) async {
        final controller = ScrollController(initialScrollOffset: 110);
        addTearDown(controller.dispose);
        final results = await _openSheet<int>(
          tester,
          builder: (_) => SizedBox(
            key: _panelKey,
            height: 300,
            child: ListView(
              controller: controller,
              children: const [SizedBox(height: 1300)],
            ),
          ),
        );
        final before = tester.getRect(panel);
        final gesture = await tester.startGesture(
          before.topCenter + const Offset(0, 25),
        );
        await gesture.moveBy(const Offset(0, 20));
        await gesture.moveBy(const Offset(0, 80));
        await tester.pump();
        expect(controller.offset, inExclusiveRange(0, 110));
        await gesture.moveBy(const Offset(0, 100));
        await tester.pump();
        expect(controller.offset, 0);
        expect(tester.getTopLeft(panel).dy, greaterThan(before.top));
        await gesture.moveBy(const Offset(0, 300));
        await gesture.up();
        await tester.pumpAndSettle();
        expect(results, [null]);

        // Inner nested list scrolls independently without dragging outer sheet.
        final inner = ScrollController();
        addTearDown(inner.dispose);
        await _openSheet<void>(
          tester,
          builder: (_) => SizedBox(
            key: _panelKey,
            height: 320,
            child: ListView(
              children: [
                SizedBox(
                  height: 180,
                  child: ListView(
                    controller: inner,
                    physics: const ClampingScrollPhysics(),
                    children: const [SizedBox(height: 800)],
                  ),
                ),
                const SizedBox(height: 500),
              ],
            ),
          ),
        );
        final nestedBefore = tester.getRect(panel);
        final point = nestedBefore.topCenter + const Offset(0, 100);
        await tester.dragFrom(point, const Offset(0, -80));
        await tester.pumpAndSettle();
        expect(inner.offset, greaterThan(0));
        await tester.dragFrom(point, const Offset(0, 240));
        await tester.pumpAndSettle();
        expect(inner.offset, 0);
        expect(tester.getRect(panel), nestedBefore);
      },
    );
  });

  group('IME and safe area', () {
    testWidgets('consumes bottom safe area and shifts above IME insets once', (
      tester,
    ) async {
      await _openSheet<void>(
        tester,
        padding: const FakeViewPadding(bottom: 32),
        builder: (_) => const SafeArea(child: _defaultContent),
      );
      expect(tester.getBottomLeft(panel).dy, 768);

      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      tester.view.padding = FakeViewPadding.zero;
      await tester.pumpAndSettle();
      expect(tester.getBottomLeft(panel).dy, 500);
      expect(MediaQuery.viewInsetsOf(tester.element(panel)).bottom, 0);

      tester.view.viewInsets = FakeViewPadding.zero;
      tester.view.padding = const FakeViewPadding(bottom: 32);
      await tester.pumpAndSettle();
      expect(tester.getBottomLeft(panel).dy, 768);
    });
  });
}
