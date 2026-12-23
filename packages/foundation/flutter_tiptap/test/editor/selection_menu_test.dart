import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_tiptap/flutter_tiptap.dart' as ft;

import '../support/settle.dart';

void main() {
  final schema = ft.Schema.standard();
  String? clipboard;
  final calls = <MethodCall>[];
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const platforms = TargetPlatformVariant({
    TargetPlatform.android,
    TargetPlatform.iOS,
    TargetPlatform.macOS,
    TargetPlatform.windows,
    TargetPlatform.linux,
  });

  setUp(() {
    clipboard = null;
    calls.clear();
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        calls.add(call);
        if (call.method == 'Clipboard.setData') {
          clipboard = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
  });
  tearDown(() {
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    );
  });

  Future<ft.TiptapController> openMenu(
    WidgetTester tester, {
    bool readOnly = false,
    bool selected = true,
    bool systemMenu = false,
    ft.Node? doc,
    ft.Selection? selection,
    int menuPosition = 3,
    Future<void> Function(String text, String html)? onCopyClipboard,
  }) async {
    final controller = ft.TiptapController(
      doc:
          doc ??
          schema.node(
            'doc',
            content: [
              schema.node(
                'paragraph',
                content: [schema.node('text', text: 'hello world')],
              ),
            ],
          ),
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      CupertinoApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(supportsShowingSystemContextMenu: systemMenu),
          child: child!,
        ),
        home: ft.TiptapEditor(
          controller: controller,
          autofocus: !readOnly,
          readOnly: readOnly,
          onCopyClipboard: onCopyClipboard,
        ),
      ),
    );
    await tester.pump();
    controller.setSelection(
      selection ??
          (selected ? const ft.TextSelection(1, 6) : const ft.TextSelection(3)),
    );
    await tester.pump();
    final geometry = tester
        .state<ft.TiptapEditorState>(find.byType(ft.TiptapEditor))
        .geometry!;
    final gesture = await tester.startGesture(
      tester.getTopLeft(find.byType(ft.TiptapEditor)) +
          geometry.caretRect(menuPosition).center,
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryMouseButton,
    );
    await gesture.up();
    await tester.pump();
    return controller;
  }

  testWidgets('selection menu cuts to clipboard and undoes in one step', (
    tester,
  ) async {
    final controller = await openMenu(tester);
    final labels = tester
        .widgetList<Text>(
          find.descendant(
            of: find.byType(CupertinoTextSelectionToolbar),
            matching: find.byType(Text),
          ),
        )
        .map((text) => text.data)
        .toList();
    expect(labels, ['Cut', 'Copy', 'Paste', 'Select all']);
    final before = controller.state;
    await tester.tap(find.text('Cut'));
    await settleEditor(tester);
    expect(clipboard, 'hello');
    expect(controller.state.doc.textContent, ' world');
    expect(controller.state.selection, const ft.TextSelection(1));
    expect(find.byType(CupertinoTextSelectionToolbar), findsNothing);
    controller.exec('undo');
    expect(controller.state.doc.toJson(), before.doc.toJson());
    expect(controller.state.selection, before.selection);
    expect(controller.state.history.canUndo, isFalse);
  }, variant: platforms);

  testWidgets('collapsed selection menu has no Cut or Copy', (tester) async {
    await openMenu(tester, selected: false);
    expect(find.byType(CupertinoTextSelectionToolbar), findsOneWidget);
    expect(find.text('Cut'), findsNothing);
    expect(find.text('Copy'), findsNothing);
    expect(find.text('Paste'), findsOneWidget);
  }, variant: platforms);

  for (final action in ['Cut', 'Copy']) {
    testWidgets('Android menu $action works inside a single table cell', (
      tester,
    ) async {
      final doc = ft.TiptapHtmlCodec(schema).parse(
        '<table><tr><td><p>keep</p></td><td><p>selected</p></td>'
        '<td><p>other</p></td></tr></table><p></p>',
      );
      final cell = ft.TableMap.get(doc.child(0)).map[1] + 1;
      final selection = ft.TextSelection(cell + 2, cell + 10);
      final controller = await openMenu(
        tester,
        doc: doc,
        selection: selection,
        menuPosition: cell + 3,
      );
      final before = controller.state;
      await tester.tap(find.text(action));
      await settleEditor(tester);
      expect(tester.takeException(), isNull);
      expect(clipboard, 'selected');
      expect(controller.state.selection.empty, isTrue);
      expect(find.byType(CupertinoTextSelectionToolbar), findsNothing);
      expect(
        controller.state.doc
            .child(0)
            .child(0)
            .content
            .map((cell) => cell.textContent),
        ['keep', action == 'Cut' ? '' : 'selected', 'other'],
      );
      if (action == 'Cut') {
        controller.exec('undo');
        expect(controller.state.doc.toJson(), before.doc.toJson());
        expect(controller.state.selection, before.selection);
      }
    }, variant: const TargetPlatformVariant({TargetPlatform.android}));
  }

  for (final action in ['Cut', 'Copy']) {
    for (final change in ['selection', 'document', 'selection round trip']) {
      testWidgets(
        'Android menu $action preserves $change during clipboard write',
        (tester) async {
          final write = Completer<void>();
          var writes = 0;
          final controller = await openMenu(
            tester,
            onCopyClipboard: (text, html) {
              clipboard = text;
              writes++;
              return write.future;
            },
          );
          final selection = controller.state.selection;
          await tester.tap(find.text(action));
          await tester.pump();
          expect(writes, 1);
          if (change == 'document') {
            controller.exec('toggleMark', {'type': 'bold'});
          } else {
            controller.setSelection(const ft.TextSelection(2, 5));
            if (change == 'selection round trip') {
              controller.setSelection(selection);
            }
          }
          final before = controller.state;
          final revision = controller.revision;
          write.complete();
          await settleEditor(tester);
          expect(clipboard, 'hello');
          expect(tester.takeException(), isNull);
          expect(controller.state.doc.toJson(), before.doc.toJson());
          expect(controller.state.selection, before.selection);
          expect(controller.revision, revision);
          expect(find.byType(CupertinoTextSelectionToolbar), findsNothing);
        },
        variant: const TargetPlatformVariant({TargetPlatform.android}),
      );
    }
  }

  testWidgets('read-only selection menu has Copy but no Cut or Paste', (
    tester,
  ) async {
    final controller = await openMenu(tester, readOnly: true);
    expect(find.text('Cut'), findsNothing);
    expect(find.text('Paste'), findsNothing);
    expect(find.text('Copy'), findsOneWidget);
    expect(controller.state.doc.textContent, 'hello world');
  }, variant: platforms);

  testWidgets(
    'read-only long-press shows draggable range handles',
    (tester) async {
      final controller = ft.TiptapController(
        doc: schema.node(
          'doc',
          content: [
            schema.node(
              'paragraph',
              content: [schema.node('text', text: 'hello world')],
            ),
          ],
        ),
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        CupertinoApp(
          home: ft.TiptapEditor(controller: controller, readOnly: true),
        ),
      );
      await tester.pump();
      final state = tester.state<ft.TiptapEditorState>(
        find.byType(ft.TiptapEditor),
      );
      final origin = tester.getTopLeft(find.byType(ft.TiptapEditor));
      await tester.longPressAt(origin + state.geometry!.caretRect(3).center);
      await tester.pump();

      final start = find.byKey(const ValueKey('tiptap-handle-start'));
      final end = find.byKey(const ValueKey('tiptap-handle-end'));
      expect(start, findsOneWidget);
      expect(end, findsOneWidget);
      expect(find.byKey(const ValueKey('tiptap-handle-caret')), findsNothing);
      expect(controller.state.selection.empty, isFalse);

      final initialTo = controller.state.selection.to;
      await tester.drag(end, const Offset(80, 0));
      await tester.pump();
      expect(controller.state.selection.to, greaterThan(initialTo));
      expect(start, findsOneWidget);
      expect(end, findsOneWidget);

      // Drag end handle onto start (empty frame) and continue across to the left.
      controller.setSelection(const ft.TextSelection(7, 12));
      await tester.pump();
      final drag = await tester.startGesture(tester.getCenter(end));
      await tester.pump();
      await drag.moveTo(origin + state.geometry!.caretRect(7).center);
      await tester.pump();
      expect(controller.state.selection.empty, isTrue);
      expect(end, findsOneWidget);
      await drag.moveTo(origin + state.geometry!.caretRect(2).center);
      await tester.pump();
      await drag.up();
      await tester.pump();
      expect(controller.state.selection.from, lessThan(7));
      expect(controller.state.selection.to, 7);
      expect(start, findsOneWidget);
      expect(end, findsOneWidget);

      await tester.tapAt(origin + const Offset(200, 120));
      await tester.pump();
      expect(controller.state.selection.empty, isTrue);
      expect(start, findsNothing);
      expect(end, findsNothing);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

  testWidgets(
    'Select All range clears handles when switching to read-only',
    (tester) async {
      final controller = ft.TiptapController(
        doc: schema.node(
          'doc',
          content: [
            schema.node(
              'paragraph',
              content: [schema.node('text', text: 'hello world')],
            ),
          ],
        ),
      );
      addTearDown(controller.dispose);
      var readOnly = false;
      late StateSetter rebuild;
      await tester.pumpWidget(
        CupertinoApp(
          home: StatefulBuilder(
            builder: (_, setState) {
              rebuild = setState;
              return ft.TiptapEditor(
                controller: controller,
                autofocus: true,
                readOnly: readOnly,
              );
            },
          ),
        ),
      );
      await tester.pump();
      final state = tester.state<ft.TiptapEditorState>(
        find.byType(ft.TiptapEditor),
      );
      final origin = tester.getTopLeft(find.byType(ft.TiptapEditor));
      await tester.longPressAt(origin + state.geometry!.caretRect(3).center);
      await tester.pump();
      controller.exec('selectAll');
      await tester.pump();
      expect(controller.state.selection, isA<ft.AllSelection>());

      rebuild(() => readOnly = true);
      await tester.pump();
      await tester.pump();
      expect(controller.state.selection.empty, isTrue);
      expect(find.byKey(const ValueKey('tiptap-handle-start')), findsNothing);
      expect(find.byKey(const ValueKey('tiptap-handle-end')), findsNothing);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

  testWidgets('iOS system selection menu includes Cut before Copy and Paste', (
    tester,
  ) async {
    await openMenu(tester, systemMenu: true);
    final call = calls.lastWhere(
      (call) => call.method == 'ContextMenu.showSystemContextMenu',
    );
    final arguments = call.arguments as Map;
    final items = (arguments['items'] as List).cast<Map>();
    expect(items.map((item) => item['title'] ?? item['type']), [
      'Cut',
      'Copy',
      'paste',
      'Select all',
    ]);
  }, variant: const TargetPlatformVariant({TargetPlatform.iOS}));

  testWidgets(
    'multi-line secondary click anchors context menu at cursor and macOS Ctrl-click works',
    (tester) async {
      final doc = schema.node(
        'doc',
        content: [
          for (var i = 0; i < 6; i++)
            schema.node(
              'paragraph',
              content: [schema.node('text', text: 'paragraph line $i text')],
            ),
        ],
      );
      final controller = ft.TiptapController(doc: doc);
      addTearDown(controller.dispose);
      ft.TiptapContextMenuDetails? captured;
      await tester.pumpWidget(
        CupertinoApp(
          home: ft.TiptapEditor(
            controller: controller,
            autofocus: true,
            header: const SizedBox(height: 24),
            contextMenuBuilder: (_, details) {
              captured = details;
              return Positioned(
                left: details.anchorAbove.dx,
                top: details.anchorAbove.dy,
                child: Column(
                  children: [
                    if (details.selectAll case final selectAll?)
                      CupertinoButton(
                        onPressed: selectAll,
                        child: const Text('Select all'),
                      ),
                    const Text('CustomMenu'),
                  ],
                ),
              );
            },
          ),
        ),
      );
      await tester.pump();
      final state = tester.state<ft.TiptapEditorState>(
        find.byType(ft.TiptapEditor),
      );
      final origin = tester.getTopLeft(find.byType(ft.TiptapEditor));
      final endPos = controller.state.doc.content.size - 30;
      final range = ft.TextSelection(1, endPos);
      controller.setSelection(range);
      await tester.pump();

      final firstLineY = (origin + state.geometry!.caretRect(1).topCenter).dy;
      final clickPoint = origin + state.geometry!.caretRect(endPos - 2).center;
      expect(clickPoint.dy, greaterThan(firstLineY + 40));

      Future<void> secondaryClick() async {
        final gesture = await tester.startGesture(
          clickPoint,
          kind: PointerDeviceKind.mouse,
          buttons: kSecondaryMouseButton,
        );
        await gesture.up();
        await tester.pump();
      }

      Future<void> ctrlClick({Duration? hold}) async {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        final gesture = await tester.startGesture(
          clickPoint,
          kind: PointerDeviceKind.mouse,
          buttons: kPrimaryMouseButton,
        );
        if (hold != null) await tester.pump(hold);
        await gesture.up();
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pump();
      }

      await secondaryClick();
      expect(captured, isNotNull);
      expect(captured!.anchorAbove, clickPoint);
      expect(captured!.anchorBelow, clickPoint);
      expect(controller.state.selection, range);

      await tester.tap(find.text('Select all'));
      await tester.pump();
      expect(controller.state.selection, isA<ft.AllSelection>());
      expect(find.text('CustomMenu'), findsNothing);

      for (final hold in [
        null,
        kLongPressTimeout + const Duration(milliseconds: 100),
      ]) {
        controller.setSelection(range);
        captured = null;
        await tester.pump();
        await ctrlClick(hold: hold);
        expect(find.text('CustomMenu'), findsOneWidget);
        expect(captured!.anchorAbove, clickPoint);
        expect(captured!.anchorBelow, clickPoint);
        expect(controller.state.selection, range);
        if (hold == null) {
          captured!.hide();
          await tester.pump();
          expect(find.text('CustomMenu'), findsNothing);
        } else {
          await tester.tap(find.text('Select all'));
          await tester.pump();
          expect(controller.state.selection, isA<ft.AllSelection>());
          expect(find.text('CustomMenu'), findsNothing);
        }
      }

      await secondaryClick();
      captured!.hide();
      await tester.pump();
      final chromeTap = await tester.startGesture(
        origin + const Offset(10, 6),
        kind: PointerDeviceKind.touch,
      );
      await chromeTap.up();
      await tester.pump();
      await tester.tapAt(clickPoint, kind: PointerDeviceKind.touch);
      await tester.pump();
      expect(controller.state.selection.empty, isTrue);
    },
    variant: const TargetPlatformVariant({TargetPlatform.macOS}),
  );
}
