import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_tiptap/flutter_tiptap.dart' as ft;

void main() {
  final schema = ft.Schema.standard();
  Future<ft.TiptapEditorState> mount(
    WidgetTester tester,
    ft.TiptapController c, {
    double width = 400,
    double? height,
    double padding = .5,
    TextDirection direction = TextDirection.ltr,
  }) async {
    final key = GlobalKey<ft.TiptapEditorState>();
    addTearDown(c.dispose);
    await tester.pumpWidget(
      CupertinoApp(
        home: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: width,
            height: height,
            child: ft.TiptapEditor(
              key: key,
              controller: c,
              autofocus: true,
              style: ft.TiptapEditorStyle(
                padding: EdgeInsets.zero,
                textDirection: direction,
                paragraph: const TextStyle(fontSize: 20, height: 1.5),
                inlineCodePadding: Offset(padding, 0),
                inlineCodeFontSizeFactor: .6,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    await tester.pump();
    return key.currentState!;
  }

  Future<void> key(
    WidgetTester tester,
    LogicalKeyboardKey logicalKey, {
    bool command = false,
    bool alt = false,
    bool shift = false,
  }) async {
    if (command) await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    if (alt) await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(logicalKey);
    if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    if (alt) await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    if (command) await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await tester.pump();
    await tester.pump();
  }

  Future<void> arrow(WidgetTester tester, {bool left = false}) => key(
    tester,
    left ? LogicalKeyboardKey.arrowLeft : LogicalKeyboardKey.arrowRight,
  );

  Future<void> lineKey(
    WidgetTester tester, {
    required bool mac,
    required bool end,
  }) => key(
    tester,
    mac
        ? (end ? LogicalKeyboardKey.arrowRight : LogicalKeyboardKey.arrowLeft)
        : (end ? LogicalKeyboardKey.end : LogicalKeyboardKey.home),
    command: mac,
  );

  ft.Node code(String text) =>
      schema.node('text', text: text, marks: [schema.mark('code')]);
  ft.TiptapController paragraph(List<ft.Node> content) => ft.TiptapController(
    doc: schema.node(
      'doc',
      content: [schema.node('paragraph', content: content)],
    ),
  );

  testWidgets(
    'table cell edges step before table navigation and use the cell caret',
    (tester) async {
      final block = schema.node('paragraph', content: [code('x')]);
      final cell = schema.node('tableCell', content: [block]);
      final row = schema.node('tableRow', content: [cell]);
      final table = schema.node('table', content: [row]);
      final c = ft.TiptapController(doc: schema.node('doc', content: [table]));
      c.setSelection(const ft.TextSelection(4));
      final view = await mount(tester, c);
      final inside = view.debugCaretMetrics!.rect;
      await arrow(tester, left: true);
      expect(c.state.selection, const ft.TextSelection(4));
      expect(c.state.toolbar.activeMarks, isEmpty);
      final outer = view.debugCaretMetrics!.rect;
      expect(outer.left, lessThan(inside.left));
      expect(outer.height, greaterThan(inside.height));
      await arrow(tester);
      expect(view.debugCaretMetrics!.rect, inside);
      expect(c.state.toolbar.activeMarks, contains('code'));
    },
  );

  testWidgets(
    'stepping across code restores adjacent formatting but skips links',
    (tester) async {
      final c = paragraph([
        schema.node('text', text: 'a', marks: [schema.mark('italic')]),
        code('😀'),
        schema.node(
          'text',
          text: 'b',
          marks: [
            schema.mark('link', {'href': 'https://example.com'}),
            schema.mark('bold'),
          ],
        ),
      ]);
      await mount(tester, c);
      await arrow(tester);
      expect(c.state.toolbar.activeMarks, {'italic'});
      await arrow(tester);
      expect(c.state.toolbar.activeMarks, {'code'});
      await arrow(tester);
      expect(c.state.selection, const ft.TextSelection(4));
      await arrow(tester);
      expect(c.state.toolbar.activeMarks, {'bold'});
      await arrow(tester, left: true);
      await arrow(tester, left: true);
      expect(c.state.selection, const ft.TextSelection(2));
      expect(c.state.toolbar.activeMarks, {'code'});
      await arrow(tester, left: true);
      expect(c.state.toolbar.activeMarks, {'italic'});
    },
  );

  for (final middle in [true, false]) {
    testWidgets(
      'code edges have distinct visual carets in both directions, middle=$middle',
      (tester) async {
        final c = paragraph([
          if (middle) schema.node('text', text: 'a'),
          code('xy'),
          if (middle) schema.node('text', text: 'b'),
        ]);
        final view = await mount(tester, c);
        final start = middle ? 2 : 1, end = start + 2;
        Rect caret(int head, bool inside) {
          expect(c.state.selection, ft.TextSelection(head));
          expect(c.state.toolbar.activeMarks.contains('code'), inside);
          return view.debugCaretMetrics!.rect;
        }

        if (middle) {
          await arrow(tester);
        } else {
          await arrow(tester, left: true);
        }
        final outside = caret(start, false);
        final hit = view.geometry!.caretRect(start);
        await arrow(tester);
        final inside = caret(start, true);
        expect(view.geometry!.caretRect(start), hit);
        expect(inside.left, greaterThan(outside.left));
        expect(inside.height, lessThan(outside.height));
        await arrow(tester);
        caret(start + 1, true);
        await arrow(tester);
        final right = caret(end, true);
        await arrow(tester);
        final after = caret(end, false);
        expect(after.left, greaterThan(right.left));
        expect(after.height, greaterThan(right.height));
        if (middle) {
          await arrow(tester);
          caret(end + 1, false);
          await arrow(tester, left: true);
          expect(caret(end, false), after);
        }
        await arrow(tester, left: true);
        expect(caret(end, true), right);
        await arrow(tester, left: true);
        await arrow(tester, left: true);
        expect(caret(start, true), inside);
        await arrow(tester, left: true);
        expect(caret(start, false), outside);
      },
    );
  }

  List<ft.Node> wrappedRuns() => [
    code('abcd'),
    schema.node('text', text: 'xy'),
  ];
  ft.TiptapController wrapped() => paragraph(wrappedRuns());

  testWidgets(
    'cross-paragraph ArrowLeft and ArrowRight land outside block-edge code pills',
    (tester) async {
      final c = ft.TiptapController(
        doc: schema.node(
          'doc',
          content: [
            schema.node('paragraph', content: [code('ab')]),
            schema.node('paragraph', content: [code('cd')]),
          ],
        ),
      )..setSelection(const ft.TextSelection(3));
      await mount(tester, c);
      expect(c.state.toolbar.activeMarks, contains('code'));
      await arrow(tester);
      expect(c.state.selection, const ft.TextSelection(3));
      expect(c.state.toolbar.activeMarks, isEmpty);
      await arrow(tester);
      expect(c.state.selection, const ft.TextSelection(5));
      expect(c.state.toolbar.activeMarks, isEmpty);
      await arrow(tester);
      expect(c.state.selection, const ft.TextSelection(5));
      expect(c.state.toolbar.activeMarks, contains('code'));

      await arrow(tester, left: true);
      expect(c.state.selection, const ft.TextSelection(5));
      expect(c.state.toolbar.activeMarks, isEmpty);
      await arrow(tester, left: true);
      expect(c.state.selection, const ft.TextSelection(3));
      expect(c.state.toolbar.activeMarks, isEmpty);
      await arrow(tester, left: true);
      expect(c.state.selection, const ft.TextSelection(3));
      expect(c.state.toolbar.activeMarks, contains('code'));
    },
  );

  for (final mac in [false, true]) {
    testWidgets(
      'line commands follow wrapped code edges and exit unwrapped edges idempotently, mac=$mac',
      (tester) async {
        Future<void> home() => lineKey(tester, mac: mac, end: false);
        Future<void> end() => lineKey(tester, mac: mac, end: true);

        final c = wrapped()..setSelection(const ft.TextSelection(3));
        final view = await mount(tester, c, width: 56);
        final geometry = view.geometry!;
        await end();
        expect(c.state.selection, const ft.TextSelection(5));
        expect(c.state.toolbar.activeMarks, contains('code'));
        expect(geometry.lineBoundary(5), const TextRange(start: 1, end: 5));
        final inside = view.debugCaretMetrics!.rect;
        await end();
        expect(view.debugCaretMetrics!.rect, inside);
        await arrow(tester);
        expect(geometry.lineBoundary(5), const TextRange(start: 5, end: 7));
        final outside = view.debugCaretMetrics!.rect;
        expect(outside.top, greaterThan(inside.bottom));
        await home();
        expect(c.state.storedMarks, isEmpty);
        expect(view.debugCaretMetrics!.rect, outside);
        await end();
        expect(c.state.selection, const ft.TextSelection(7));
        await home();
        expect(c.state.selection, const ft.TextSelection(5));
        expect(c.state.storedMarks, isEmpty);
        expect(view.debugCaretMetrics!.rect, outside);
        await arrow(tester, left: true);
        await home();
        expect(c.state.selection, const ft.TextSelection(1));
        expect(c.state.toolbar.activeMarks, isEmpty);

        final single = paragraph([code('abcd')]);
        await mount(tester, single);
        single.setSelection(const ft.TextSelection(1));
        await tester.pump();
        expect(single.state.toolbar.activeMarks, contains('code'));
        await home();
        expect(single.state.selection, const ft.TextSelection(1));
        expect(single.state.storedMarks, isEmpty);
        expect(single.state.toolbar.activeMarks, isEmpty);
        final revStart = single.revision;
        await home();
        expect(single.revision, revStart);
        expect(single.state.storedMarks, isEmpty);

        single.setSelection(const ft.TextSelection(5));
        await tester.pump();
        expect(single.state.toolbar.activeMarks, contains('code'));
        await end();
        expect(single.state.selection, const ft.TextSelection(5));
        expect(single.state.storedMarks, isEmpty);
        expect(single.state.toolbar.activeMarks, isEmpty);
        final revEnd = single.revision;
        await end();
        expect(single.revision, revEnd);
        expect(single.state.storedMarks, isEmpty);
      },
      variant: TargetPlatformVariant.only(
        mac ? TargetPlatform.macOS : TargetPlatform.windows,
      ),
    );
  }

  testWidgets(
    'Home chooses the first code glyph when its leading pad wraps separately',
    (tester) async {
      final c = paragraph([schema.node('text', text: 'xy'), code('abc')])
        ..setSelection(const ft.TextSelection(4));
      final view = await mount(tester, c, width: 50);
      final line = view.debugCaretMetrics!.baseline;
      await key(tester, LogicalKeyboardKey.home);
      expect(c.state.selection, const ft.TextSelection(3));
      expect(c.state.toolbar.activeMarks, contains('code'));
      expect(view.debugCaretMetrics!.baseline, line);
      await arrow(tester, left: true);
      expect(view.debugCaretMetrics!.baseline, lessThan(line));
      expect(view.geometry!.lineBoundary(3).end, 3);
      await key(tester, LogicalKeyboardKey.end);
      expect(c.state.storedMarks, isEmpty);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  for (final outside in [false, true]) {
    testWidgets('macOS line deletion stops at a soft wrap, outside=$outside', (
      tester,
    ) async {
      final c = wrapped()..setSelection(const ft.TextSelection(5));
      final view = await mount(tester, c, width: 56);
      if (outside) await arrow(tester);
      final rect = view.debugCaretMetrics!.rect;
      await key(
        tester,
        outside ? LogicalKeyboardKey.backspace : LogicalKeyboardKey.delete,
        command: true,
      );
      expect(c.state.doc.textContent, 'abcdxy');
      expect(view.debugCaretMetrics!.rect, rect);
      await key(
        tester,
        outside ? LogicalKeyboardKey.delete : LogicalKeyboardKey.backspace,
        command: true,
      );
      expect(c.state.doc.textContent, outside ? 'abcd' : 'xy');
      expect(c.state.selection, ft.TextSelection(outside ? 5 : 1));
      expect(c.state.toolbar.activeMarks, isEmpty);
      if (outside) expect(c.state.storedMarks, isEmpty);
      c.exec('undo');
      expect(c.state.doc.textContent, 'abcdxy');
      expect(c.state.selection, const ft.TextSelection(5));
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
    testWidgets(
      'ArrowUp leaves a table only from the first visual line, outside=$outside',
      (tester) async {
        final block = schema.node('paragraph', content: wrappedRuns());
        final cell = schema.node('tableCell', content: [block]);
        final row = schema.node('tableRow', content: [cell]);
        final table = schema.node('table', content: [row]);
        final c = ft.TiptapController(doc: schema.node('doc', content: [table]))
          ..setSelection(const ft.TextSelection(8));
        final view = await mount(tester, c, width: 76);
        if (outside) await arrow(tester);
        expect(view.geometry!.lineBoundary(8).start, outside ? 8 : 4);
        await key(tester, LogicalKeyboardKey.arrowUp);
        if (outside) {
          expect(c.state.selection, isA<ft.TextSelection>());
          expect(c.state.selection.head, inInclusiveRange(4, 7));
        } else {
          expect(c.state.selection, const ft.GapSelection(0));
        }
      },
    );
  }

  testWidgets(
    'word deletion preserves active code side in a single transaction',
    (tester) async {
      final outside = paragraph([code('foo'), schema.node('text', text: 'bar')])
        ..setSelection(const ft.TextSelection(7));
      await mount(tester, outside);
      final before = outside.revision;
      await key(tester, LogicalKeyboardKey.backspace, alt: true);
      expect(outside.revision, before + 1);
      expect(outside.state.doc.textContent, 'foo');
      expect(outside.state.selection, const ft.TextSelection(4));
      expect(outside.state.storedMarks, isEmpty);
      expect(outside.state.toolbar.activeMarks, isEmpty);

      final inside = paragraph([
        code('foo bar'),
        schema.node('text', text: 'baz'),
      ])..setSelection(const ft.TextSelection(8));
      await mount(tester, inside);
      await key(tester, LogicalKeyboardKey.backspace, alt: true);
      expect(inside.state.doc.textContent, 'foo baz');
      expect(inside.state.selection, const ft.TextSelection(5));
      expect(inside.state.toolbar.activeMarks, contains('code'));
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  for (final (leading, wrap) in [
    (true, false),
    (false, false),
    (false, true),
  ]) {
    for (final outside in [true, false]) {
      for (final kind in [PointerDeviceKind.mouse, PointerDeviceKind.touch]) {
        testWidgets(
          '$kind places code caret leading=$leading wrapped=$wrap outside=$outside',
          (tester) async {
            final at = leading ? 1 : 5;
            final c = wrapped()..setSelection(ft.TextSelection(at));
            final view = await mount(tester, c, width: wrap ? 56 : 400);
            if (outside) await arrow(tester, left: leading);
            final rect = view.debugCaretMetrics!.rect;
            c.setSelection(const ft.TextSelection(3));
            await tester.pump();
            await tester.pump();
            final point =
                tester.getTopLeft(find.byType(ft.TiptapEditor)) + rect.center;
            await tester.tapAt(point, kind: kind);
            await tester.pump();
            await tester.pump();
            expect(c.state.selection, ft.TextSelection(at));
            expect(c.state.toolbar.activeMarks.contains('code'), !outside);
            expect(view.debugCaretMetrics!.rect, rect);
          },
        );
      }

      testWidgets(
        'secondary click and paste leading=$leading wrapped=$wrap outside=$outside',
        (tester) async {
          final messenger = tester.binding.defaultBinaryMessenger;
          messenger.setMockMethodCallHandler(
            SystemChannels.platform,
            (call) async =>
                call.method == 'Clipboard.getData' ? {'text': 'X'} : null,
          );
          addTearDown(
            () => messenger.setMockMethodCallHandler(
              SystemChannels.platform,
              null,
            ),
          );
          final at = leading ? 1 : 5;
          final c = wrapped()..setSelection(ft.TextSelection(at));
          final view = await mount(tester, c, width: wrap ? 56 : 400);
          if (outside) await arrow(tester, left: leading);
          final rect = view.debugCaretMetrics!.rect;
          if (!wrap) await arrow(tester, left: leading != outside);
          final revision = c.revision;
          final point =
              tester.getTopLeft(find.byType(ft.TiptapEditor)) + rect.center;
          await tester.tapAt(
            point,
            kind: PointerDeviceKind.mouse,
            buttons: kSecondaryMouseButton,
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
          if (wrap) expect(c.revision, revision);
          expect(c.state.selection, ft.TextSelection(at));
          expect(c.state.toolbar.activeMarks.contains('code'), !outside);
          await tester.tap(find.text('Paste'));
          await tester.pump();
          await tester.pump();
          expect(c.state.doc.textContent, leading ? 'Xabcdxy' : 'abcdXxy');
          expect(
            c.state.doc
                .resolve(at)
                .nodeAfter!
                .marks
                .any((m) => m.type == 'code'),
            !outside,
          );
        },
        variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      );
    }
  }

  for (final page in [false, true]) {
    testWidgets(
      'vertical movement keeps the visual side at a shared offset page=$page',
      (tester) async {
        final c = paragraph([code('abcd')])
          ..setSelection(const ft.TextSelection(5));
        final view = await mount(tester, c, width: 56, height: page ? 34 : 120);
        double baseline() =>
            view.debugCaretMetrics!.baseline + view.scrollController.offset;
        final inside = baseline();
        await key(
          tester,
          page ? LogicalKeyboardKey.pageDown : LogicalKeyboardKey.arrowDown,
        );
        expect(c.state.selection, const ft.TextSelection(5));
        expect(c.state.storedMarks, isEmpty);
        expect(view.geometry!.lineBoundary(5).start, 5);
        expect(baseline(), greaterThan(inside));
        await key(
          tester,
          page ? LogicalKeyboardKey.pageUp : LogicalKeyboardKey.arrowUp,
        );
        expect(c.state.selection, const ft.TextSelection(5));
        expect(c.state.toolbar.activeMarks, contains('code'));
        expect(view.geometry!.lineBoundary(5).start, 1);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.windows),
    );
  }

  testWidgets(
    'ArrowUp from line three lands outside the wrapped code on line two',
    (tester) async {
      final c = paragraph([code('abcd'), schema.node('text', text: 'xyzxyz')])
        ..setSelection(const ft.TextSelection(7));
      final view = await mount(tester, c, width: 56);
      expect(view.geometry!.lineBoundary(7).start, 7);
      await key(tester, LogicalKeyboardKey.arrowUp);
      expect(c.state.selection, const ft.TextSelection(5));
      expect(c.state.storedMarks, isEmpty);
      expect(view.geometry!.lineBoundary(5).start, 5);
      await key(tester, LogicalKeyboardKey.arrowDown);
      expect(c.state.selection, const ft.TextSelection(7));
    },
  );

  testWidgets(
    'wrapped code edge uses the visible line for native input and vertical movement',
    (tester) async {
      final c = paragraph([code('abcd'), schema.node('text', text: 'xyzxyz')]);
      c.setSelection(const ft.TextSelection(5));
      final view = await mount(tester, c, width: 56);
      Rect caret() {
        final rect = view.debugCaretMetrics!.rect;
        final native =
            tester.testTextInput.log
                    .lastWhere(
                      (call) => call.method == 'TextInput.setCaretRect',
                    )
                    .arguments
                as Map;
        expect(native['y'], closeTo(rect.top, .01));
        expect(native['x'], closeTo(rect.left, .01));
        return rect;
      }

      final inside = caret();
      await arrow(tester);
      final outside = caret();
      expect(c.state.selection, const ft.TextSelection(5));
      expect(outside.top, greaterThan(inside.bottom));
      final geometry = view.geometry!;
      Future<void> vertical(
        LogicalKeyboardKey key,
        Rect rect,
        double step,
      ) async {
        final target = geometry.positionForOffset(
          Offset(rect.left, rect.center.dy + step),
        );
        expect(target, isNot(5));
        await tester.sendKeyEvent(key);
        await tester.pump();
        expect(c.state.selection.head, target);
      }

      await vertical(LogicalKeyboardKey.arrowUp, outside, -30);
      c.setSelection(const ft.TextSelection(5));
      await tester.pump();
      await tester.pump();
      await vertical(LogicalKeyboardKey.arrowDown, inside, 30);
    },
  );

  testWidgets('reveal follows a wrapped code pad only after stepping outside', (
    tester,
  ) async {
    final c = paragraph([code('abcd'), schema.node('text', text: 'xyzxyz')]);
    c.setSelection(const ft.TextSelection(5));
    final view = await mount(tester, c, width: 56, height: 60);
    await tester.pump(const Duration(milliseconds: 250));
    expect(view.scrollController.offset, 0);
    await arrow(tester);
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pump();
    expect(c.state.selection, const ft.TextSelection(5));
    expect(view.scrollController.offset, greaterThan(0));
    expect(view.debugCaretMetrics!.rect.bottom, lessThanOrEqualTo(37));
  });

  testWidgets('Shift+Enter keeps the insertion font of inline code', (
    tester,
  ) async {
    final c = paragraph([code('a')]);
    c.setSelection(const ft.TextSelection(2));
    final view = await mount(tester, c);
    final before = view.debugCaretMetrics!.rect;
    await key(tester, LogicalKeyboardKey.enter, shift: true);
    expect(c.state.doc.child(0).content.last.type, 'hardBreak');
    expect(c.state.toolbar.activeMarks, contains('code'));
    final after = view.debugCaretMetrics!.rect;
    expect(after.top, greaterThan(before.top));
    expect(after.height, closeTo(before.height, .01));
  });

  testWidgets('code edge cannot probe past a split combining sequence', (
    tester,
  ) async {
    final c = paragraph([code('a'), schema.node('text', text: '\u0301bc')]);
    final view = await mount(tester, c);
    final start = view.debugCaretMetrics!.rect;
    c.setSelection(const ft.TextSelection(2));
    await tester.pump();
    await tester.pump();
    expect(view.debugCaretMetrics!.rect.left, greaterThan(start.left));
    expect(tester.takeException(), isNull);
  });

  for (final padding in [0.0, .5]) {
    testWidgets(
      'wrapped code uses the visual line and safe bounds with padding $padding',
      (tester) async {
        final c = paragraph([code('abcdefghijklmnop')]);
        final view = await mount(tester, c, width: 62, padding: padding);
        final first = view.debugCaretMetrics!.baseline;
        c.setSelection(const ft.TextSelection(17));
        await tester.pump();
        await tester.pump();
        final inside = view.debugCaretMetrics!;
        expect(inside.baseline, greaterThan(first));
        await arrow(tester);
        final outside = view.debugCaretMetrics!;
        expect(outside.baseline, greaterThanOrEqualTo(inside.baseline));
        expect(outside.rect.left, inInclusiveRange(-1, 62));
        expect(outside.rect.top, lessThan(outside.baseline));
        expect(outside.rect.height, greaterThan(inside.rect.height));
        if (padding == 0) expect(outside.rect.left, inside.rect.left);
      },
    );
  }

  testWidgets('RTL code edges use the visual start of the run', (tester) async {
    final c = paragraph([code('אב')]);
    final view = await mount(tester, c, direction: TextDirection.rtl);
    final inside = view.debugCaretMetrics!.rect;
    await arrow(tester, left: true);
    expect(view.debugCaretMetrics!.rect.left, greaterThan(inside.left));
  });

  for (final (name, syntax) in [('bold', '**x**'), ('highlight', '==x==')]) {
    testWidgets('stationary $name steps invalidate pending input-rule undo', (
      tester,
    ) async {
      final c = paragraph([]);
      await mount(tester, c);
      c.exec('insertText', {'text': syntax});
      await tester.pump();
      expect(c.state.canUndoInputRule, isTrue);
      expect(c.state.toolbar.activeMarks, isEmpty);
      await arrow(tester, left: true);
      expect(c.state.canUndoInputRule, isFalse);
      expect(c.state.selection, const ft.TextSelection(2));
      expect(c.state.toolbar.activeMarks, contains(name));
      await arrow(tester);
      expect(c.state.selection, const ft.TextSelection(2));
      expect(c.state.toolbar.activeMarks, isEmpty);
      c.exec('insertText', {'text': 'y'});
      expect(c.state.doc.child(0).content.last.marks, isEmpty);
    });
  }

  testWidgets('caret glides vertically and interpolates font metric height', (
    tester,
  ) async {
    final schema = ft.Schema.standard();
    final controller = ft.TiptapController(
      doc: schema.node(
        'doc',
        content: [
          schema.node('paragraph', content: [schema.node('text', text: 'abc')]),
          schema.node(
            'heading',
            attrs: {'level': 1},
            content: [schema.node('text', text: 'Heading')],
          ),
        ],
      ),
    );
    final focus = FocusNode();
    final key = GlobalKey<ft.TiptapEditorState>();
    addTearDown(controller.dispose);
    addTearDown(focus.dispose);
    await tester.pumpWidget(
      CupertinoApp(
        home: ft.TiptapEditor(
          key: key,
          controller: controller,
          focusNode: focus,
        ),
      ),
    );
    focus.requestFocus();
    await tester.pump();
    await tester.pump();
    await tester.pump();
    final from = key.currentState!.debugCaret.rect!;
    controller.setSelection(const ft.TextSelection(6));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 48));
    final middle = key.currentState!.debugCaret.rect!;
    await tester.pump(const Duration(milliseconds: 64));
    final end = key.currentState!.debugCaret.rect!;
    expect(middle.top, greaterThan(from.top));
    expect(middle.top, lessThan(end.top));
    expect(middle.height, greaterThan(from.height));
    expect(middle.height, lessThan(end.height));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('caret breathes, rests on input and stops when hidden', (
    tester,
  ) async {
    final schema = ft.Schema.standard();
    final controller = ft.TiptapController(
      doc: schema.node(
        'doc',
        content: [
          for (var i = 0; i < 20; i++)
            schema.node(
              'paragraph',
              content: [schema.node('text', text: 'a' * 100)],
            ),
        ],
      ),
    );
    final key = GlobalKey<ft.TiptapEditorState>();
    final focus = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focus.dispose);
    var readOnly = false, ticker = true, reduced = false;
    Future<void> mount() async {
      await tester.pumpWidget(
        CupertinoApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: reduced),
            child: TickerMode(
              enabled: ticker,
              child: ft.TiptapEditor(
                key: key,
                controller: controller,
                focusNode: focus,
                readOnly: readOnly,
                style: const ft.TiptapEditorStyle(
                  paragraph: TextStyle(fontSize: 17, height: 1.75),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    await mount();
    expect(key.currentState!.debugCaret.timer, isFalse);
    focus.requestFocus();
    await tester.pump();
    await tester.pump();
    final state = key.currentState!;
    expect(state.debugCaret.timer, isTrue);
    expect(state.debugCaret.rect!.height, lessThan(17 * 1.75));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 625));
    expect(state.debugCaret.opacity, greaterThan(.8));
    await tester.pump(const Duration(milliseconds: 125));
    expect(state.debugCaret.opacity, closeTo(.5, .06));
    await tester.pump(const Duration(milliseconds: 250));
    expect(state.debugCaret.opacity, lessThan(.02));
    await tester.pump(const Duration(milliseconds: 250));
    expect(state.debugCaret.opacity, inExclusiveRange(0, 1));
    controller.exec('insertText', {'text': 'z'});
    await tester.pump();
    await tester.pump();
    expect(state.debugCaret.opacity, 1);
    await tester.pump(const Duration(milliseconds: 400));
    expect(state.debugCaret.opacity, 1);
    await tester.pump(const Duration(milliseconds: 350));
    expect(state.debugCaret.opacity, lessThan(1));
    controller.setSelection(const ft.TextSelection(2, 4));
    await tester.pump();
    expect(state.debugCaret.timer, isFalse);
    controller.setSelection(const ft.TextSelection(3));
    await tester.pump();
    await tester.pump();
    expect(state.debugCaret.timer, isTrue);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    expect(state.debugCaret.timer, isFalse);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    controller.setSelection(ft.NodeSelection(controller.state.doc, 0));
    await tester.pump();
    expect(state.debugCaret.timer, isFalse);
    controller.setSelection(const ft.TextSelection(3));
    await tester.pump();
    ticker = false;
    await mount();
    expect(state.debugCaret.timer, isFalse);
    ticker = true;
    reduced = true;
    await mount();
    await tester.pump(const Duration(milliseconds: 750));
    expect(state.debugCaret.opacity, 1);
    await tester.pump(const Duration(milliseconds: 300));
    expect(state.debugCaret.opacity, 0);
    readOnly = true;
    await mount();
    expect(state.debugCaret.timer, isFalse);
    readOnly = false;
    await mount();
    focus.unfocus();
    await tester.pump();
    expect(state.debugCaret.timer, isFalse);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'selection glides; typing, IME, swap, reduced motion, offscreen and style opt-out snap',
    (tester) async {
      final schema = ft.Schema.standard();
      ft.Node doc() => schema.node(
        'doc',
        content: [
          for (var i = 0; i < 100; i++)
            schema.node(
              'paragraph',
              content: [schema.node('text', text: 'a' * 80)],
            ),
        ],
      );
      final controller = ft.TiptapController(doc: doc());
      final focus = FocusNode();
      final key = GlobalKey<ft.TiptapEditorState>();
      addTearDown(controller.dispose);
      addTearDown(focus.dispose);
      var animate = true, reduced = false;
      Future<void> mount() async {
        await tester.pumpWidget(
          CupertinoApp(
            home: MediaQuery(
              data: MediaQueryData(disableAnimations: reduced),
              child: ft.TiptapEditor(
                key: key,
                controller: controller,
                focusNode: focus,
                style: ft.TiptapEditorStyle(animateCaretMovement: animate),
              ),
            ),
          ),
        );
        await tester.pump();
      }

      await mount();
      focus.requestFocus();
      await tester.pump();
      await tester.pump();
      final state = key.currentState!;
      final from = state.debugCaret.rect!;
      controller.setSelection(const ft.TextSelection(15));
      await tester.pump();
      final target = state.geometry!.caretRect(15);
      expect(state.debugCaret.rect!.left, closeTo(from.left, .01));
      // The platform geometry remains at the real target throughout the glide.
      expect(state.geometry!.caretRect(15), target);
      await tester.pump(const Duration(milliseconds: 48));
      expect(state.debugCaret.rect!.left, greaterThan(from.left));
      expect(state.debugCaret.rect!.left, lessThan(target.left));
      await tester.pump(const Duration(milliseconds: 64));
      expect(state.debugCaret.rect!.left, closeTo(target.left, .01));
      controller.exec('insertText', {'text': 'q'});
      await tester.pump();
      await tester.pump();
      expect(
        state.debugCaret.rect!.left,
        closeTo(
          state.geometry!.caretRect(controller.state.selection.head).left,
          .01,
        ),
      );
      controller.exec('undo');
      await tester.pump();
      final undoTarget = state.geometry!.caretRect(
        controller.state.selection.head,
      );
      await tester.pump(const Duration(milliseconds: 112));
      expect(state.debugCaret.rect!.left, closeTo(undoTarget.left, .01));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 112));
      expect(
        state.debugCaret.rect!.left,
        closeTo(
          state.geometry!.caretRect(controller.state.selection.head).left,
          .01,
        ),
      );
      final oldValue = state.debugInputValue;
      final at = oldValue.selection.extentOffset;
      state.debugApplyDeltas([
        TextEditingDeltaNonTextUpdate(
          oldText: oldValue.text,
          selection: TextSelection.collapsed(offset: at + 2),
          composing: TextRange(start: at, end: at + 2),
        ),
      ]);
      await tester.pump();
      await tester.pump();
      expect(
        state.debugCaret.rect!.left,
        closeTo(
          state.geometry!.caretRect(controller.state.selection.head).left,
          .01,
        ),
      );
      final caretCalls = tester.testTextInput.log.where(
        (call) => call.method == 'TextInput.setCaretRect',
      );
      expect(caretCalls, isNotEmpty);
      expect(
        (caretCalls.last.arguments as Map)['x'],
        closeTo(
          state.geometry!.caretRect(controller.state.selection.head).left,
          .01,
        ),
      );
      state.finishComposition();
      controller.replaceDocument(doc());
      await tester.pump();
      await tester.pump();
      expect(
        state.debugCaret.rect!.left,
        closeTo(
          state.geometry!.caretRect(controller.state.selection.head).left,
          .01,
        ),
      );
      animate = false;
      await mount();
      controller.setSelection(const ft.TextSelection(4));
      await tester.pump();
      expect(
        state.debugCaret.rect!.left,
        closeTo(state.geometry!.caretRect(4).left, .01),
      );
      animate = true;
      reduced = true;
      await mount();
      controller.setSelection(const ft.TextSelection(8));
      await tester.pump();
      expect(
        state.debugCaret.rect!.left,
        closeTo(state.geometry!.caretRect(8).left, .01),
      );
      reduced = false;
      await mount();
      controller.setSelection(const ft.TextSelection(7500));
      await tester.pump();
      await tester.pump();
      expect(
        state.debugCaret.rect!.left,
        closeTo(state.geometry!.caretRect(7500).left, .01),
      );
      await tester.pumpWidget(const SizedBox());
    },
  );
}
