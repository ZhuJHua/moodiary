import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

const _start = MSidePanel(semanticLabel: 'Categories', child: Text('Start'));
const _end = MSidePanel(width: 240, child: Text('End'));

void main() {
  group('open, close, and focus', () {
    testWidgets(
      'opens panel, moves focus inside, and restores focus on close or Escape',
      (tester) async {
        final trigger = FocusNode();
        addTearDown(trigger.dispose);
        final key = GlobalKey<MScaffoldState>();
        await tester.pumpWidget(
          MuiTestApp(
            home: MScaffold(
              key: key,
              body: Builder(
                builder: (context) => MInkWell(
                  focusNode: trigger,
                  onTap: MScaffold.of(context).openStartPanel,
                  child: const Text('Open'),
                ),
              ),
              startPanel: MSidePanel(
                semanticLabel: 'Categories',
                child: Builder(
                  builder: (context) => MInkWell(
                    onTap: () => MSidePanel.close(context),
                    child: const Text('Done'),
                  ),
                ),
              ),
            ),
          ),
        );

        trigger.requestFocus();
        await tester.pump();
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        expect(key.currentState!.isStartPanelOpen, isTrue);
        expect(find.bySemanticsLabel('Categories'), findsOneWidget);
        expect(FocusScope.of(tester.element(find.text('Done'))).hasFocus, true);
        expect(trigger.hasFocus, isFalse);

        await tester.tap(find.text('Done'));
        await tester.pumpAndSettle();
        expect(key.currentState!.isStartPanelOpen, isFalse);
        expect(trigger.hasPrimaryFocus, isTrue);

        key.currentState!.openStartPanel();
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(key.currentState!.isStartPanelOpen, isFalse);
        expect(trigger.hasPrimaryFocus, isTrue);
      },
    );

    testWidgets('switches start/end panels and dismisses on barrier tap', (
      tester,
    ) async {
      final key = GlobalKey<MScaffoldState>();
      await tester.pumpWidget(
        MuiTestApp(
          home: MScaffold(
            key: key,
            body: const SizedBox(),
            startPanel: _start,
            endPanel: _end,
          ),
        ),
      );
      key.currentState!.openStartPanel();
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.byWidget(_start)),
        const Rect.fromLTWH(0, 0, 304, 600),
      );

      key.currentState!.openEndPanel();
      await tester.pumpAndSettle();
      expect(key.currentState!.isStartPanelOpen, isFalse);
      expect(key.currentState!.isEndPanelOpen, isTrue);
      expect(
        tester.getRect(find.byWidget(_end)),
        const Rect.fromLTWH(560, 0, 240, 600),
      );

      await tester.tapAt(const Offset(100, 300));
      await tester.pumpAndSettle();
      expect(key.currentState!.isEndPanelOpen, isFalse);
      expect(find.byWidget(_end), findsNothing);
    });

    testWidgets('system back closes open panel before popping the route', (
      tester,
    ) async {
      final key = GlobalKey<MScaffoldState>();
      await tester.pumpWidget(const MuiTestApp(home: Text('Root')));
      final nav = Navigator.of(tester.element(find.text('Root')));
      nav.push<void>(
        MPageRoute(
          builder: (_) =>
              MScaffold(key: key, body: const Text('Detail'), endPanel: _end),
        ),
      );
      await tester.pumpAndSettle();

      key.currentState!.openEndPanel();
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byWidget(_end), findsNothing);
      expect(find.text('Detail'), findsOneWidget);

      await nav.maybePop();
      await tester.pumpAndSettle();
      expect(find.text('Detail'), findsNothing);
    });
  });

  group('layout and gestures', () {
    testWidgets(
      'clamps width to narrow viewports and applies safe-area insets',
      (tester) async {
        final key = GlobalKey<MScaffoldState>();
        const content = Column(
          crossAxisAlignment: .start,
          children: [Text('Categories')],
        );
        const panel = MSidePanel(child: content);
        await tester.pumpWidget(
          MuiTestApp(
            home: Center(
              child: SizedBox(
                width: 220,
                child: MediaQuery(
                  data: const MediaQueryData(
                    padding: EdgeInsets.only(top: 24, bottom: 12),
                  ),
                  child: MScaffold(
                    key: key,
                    body: const SizedBox(),
                    startPanel: panel,
                  ),
                ),
              ),
            ),
          ),
        );
        key.currentState!.openStartPanel();
        await tester.pumpAndSettle();
        expect(
          tester.getRect(find.byWidget(panel)),
          const Rect.fromLTWH(290, 0, 220, 600),
        );
        expect(
          tester.getRect(find.byWidget(content)),
          const Rect.fromLTWH(290, 24, 220, 564),
        );
      },
    );

    testWidgets('edge drag opens/dismisses panels and respects enable flag', (
      tester,
    ) async {
      const disabled = MSidePanel(
        enableOpenDragGesture: false,
        child: Text('Disabled'),
      );
      await tester.pumpWidget(
        const MuiTestApp(
          home: MScaffold(
            body: SizedBox(),
            startPanel: _start,
            endPanel: disabled,
          ),
        ),
      );

      await tester.dragFrom(const Offset(10, 300), const Offset(210, 0));
      await tester.pumpAndSettle();
      expect(find.byWidget(_start), findsOneWidget);

      await tester.dragFrom(const Offset(230, 300), const Offset(-195, 0));
      await tester.pumpAndSettle();
      expect(find.byWidget(_start), findsNothing);

      await tester.dragFrom(const Offset(790, 300), const Offset(-210, 0));
      await tester.pumpAndSettle();
      expect(find.byWidget(disabled), findsNothing);
    });

    testWidgets('RTL mirrors start/end placement and drag direction', (
      tester,
    ) async {
      await tester.pumpWidget(
        MuiTestApp(
          builder: (_, child) =>
              Directionality(textDirection: .rtl, child: child!),
          home: const MScaffold(
            body: SizedBox(),
            startPanel: _start,
            endPanel: _end,
          ),
        ),
      );

      await tester.dragFrom(const Offset(790, 300), const Offset(-210, 0));
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.byWidget(_start)),
        const Rect.fromLTWH(496, 0, 304, 600),
      );
      await tester.dragFrom(const Offset(580, 300), const Offset(200, 0));
      await tester.pumpAndSettle();
      expect(find.byWidget(_start), findsNothing);

      await tester.dragFrom(const Offset(10, 300), const Offset(210, 0));
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.byWidget(_end)),
        const Rect.fromLTWH(0, 0, 240, 600),
      );
    });
  });
}
