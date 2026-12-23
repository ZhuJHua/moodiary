import 'dart:ui' as ui;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_tiptap/flutter_tiptap.dart' as ft;

import '../support/ime.dart';
import '../support/reference_doc.dart';

// Mirrors InputConnectionAdaptor.handleKeyEvent, ACTION_DOWN: DEL and
// FORWARD_DEL produce no fallback edit.
class _AndroidKeyboard {
  _AndroidKeyboard(this.ime);
  final FakeIme ime;
  int fallbackEdits = 0, redispatched = 0;
  Future<bool> key(
    LogicalKeyboardKey key, {
    bool enterHasCharacter = true,
  }) async {
    final enter =
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter;
    final handled = await ime.tester.sendKeyEvent(
      key,
      character: enter && enterHasCharacter ? '\n' : null,
    );
    if (handled) return true;
    if (key == LogicalKeyboardKey.backspace ||
        key == LogicalKeyboardKey.delete) {
      redispatched++;
      return false;
    }
    if ((enter && enterHasCharacter) || key == LogicalKeyboardKey.tab) {
      fallbackEdits++;
      await ime.edit(
        text: key == LogicalKeyboardKey.tab ? '\t' : '\n',
        queue: ime.hasQueued,
      );
    } else if (key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.arrowRight) {
      fallbackEdits++;
      final caret =
          (ime.value.selection.extentOffset +
                  (key == LogicalKeyboardKey.arrowLeft ? -1 : 1))
              .clamp(0, ime.value.text.length);
      await ime.edit(selectionOnly: true, caret: caret, queue: ime.hasQueued);
    } else {
      redispatched++;
    }
    return false;
  }

  Future<void> commitText(String text) => ime.edit(text: text);
  Future<void> deleteSurroundingText(int before, int after) => ime.edit(
    from: (ime.value.selection.start - before).clamp(0, ime.value.text.length),
    to: (ime.value.selection.end + after).clamp(0, ime.value.text.length),
  );
}

void main() {
  final schema = ft.Schema.standard();
  ft.TiptapController document(String text) => ft.TiptapController(
    doc: schema.node(
      'doc',
      content: [
        schema.node(
          'paragraph',
          content: [if (text.isNotEmpty) schema.node('text', text: text)],
        ),
      ],
    ),
  );
  Future<GlobalKey<ft.TiptapEditorState>> mount(
    WidgetTester tester,
    ft.TiptapController controller, {
    bool autofocus = true,
    VoidCallback? onEditingTap,
  }) async {
    final key = GlobalKey<ft.TiptapEditorState>();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      CupertinoApp(
        home: ft.TiptapEditor(
          key: key,
          controller: controller,
          autofocus: autofocus,
          onEditingTap: onEditingTap,
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    return key;
  }

  for (final batched in [false, true]) {
    for (final mode in [
      'rule',
      'off',
      'bold',
      'italic',
      'code',
      'highlight',
      'link',
    ]) {
      testWidgets(
        'Pinyin respects $mode through replacements, batched=$batched',
        (tester) async {
          final c = document('');
          final key = await mount(tester, c);
          final view = key.currentState!;
          final plain = mode == 'off' || mode == 'rule';
          if (mode != 'rule' || !batched) {
            if (mode == 'rule') {
              c.exec('insertText', {'text': '**你好**'});
            } else {
              if (mode == 'off') c.exec('toggleMark', {'type': 'bold'});
              c.exec('insertText', {'text': '你好'});
              expect(
                c.state.toolbar.activeMarks.contains('bold'),
                mode == 'off',
              );
              if (mode == 'link') {
                c.exec('toggleLink', {'href': 'https://example.com'});
              } else {
                c.exec('toggleMark', {'type': mode == 'off' ? 'bold' : mode});
              }
            }
            await tester.pump();
            expect(
              c.state.toolbar.activeMarks,
              plain ? isEmpty : contains(mode),
            );
          }
          final deltas = <TextEditingDelta>[];
          var old = view.debugInputValue.text;
          void change(String text, int removed, {bool composing = false}) {
            final start = old.length - removed;
            final end = start + text.length;
            final selection = TextSelection.collapsed(offset: end);
            final range = composing
                ? TextRange(start: start, end: end)
                : TextRange.empty;
            deltas.add(
              removed == 0
                  ? TextEditingDeltaInsertion(
                      oldText: old,
                      textInserted: text,
                      insertionOffset: start,
                      selection: selection,
                      composing: range,
                    )
                  : TextEditingDeltaReplacement(
                      oldText: old,
                      replacedRange: TextRange(start: start, end: old.length),
                      replacementText: text,
                      selection: selection,
                      composing: range,
                    ),
            );
            old = old.substring(0, start) + text;
          }

          if (mode == 'rule' && batched) change('**你好**', 0);
          change('w', 0, composing: true);
          change('wo', 1, composing: true);
          change('我', 2);
          change('m', 0, composing: true);
          change('men', 1, composing: true);
          change('们', 3);
          if (batched) {
            view.debugApplyDeltas(deltas);
          } else {
            for (final delta in deltas) {
              view.debugApplyDeltas([delta]);
              await tester.pump();
              expect(
                c.state.toolbar.activeMarks,
                plain ? isEmpty : contains(mode),
              );
            }
          }
          expect(c.state.doc.textContent, '你好我们');
          final run = c.state.doc.child(0).content.last;
          expect(run.text, '我们');
          expect(run.marks.map((m) => m.type), plain ? isEmpty : [mode]);
          expect(c.state.toolbar.activeMarks, plain ? isEmpty : contains(mode));
          c.setSelection(const ft.TextSelection(1));
          expect(c.state.storedMarks, isNull);
        },
      );
    }
  }

  testWidgets(
    'IME backtick wraps only the real selection and Backspace restores it',
    (tester) async {
      final c = document('abcd')..setSelection(const ft.TextSelection(4, 2));
      final key = await mount(tester, c);
      await FakeIme.delta(tester, key, text: '`');
      expect(c.state.doc.textContent, 'abcd');
      expect(c.state.doc.child(0).child(1).marks.single.type, 'code');
      expect(c.state.storedMarks, isEmpty);
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      expect(c.state.doc.textContent, 'abcd');
      expect(c.state.selection, const ft.TextSelection(4, 2));
      expect(c.state.doc.child(0).content.single.marks, isEmpty);
      c.setSelection(const ft.TextSelection(5));
      await tester.pump();
      await FakeIme.delta(tester, key, text: '`', from: 2, to: 4);
      expect(c.state.doc.textContent, 'a`d');
      expect(c.state.canUndoInputRule, isFalse);
    },
  );

  testWidgets(
    'delayed Backspace after a Markdown rule restores its raw syntax',
    (tester) async {
      final ime = FakeIme(tester), c = document('');
      await mount(tester, c);
      ime.holdUpdates = true;
      await ime.edit(text: '**abc**');
      expect(c.state.doc.textContent, 'abc');
      await ime.edit(from: 7, to: 8);
      expect(c.state.doc.child(0).content.single.text, '**abc**');
      expect(c.state.selection, const ft.TextSelection(8));
      expect(c.state.canUndoInputRule, isFalse);
    },
  );

  testWidgets(
    'native paste of a copied slice keeps explicit marks until the paste',
    (tester) async {
      final c = document('copyPill');
      c.setSelection(const ft.TextSelection(1, 5));
      c.exec('toggleMark', {'type': 'bold'});
      await c.copy(write: (_, _) async {});
      c.setSelection(const ft.TextSelection(5, 9));
      c.exec('toggleMark', {'type': 'code'});
      c.apply(
        c.state.tr
            .setSelection(const ft.TextSelection(9))
            .setStoredMarks(const []),
      );
      final key = await mount(tester, c);
      // No intermediate setSelection transaction may clear the explicit [].
      final revision = c.revision;
      await FakeIme.delta(tester, key, text: 'copy');
      expect(c.revision, revision + 1);
      expect(c.state.doc.textContent, 'copyPillcopy');
      expect(c.state.doc.child(0).content.last.marks.single.type, 'bold');
    },
  );

  for (final leading in [false, true]) {
    for (final inside in [false, true]) {
      testWidgets(
        'multiline IME commit at code edge leading=$leading inside=$inside',
        (tester) async {
          final c = document('pill');
          c.setSelection(const ft.TextSelection(1, 5));
          c.exec('toggleMark', {'type': 'code'});
          c.setSelection(ft.TextSelection(leading ? 1 : 5));
          final key = await mount(tester, c);
          final out = leading
              ? LogicalKeyboardKey.arrowLeft
              : LogicalKeyboardKey.arrowRight;
          await tester.sendKeyEvent(out);
          if (inside) {
            await tester.sendKeyEvent(
              leading
                  ? LogicalKeyboardKey.arrowRight
                  : LogicalKeyboardKey.arrowLeft,
            );
          }
          await tester.pump();
          expect(c.state.toolbar.activeMarks.contains('code'), inside);
          await FakeIme.delta(tester, key, text: 'one\ntwo');
          expect(c.state.doc.childCount, 2);
          final first = c.state.doc.child(0);
          expect(first.textContent, leading ? 'one' : 'pillone');
          expect(
            first.content.last.marks.contains(schema.mark('code')),
            inside,
          );
          expect(c.state.doc.child(1).textContent, leading ? 'twopill' : 'two');
        },
      );
    }
  }

  for (final backward in [false, true]) {
    final selection = backward
        ? const ft.TextSelection(4, 2)
        : const ft.TextSelection(2, 4);
    for (final batched in [false, true]) {
      testWidgets(
        'queued Backspaces undo wrap and consume only restored selection backward=$backward batched=$batched',
        (tester) async {
          final ime = FakeIme(tester), c = document('abcd');
          final marks = [schema.mark('bold')];
          c.apply(c.state.tr.setSelection(selection).setStoredMarks(marks));
          final key = await mount(tester, c);
          ime.holdUpdates = true;
          if (batched) {
            final pair = defaultTargetPlatform == TargetPlatform.iOS;
            key.currentState!.debugApplyDeltas([
              const TextEditingDeltaReplacement(
                oldText: '\u200babcd',
                replacedRange: TextRange(start: 2, end: 4),
                replacementText: '`',
                selection: TextSelection.collapsed(offset: 3),
                composing: TextRange.empty,
              ),
              for (final (native, end) in [
                ('\u200ba`d', 3),
                ('\u200bad', 2),
              ]) ...[
                if (pair)
                  TextEditingDeltaNonTextUpdate(
                    oldText: native,
                    selection: TextSelection(
                      baseOffset: end - 1,
                      extentOffset: end,
                    ),
                    composing: TextRange.empty,
                  ),
                TextEditingDeltaDeletion(
                  oldText: native,
                  deletedRange: TextRange(start: end - 1, end: end),
                  selection: TextSelection.collapsed(offset: end - 1),
                  composing: TextRange.empty,
                ),
              ],
            ]);
          } else {
            await ime.edit(text: '`');
            expect(ime.value.text, '\u200ba`d');
            expect(key.currentState!.debugInputValue.text, '\u200babcd');
            expect(c.state.canUndoInputRule, isTrue);
            expect(c.state.doc.child(0).child(1).marks.single.type, 'code');
            await ime.edit(from: 2, to: 3);
            expect(c.state.doc.textContent, 'abcd');
            expect(c.state.doc.child(0).content.single.marks, isEmpty);
            expect(c.state.selection, selection);
            expect(c.state.storedMarks, marks);
            expect(c.state.canUndoInputRule, isFalse);
            expect(ime.pending.last.text, '\u200babcd');
            expect(ime.value.text, '\u200bad');
            await ime.edit(from: 1, to: 2);
          }
          expect(c.state.doc.textContent, 'ad');
          expect(c.state.selection, const ft.TextSelection(2));
          expect(ime.pending.last.text, '\u200bad');
          expect(
            ime.pending.last.selection,
            const TextSelection.collapsed(offset: 2),
          );
        },
        variant: const TargetPlatformVariant({
          TargetPlatform.iOS,
          TargetPlatform.macOS,
          TargetPlatform.android,
        }),
      );
    }
    for (final (from, to, expected, head) in [
      (2, 2, 'aXd', 3),
      (1, 2, 'Xbcd', 2),
      (2, 3, 'abcX', 5),
    ]) {
      testWidgets(
        'edit $from..$to after delayed wrap undo backward=$backward',
        (tester) async {
          final ime = FakeIme(tester), c = document('abcd');
          c.setSelection(selection);
          await mount(tester, c);
          ime.holdUpdates = true;
          await ime.edit(text: '`');
          await ime.edit(from: 2, to: 3);
          await ime.edit(from: from, to: to, text: 'X');
          expect(c.state.doc.textContent, expected);
          expect(c.state.selection, ft.TextSelection(head));
        },
      );
    }

    testWidgets(
      'delayed iOS select-delete pair and suffix edit backward=$backward',
      (tester) async {
        final ime = FakeIme(tester), c = document('abcd');
        final marks = [schema.mark('bold')];
        c.apply(c.state.tr.setSelection(selection).setStoredMarks(marks));
        final key = await mount(tester, c);
        ime.holdUpdates = true;
        await ime.edit(text: '`');
        final native = ime.value.text;
        final pair = [
          TextEditingDeltaNonTextUpdate(
            oldText: native,
            selection: const TextSelection(baseOffset: 2, extentOffset: 3),
            composing: TextRange.empty,
          ),
          TextEditingDeltaDeletion(
            oldText: native,
            deletedRange: const TextRange(start: 2, end: 3),
            selection: const TextSelection.collapsed(offset: 2),
            composing: TextRange.empty,
          ),
        ];
        final view = key.currentState!;
        view.debugApplyDeltas(pair);
        expect(c.state.selection, selection);
        expect(c.state.storedMarks, marks);
        expect(c.state.doc.child(0).content.single.text, 'abcd');
        ime.value = view.debugInputValue;
        await ime.edit(text: '`');
        view.debugApplyDeltas([
          ...pair,
          const TextEditingDeltaReplacement(
            oldText: '\u200bad',
            replacedRange: TextRange(start: 2, end: 3),
            replacementText: 'D',
            selection: TextSelection.collapsed(offset: 3),
            composing: TextRange.empty,
          ),
        ]);
        expect(c.state.doc.textContent, 'abcD');
      },
      variant: const TargetPlatformVariant({TargetPlatform.iOS}),
    );

    for (final pair in [false, true]) {
      testWidgets(
        'batched wrap and Backspace restore range backward=$backward pair=$pair',
        (tester) async {
          final c = document('abcd');
          final marks = [schema.mark('italic')];
          c.apply(c.state.tr.setSelection(selection).setStoredMarks(marks));
          final key = await mount(tester, c);
          final view = key.currentState!;
          final original = view.debugInputValue.text;
          final wrapped = original.replaceRange(2, 4, '`');
          final batch = [
            TextEditingDeltaReplacement(
              oldText: original,
              replacedRange: const TextRange(start: 2, end: 4),
              replacementText: '`',
              selection: const TextSelection.collapsed(offset: 3),
              composing: TextRange.empty,
            ),
            if (pair)
              TextEditingDeltaNonTextUpdate(
                oldText: wrapped,
                selection: const TextSelection(baseOffset: 2, extentOffset: 3),
                composing: TextRange.empty,
              ),
            TextEditingDeltaDeletion(
              oldText: wrapped,
              deletedRange: const TextRange(start: 2, end: 3),
              selection: const TextSelection.collapsed(offset: 2),
              composing: TextRange.empty,
            ),
          ];
          view.debugApplyDeltas(batch);
          expect(c.state.doc.textContent, 'abcd');
          expect(c.state.doc.child(0).content.single.marks, isEmpty);
          expect(c.state.selection, selection);
          expect(c.state.storedMarks, marks);
          expect(c.state.canUndoInputRule, isFalse);
          view.debugApplyDeltas([
            ...batch,
            TextEditingDeltaReplacement(
              oldText: wrapped.replaceRange(2, 3, ''),
              replacedRange: const TextRange(start: 2, end: 3),
              replacementText: 'D',
              selection: const TextSelection.collapsed(offset: 3),
              composing: TextRange.empty,
            ),
          ]);
          expect(c.state.doc.textContent, 'abcD');
        },
        variant: const TargetPlatformVariant({TargetPlatform.iOS}),
      );
    }
  }

  testWidgets(
    'an in-flight delta after tapping an atom still has a native window',
    (tester) async {
      final c = ft.TiptapController(
        doc: schema.node(
          'doc',
          content: [
            schema.node('paragraph'),
            schema.node('image'),
            schema.node('paragraph'),
          ],
        ),
      );
      final key = await mount(tester, c);
      final view = key.currentState!;
      await tester.tapAt(
        tester.getTopLeft(find.byType(ft.TiptapEditor)) +
            view.geometry!.rowRect(2).center,
      );
      await tester.pump();
      expect(c.state.selection, isA<ft.NodeSelection>());
      expect(tester.testTextInput.hasAnyClients, isFalse);
      final value = view.debugInputValue;
      view.debugApplyDeltas([
        TextEditingDeltaNonTextUpdate(
          oldText: value.text,
          selection: const TextSelection.collapsed(offset: 1),
          composing: TextRange.empty,
        ),
      ]);
      expect(c.state.selection, isA<ft.TextSelection>());
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('reconversion of an earlier word ignores pending caret marks', (
    tester,
  ) async {
    final c = document('one two')..setSelection(const ft.TextSelection(8));
    final key = await mount(tester, c);
    c.exec('toggleMark', {'type': 'bold'});
    final view = key.currentState!;
    final before = view.debugInputValue;
    view.debugApplyDeltas([
      TextEditingDeltaNonTextUpdate(
        oldText: before.text,
        selection: before.selection,
        composing: const TextRange(start: 1, end: 4),
      ),
      TextEditingDeltaReplacement(
        oldText: before.text,
        replacedRange: const TextRange(start: 1, end: 4),
        replacementText: 'new',
        selection: const TextSelection.collapsed(offset: 4),
        composing: TextRange.empty,
      ),
    ]);
    expect(c.state.doc.child(0).content.single.text, 'new two');
    expect(c.state.storedMarks, isNull);
  });

  testWidgets(
    'composing caret moves preserve marks until commit exits a link',
    (tester) async {
      final c = document('');
      final key = await mount(tester, c);
      c.exec('toggleMark', {'type': 'bold'});
      c.exec('toggleLink', {'href': 'https://example.com'});
      await FakeIme.delta(
        tester,
        key,
        text: 'wo',
        composing: const TextRange(start: 1, end: 3),
      );
      final view = key.currentState!;
      view.debugApplyDeltas([
        TextEditingDeltaNonTextUpdate(
          oldText: view.debugInputValue.text,
          selection: const TextSelection.collapsed(offset: 2),
          composing: const TextRange(start: 1, end: 3),
        ),
      ]);
      expect(c.state.selection, const ft.TextSelection(2));
      expect(c.state.storedMarks!.map((m) => m.type), ['link', 'bold']);
      await FakeIme.delta(tester, key, text: '我 ', from: 1, to: 3);
      expect(c.state.doc.textContent, '我 ');
      expect(c.state.doc.child(0).content.first.marks.map((m) => m.type), [
        'link',
        'bold',
      ]);
      expect(c.state.doc.child(0).content.last.marks.single.type, 'bold');
      expect(c.state.storedMarks!.single.type, 'bold');
      expect(c.state.toolbar.activeMarks, {'bold'});
    },
  );

  testWidgets('macOS candidate navigation replaces all marked text', (
    tester,
  ) async {
    final ime = FakeIme(tester), c = document('');
    await mount(tester, c);
    // Marked text with its selected clause, as sent by the Zhuyin IME.
    for (final (marked, start, end) in [
      ('你好', 2, 2),
      ('你好', 0, 1),
      ('妳好', 0, 1),
      ('👋好', 0, 2),
      ('🙋好', 0, 2),
      ('你好', 0, 1),
      ('你好', 1, 1),
    ]) {
      final old = ime.value;
      final composing = old.composing.isValid
          ? old.composing
          : const TextRange.collapsed(1);
      final reported = old.selection.isCollapsed ? composing : old.selection;
      ime.value = TextEditingValue(
        text: old.text.replaceRange(composing.start, composing.end, marked),
        selection: TextSelection(baseOffset: 1 + start, extentOffset: 1 + end),
        composing: TextRange(start: 1, end: 1 + marked.length),
      );
      await ime.message('TextInputClient.updateEditingStateWithDeltas', {
        'deltas': [
          {
            'oldText': old.text,
            'deltaText': marked,
            'deltaStart': reported.start,
            'deltaEnd': reported.end,
            'selectionBase': 1 + start,
            'selectionExtent': 1 + end,
            'composingBase': 1,
            'composingExtent': 1 + marked.length,
          },
        ],
      });
      expect(c.state.doc.textContent, marked);
      expect(c.state.selection, ft.TextSelection(1 + start, 1 + end));
    }
  }, variant: const TargetPlatformVariant({TargetPlatform.macOS}));

  testWidgets('toolbar interruption invalidates previous composing marks', (
    tester,
  ) async {
    final c = document('');
    final key = await mount(tester, c);
    c.exec('toggleMark', {'type': 'bold'});
    await FakeIme.delta(
      tester,
      key,
      text: 'w',
      composing: const TextRange(start: 1, end: 2),
    );
    c.exec('toggleMark', {'type': 'bold'});
    await tester.pump();
    await FakeIme.delta(
      tester,
      key,
      text: 'm',
      composing: const TextRange(start: 2, end: 3),
    );
    await FakeIme.delta(tester, key, text: '们', from: 2, to: 3);
    expect(c.state.doc.child(0).content.last.marks, isEmpty);
  });

  for (final mode in ['toggleMark', 'markdown', 'html', 'plainLines']) {
    testWidgets(
      'external $mode commits active multi-syllable Pinyin composition first',
      (tester) async {
        final c = document('');
        final key = await mount(tester, c);
        await FakeIme.delta(
          tester,
          key,
          text: 'ni\u2006hao',
          composing: const TextRange(start: 1, end: 7),
        );
        expect(c.composing.isCollapsed, isFalse);
        switch (mode) {
          case 'toggleMark':
            c.exec('toggleMark', {'type': 'bold'});
            expect(c.composing, TextRange.empty);
            expect(key.currentState!.debugInputValue.text, '\u200bnihao');
            await FakeIme.delta(tester, key, text: '!');
            final block = c.state.doc.child(0);
            expect(block.textContent, 'nihao!');
            expect(block.content.first.marks, isEmpty);
            expect(block.content.last.text, '!');
            expect(block.content.last.marks.single.type, 'bold');
          case 'markdown':
            await c.paste(
              text: '**bold**',
              onPasteText: (_) async => schema
                  .node(
                    'doc',
                    content: [
                      schema.node(
                        'paragraph',
                        content: [
                          schema.node(
                            'text',
                            text: 'bold',
                            marks: [schema.mark('bold')],
                          ),
                        ],
                      ),
                    ],
                  )
                  .toJson(),
            );
            expect(c.composing, TextRange.empty);
            expect(c.state.doc.textContent, 'nihaobold');
            expect(c.state.doc.child(0).content.last.marks.single.type, 'bold');
          case 'html':
            await c.pasteHtml('<b>bold</b>', text: 'bold');
            expect(c.composing, TextRange.empty);
            expect(c.state.doc.textContent, 'nihaobold');
            expect(c.state.doc.child(0).content.last.marks.single.type, 'bold');
          case _:
            c.insertPlainText('one\ntwo');
            expect(c.composing, TextRange.empty);
            expect(c.state.doc.child(0).textContent, 'nihaoone');
            expect(c.state.doc.child(1).textContent, 'two');
        }
        expect(c.state.doc.toJson().toString(), isNot(contains('\u2006')));
      },
      variant: const TargetPlatformVariant({TargetPlatform.iOS}),
    );
  }

  const androidPlatform = TargetPlatformVariant({TargetPlatform.android});
  for (final blockType in [
    'reference paragraph',
    'heading',
    'long paragraph',
  ]) {
    for (final batched in [false, true]) {
      for (final correction in ['hellodu', 'during', 'yellow']) {
        testWidgets(
          'iOS replaces a word before space in $blockType with batched deltas $batched to $correction',
          (tester) async {
            final ime = FakeIme(tester);
            final fixture = schema.parse(referenceDocument);
            final block = blockType == 'reference paragraph'
                ? fixture.blocks.first
                : schema.node(
                    blockType == 'heading' ? 'heading' : 'paragraph',
                    attrs: blockType == 'heading' ? {'level': 2} : null,
                    content: [
                      schema.node(
                        'text',
                        text: blockType == 'heading'
                            ? 'A heading'
                            : List.filled(900, 'word').join(),
                      ),
                    ],
                  );
            final controller = ft.TiptapController(
              doc: schema.node('doc', content: [block]),
            );
            final original = block.textContent;
            final end = block.content.size + 1;
            controller.setSelection(ft.TextSelection(end));
            final key = await mount(tester, controller);
            for (final text in [' hello', 'd', 'u']) {
              await ime.edit(text: text);
              await tester.pump(const Duration(milliseconds: 350));
            }
            final before = ime.value;
            final wordStart = before.selection.extentOffset - 7;
            final replaced = before.text.replaceRange(
              wordStart,
              wordStart + 7,
              correction,
            );
            final caret = wordStart + correction.length;
            final deltas = <TextEditingDelta>[
              TextEditingDeltaNonTextUpdate(
                oldText: before.text,
                selection: before.selection,
                composing: TextRange(start: wordStart, end: wordStart + 7),
              ),
              TextEditingDeltaReplacement(
                oldText: before.text,
                replacedRange: TextRange(start: wordStart, end: wordStart + 7),
                replacementText: correction,
                selection: TextSelection.collapsed(offset: caret),
                composing: TextRange.empty,
              ),
              TextEditingDeltaNonTextUpdate(
                oldText: replaced,
                selection: TextSelection.collapsed(offset: caret),
                composing: TextRange.empty,
              ),
              TextEditingDeltaInsertion(
                oldText: replaced,
                textInserted: ' ',
                insertionOffset: caret,
                selection: TextSelection.collapsed(offset: caret + 1),
                composing: TextRange.empty,
              ),
            ];
            if (batched) {
              key.currentState!.debugApplyDeltas(deltas);
            } else {
              for (final delta in deltas) {
                key.currentState!.debugApplyDeltas([delta]);
                await tester.pump();
              }
            }
            expect(
              controller.state.doc.blocks.first.textContent,
              '$original $correction ',
            );
            expect(
              controller.state.selection,
              ft.TextSelection(end + correction.length + 2),
            );
            final expectedText =
                '\u200b${block.content.inlineText(breaks: true)} $correction ';
            expect(key.currentState!.debugInputValue.text, expectedText);
            expect(
              key.currentState!.debugInputValue.selection,
              TextSelection.collapsed(offset: expectedText.length),
            );
            await tester.pump();
          },
          variant: const TargetPlatformVariant({TargetPlatform.iOS}),
        );
      }
    }
  }
  for (final correction in ['hellodu', 'during']) {
    for (final extraWords in [0, 600]) {
      for (final holdUpdates in [false, true]) {
        testWidgets(
          'iOS autocorrection to $correction after a reference with $extraWords extra words and held updates $holdUpdates preserves text and selection',
          (tester) async {
            final ime = FakeIme(tester);
            final controller = ft.TiptapController(
              doc: schema.parse(referenceDocument),
            );
            if (extraWords > 0) {
              controller.setSelection(
                ft.TextSelection(
                  controller.state.doc.blocks.first.content.size + 1,
                ),
              );
              controller.exec('insertText', {
                'text': List.filled(extraWords, 'word').join(),
              });
            }
            final original = controller.state.doc.blocks.first.textContent;
            final end = controller.state.doc.blocks.first.content.size + 1;
            controller.setSelection(ft.TextSelection(end));
            final key = await mount(tester, controller);
            ime.holdUpdates = holdUpdates;
            for (final text in [' hello', 'd', 'u']) {
              await ime.edit(text: text);
              await tester.pump();
              if (!holdUpdates || extraWords == 0) {
                expect(key.currentState!.debugInputValue, ime.value);
              }
            }
            await ime.edit(text: ' ');
            final before = ime.value;
            final wordStart = before.text.length - 'hellodu '.length;
            final correctedText = before.text.replaceRange(
              wordStart,
              before.text.length,
              '$correction ',
            );
            key.currentState!.debugApplyDeltas([
              TextEditingDeltaNonTextUpdate(
                oldText: before.text,
                selection: before.selection,
                composing: TextRange(start: wordStart, end: before.text.length),
              ),
              TextEditingDeltaReplacement(
                oldText: before.text,
                replacedRange: TextRange(
                  start: wordStart,
                  end: before.text.length,
                ),
                replacementText: '$correction ',
                selection: TextSelection.collapsed(
                  offset: correctedText.length,
                ),
                composing: TextRange.empty,
              ),
              TextEditingDeltaNonTextUpdate(
                oldText: correctedText,
                selection: TextSelection.collapsed(
                  offset: correctedText.length,
                ),
                composing: TextRange.empty,
              ),
            ]);
            expect(
              controller.state.doc.blocks.first.textContent,
              '$original $correction ',
            );
            expect(
              controller.state.selection,
              ft.TextSelection(end + correction.length + 2),
            );
            expect(
              key.currentState!.debugInputValue,
              TextEditingValue(
                text: correctedText,
                selection: TextSelection.collapsed(
                  offset: correctedText.length,
                ),
              ),
            );
            await tester.pump();
          },
          variant: const TargetPlatformVariant({TargetPlatform.iOS}),
        );
      }
    }
  }
  for (final change in [
    'selection',
    'text',
    'multiline',
    'marks',
    'block type',
    'undo',
    'redo',
    'document replacement',
    'hard break',
    'composition commit',
    'search selection',
  ]) {
    testWidgets(
      'native editing value follows $change',
      (tester) async {
        final ime = FakeIme(tester);
        final controller = ft.TiptapController(
          doc: schema.node(
            'doc',
            content: [
              schema.node(
                'paragraph',
                content: [
                  schema.node('text', text: 'before '),
                  schema.node('diaryLink', attrs: {'id': '42', 'label': '日记'}),
                  schema.node('text', text: ' tail'),
                ],
              ),
            ],
          ),
        );
        controller.setSelection(const ft.TextSelection(14));
        final key = await mount(tester, controller);
        var expected = const TextEditingValue(
          text: '\u200bbefore \ufffc tail',
          selection: TextSelection.collapsed(offset: 14),
        );
        expect(ime.value, expected);
        ime.sent.clear();
        switch (change) {
          case 'selection':
            controller.setSelection(const ft.TextSelection(10, 14));
            expected = expected.copyWith(
              selection: const TextSelection(baseOffset: 10, extentOffset: 14),
            );
          case 'text':
            controller.exec('insertText', {'text': ' hello'});
            expected = expected.copyWith(
              text: '${expected.text} hello',
              selection: const TextSelection.collapsed(offset: 20),
            );
          case 'multiline':
            controller.insertPlainText('line1\nline2');
            expected = const TextEditingValue(
              text: '\u200bline2',
              selection: TextSelection.collapsed(offset: 6),
            );
          case 'marks':
            controller.setSelection(const ft.TextSelection(10, 14));
            controller.exec('toggleMark', {'type': 'bold'});
            expected = expected.copyWith(
              selection: const TextSelection(baseOffset: 10, extentOffset: 14),
            );
          case 'block type':
            controller.exec('setHeading', {'level': 2});
          case 'undo':
            controller.insertPlainText('word');
            controller.exec('undo');
          case 'redo':
            controller.insertPlainText('word');
            controller.exec('undo');
            controller.exec('redo');
            expected = expected.copyWith(
              text: '${expected.text}word',
              selection: const TextSelection.collapsed(offset: 18),
            );
          case 'document replacement':
            controller.replaceDocument(
              schema.node(
                'doc',
                content: [
                  schema.node(
                    'paragraph',
                    content: [schema.node('text', text: 'new')],
                  ),
                ],
              ),
            );
            expected = const TextEditingValue(
              text: '\u200bnew',
              selection: TextSelection.collapsed(offset: 1),
            );
          case 'hard break':
            controller.exec('hardBreak');
            expected = expected.copyWith(
              text: '${expected.text}\n',
              selection: const TextSelection.collapsed(offset: 15),
            );
          case 'composition commit':
            await ime.edit(
              text: 'hello',
              composing: const TextRange(start: 14, end: 19),
            );
            await tester.pump();
            expect(ime.value.composing, const TextRange(start: 14, end: 19));
            expect(key.currentState!.debugInputValue, ime.value);
            key.currentState!.finishComposition();
            expected = expected.copyWith(
              text: '${expected.text}hello',
              selection: const TextSelection.collapsed(offset: 19),
            );
          case 'search selection':
            controller.startSearch('tail');
            for (
              var frame = 0;
              frame < 20 && !controller.searchStatus.value.complete;
              frame++
            ) {
              await tester.pump(const Duration(milliseconds: 10));
            }
            expect(controller.searchStatus.value.complete, isTrue);
            expected = expected.copyWith(
              selection: const TextSelection(baseOffset: 10, extentOffset: 14),
            );
        }
        await tester.pump();
        await tester.pump();
        expect(key.currentState!.debugInputValue, expected);
        expect(ime.value, expected);
        if (defaultTargetPlatform == TargetPlatform.iOS) {
          final rects =
              ime.calls
                      .lastWhere(
                        (call) => call.method == 'TextInput.setSelectionRects',
                      )
                      .arguments
                  as List;
          expect((rects.last as List)[4], expected.selection.extentOffset);
        }
        if (change != 'block type') expect(ime.sent, contains(expected));
        final sent = ime.sent.length;
        controller.clearSearch();
        await tester.pump();
        expect(ime.value, expected);
        expect(ime.sent, hasLength(sent));
      },
      variant: const TargetPlatformVariant({
        TargetPlatform.iOS,
        TargetPlatform.android,
      }),
    );
  }
  for (final key in [LogicalKeyboardKey.backspace, LogicalKeyboardKey.delete]) {
    testWidgets(
      'Android $key is handled once; engine has no deletion fallback',
      (tester) async {
        final ime = FakeIme(tester), c = document('');
        final keyboard = _AndroidKeyboard(ime);
        await mount(tester, c);
        await keyboard.commitText('abcd');
        if (key == LogicalKeyboardKey.delete) {
          await ime.edit(selectionOnly: true, caret: 4);
        }
        final sent = ime.sent.length;
        expect(await keyboard.key(key), isTrue);
        expect(c.state.doc.blocks.first.textContent, 'abc');
        expect(ime.value.text, '\u200babc');
        expect(
          ime.sent.length,
          sent + 1,
          reason: 'framework edit must update the actual native buffer',
        );
        expect(keyboard.fallbackEdits, 0);
        expect(keyboard.redispatched, 0);
        await keyboard.commitText('X');
        expect(c.state.doc.blocks.first.textContent, 'abcX');
      },
      variant: androidPlatform,
    );
  }

  testWidgets(
    'Android KEYCODE_DEL preserves live composition and deletes graphemes',
    (tester) async {
      final ime = FakeIme(tester), c = document('');
      final keyboard = _AndroidKeyboard(ime);
      await mount(tester, c);
      await ime.edit(
        text: 'Title',
        composing: const TextRange(start: 1, end: 6),
      );
      expect(await keyboard.key(LogicalKeyboardKey.backspace), isTrue);
      expect(c.state.doc.blocks.first.textContent, 'Titl');
      expect(c.composing, const TextRange(start: 1, end: 5));
      expect(ime.value.composing, c.composing);
      await ime.edit(selectionOnly: true);
      c.exec('undo');
      expect(c.state.doc.blocks.first.textContent, '');
      await keyboard.commitText('a👨‍👩‍👧‍👦b');
      await keyboard.key(LogicalKeyboardKey.backspace);
      await keyboard.key(LogicalKeyboardKey.backspace);
      expect(c.state.doc.blocks.first.textContent, 'a');
      expect(ime.value.text, '\u200ba');
    },
    variant: androidPlatform,
  );

  for (final keyEvent in [true, false]) {
    testWidgets(
      'Android ${keyEvent ? 'KEYCODE_DEL' : 'deleteSurroundingText'} deletes the empty-paragraph sentinel and joins',
      (tester) async {
        final ime = FakeIme(tester);
        final c = ft.TiptapController(
          state: ft.EditorState(
            doc: schema.node(
              'doc',
              content: [
                schema.node(
                  'paragraph',
                  content: [schema.node('text', text: 'ab')],
                ),
                schema.node('paragraph'),
              ],
            ),
            selection: const ft.TextSelection(5),
          ),
        );
        final keyboard = _AndroidKeyboard(ime);
        await mount(tester, c);
        expect(ime.value.text, '\u200b');
        if (keyEvent) {
          expect(await keyboard.key(LogicalKeyboardKey.backspace), isTrue);
        } else {
          await keyboard.deleteSurroundingText(1, 0);
        }
        expect(c.state.doc.childCount, 1);
        expect(c.state.doc.blocks.first.textContent, 'ab');
        expect(c.state.selection.head, 3);
        expect(ime.value.text, '\u200bab');
        await keyboard.commitText('c');
        expect(c.state.doc.blocks.first.textContent, 'abc');
      },
      variant: androidPlatform,
    );
  }

  testWidgets(
    'Android direct commitText and deleteSurroundingText edits are not echoed or duplicated',
    (tester) async {
      final ime = FakeIme(tester), c = document('');
      final keyboard = _AndroidKeyboard(ime);
      await mount(tester, c);
      final sent = ime.sent.length;
      await keyboard.commitText('abcd');
      await keyboard.deleteSurroundingText(1, 0);
      expect(c.state.doc.blocks.first.textContent, 'abc');
      expect(ime.sent.length, sent);
      await ime.edit(selectionOnly: true, caret: 3);
      await keyboard.deleteSurroundingText(0, 1);
      expect(c.state.doc.blocks.first.textContent, 'ab');
      expect(ime.value.text, '\u200bab');
      expect(ime.sent.length, sent);
    },
    variant: androidPlatform,
  );

  testWidgets(
    'Android KEYCODE_DEL can undo an input rule and keeps native Enter and document-owned arrows',
    (tester) async {
      final ime = FakeIme(tester), c = document('');
      final keyboard = _AndroidKeyboard(ime);
      await mount(tester, c);
      await keyboard.commitText('## ');
      expect(c.state.doc.blocks.first.type, 'heading');
      expect(await keyboard.key(LogicalKeyboardKey.backspace), isTrue);
      expect(c.state.doc.blocks.first.type, 'paragraph');
      expect(c.state.doc.blocks.first.textContent, '## ');
      expect(ime.value.text, '\u200b## ');
      await keyboard.commitText('abc');
      expect(await keyboard.key(LogicalKeyboardKey.arrowLeft), isTrue);
      await keyboard.commitText('X');
      expect(c.state.doc.blocks.first.textContent, '## abXc');
      expect(await keyboard.key(LogicalKeyboardKey.enter), isFalse);
      expect(c.state.doc.blocks.map((b) => b.textContent), ['## abX', 'c']);
      expect(keyboard.fallbackEdits, 1);
      expect(keyboard.redispatched, 0);
    },
    variant: androidPlatform,
  );

  testWidgets(
    'Android deletion repeats and first-empty-block sentinel stay synchronized',
    (tester) async {
      final ime = FakeIme(tester), c = document('');
      await mount(tester, c);
      await ime.edit(text: 'ab');
      expect(
        await tester.sendKeyDownEvent(LogicalKeyboardKey.backspace),
        isTrue,
      );
      expect(
        await tester.sendKeyRepeatEvent(LogicalKeyboardKey.backspace),
        isTrue,
      );
      expect(await tester.sendKeyUpEvent(LogicalKeyboardKey.backspace), isTrue);
      expect(c.state.doc.blocks.first.textContent, '');
      expect(ime.value.text, '\u200b');
      final keyboard = _AndroidKeyboard(ime);
      await keyboard.key(LogicalKeyboardKey.backspace);
      expect(c.state.doc.blocks.first.textContent, '');
      expect(ime.value.text, '\u200b');
      await keyboard.deleteSurroundingText(1, 0);
      expect(c.state.doc.blocks.first.textContent, '');
      expect(ime.value.text, '\u200b');
      await keyboard.commitText('X');
      expect(c.state.doc.blocks.first.textContent, 'X');
    },
    variant: androidPlatform,
  );

  testWidgets(
    'Android forward Delete joins at the end of the native block window',
    (tester) async {
      final ime = FakeIme(tester);
      final c = ft.TiptapController(
        state: ft.EditorState(
          doc: schema.node(
            'doc',
            content: [
              schema.node(
                'paragraph',
                content: [schema.node('text', text: 'ab')],
              ),
              schema.node(
                'paragraph',
                content: [schema.node('text', text: 'cd')],
              ),
            ],
          ),
          selection: const ft.TextSelection(3),
        ),
      );
      await mount(tester, c);
      final keyboard = _AndroidKeyboard(ime);
      expect(await keyboard.key(LogicalKeyboardKey.delete), isTrue);
      expect(c.state.doc.childCount, 1);
      expect(c.state.doc.blocks.first.textContent, 'abcd');
      expect(ime.value.text, '\u200babcd');
      expect(ime.value.selection.extentOffset, 3);
      await keyboard.key(LogicalKeyboardKey.backspace);
      expect(c.state.doc.blocks.first.textContent, 'acd');
      expect(keyboard.fallbackEdits, 0);
    },
    variant: androidPlatform,
  );

  testWidgets(
    'Android deletion keys in a long paragraph keep their document position',
    (tester) async {
      final ime = FakeIme(tester),
          c = document(
            '${List.filled(2499, 'a').join()}XYZ${List.filled(2498, 'b').join()}',
          );
      c.setSelection(const ft.TextSelection(2501));
      await mount(tester, c);
      final keyboard = _AndroidKeyboard(ime);
      await keyboard.key(LogicalKeyboardKey.backspace);
      await keyboard.key(LogicalKeyboardKey.delete);
      expect(c.state.doc.blocks.first.textContent.length, 4998);
      expect(
        c.state.doc.blocks.first.textContent.substring(2497, 2502),
        'aaZbb',
      );
      expect(c.state.selection.head, 2500);
      expect(ime.value.text, '\u200b${c.state.doc.blocks.first.textContent}');
      await keyboard.commitText('Q');
      expect(
        c.state.doc.blocks.first.textContent.substring(2497, 2503),
        'aaQZbb',
      );
    },
    variant: androidPlatform,
  );

  testWidgets(
    'Android soft Enter with Unicode zero is handled once after earlier text deltas',
    (tester) async {
      final ime = FakeIme(tester);
      final c = ft.TiptapController(commands: const ft.EditorCommands());
      await mount(tester, c);
      final keyboard = _AndroidKeyboard(ime);
      await keyboard.commitText('## ');
      await keyboard.commitText('Hea');
      final text = keyboard.commitText('ding');
      expect(c.state.doc.blocks.first.textContent, 'Heading');
      final key = keyboard.key(
        LogicalKeyboardKey.enter,
        enterHasCharacter: false,
      );
      await text;
      expect(await key, isTrue);
      expect(c.state.doc.blocks.map((b) => (b.type, b.textContent)), [
        ('heading', 'Heading'),
        ('paragraph', ''),
      ]);
      expect(ime.value.text, '\u200b');
      expect(keyboard.fallbackEdits, 0);
      expect(keyboard.redispatched, 0);
      await keyboard.commitText('next');
      expect(c.state.doc.blocks[1].textContent, 'next');
    },
    variant: androidPlatform,
  );

  testWidgets('Android IME_ACTION_NONE requests a newline without a delta', (
    tester,
  ) async {
    final ime = FakeIme(tester), c = document('');
    final keyboard = _AndroidKeyboard(ime);
    await mount(tester, c);
    await keyboard.commitText('ab');
    await ime.returnAction();
    expect(c.state.doc.blocks.map((b) => b.textContent), ['ab', '']);
    expect(ime.value.text, '\u200b');
    await keyboard.commitText('cd');
    await keyboard.commitText('\n');
    expect(c.state.doc.blocks.map((b) => b.textContent), ['ab', 'cd', '']);
  }, variant: androidPlatform);

  bool mobileInput() =>
      defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.android;
  const platforms = TargetPlatformVariant({
    TargetPlatform.iOS,
    TargetPlatform.android,
    TargetPlatform.macOS,
  });

  ft.TiptapController headingController() => ft.TiptapController(
    doc: schema.node('doc', content: [schema.node('paragraph')]),
    // Isolate input ordering from the host's optional trailing-node plugin.
    commands: const ft.EditorCommands(),
  );
  void expectHeading(ft.TiptapController c) {
    expect(c.state.doc.toJson(), {
      'type': 'doc',
      'attrs': {'v': 3},
      'content': [
        {
          'type': 'heading',
          'attrs': {'level': 2},
          'content': [
            {'type': 'text', 'text': 'Heading'},
          ],
        },
        {'type': 'paragraph'},
      ],
    });
    expect(c.state.selection.head, 10);
  }

  testWidgets('a delta applies synchronously before a same-frame Return key', (
    tester,
  ) async {
    final ime = FakeIme(tester), c = headingController();
    await mount(tester, c);
    await ime.edit(text: '## ');
    await ime.edit(text: 'Hea');
    // No frame, microtask flush, or response await between delivery and key.
    final text = ime.edit(text: 'ding');
    expect(c.state.doc.blocks.first.textContent, 'Heading');
    final key = tester.sendKeyEvent(
      LogicalKeyboardKey.enter,
      character: defaultTargetPlatform == TargetPlatform.android ? '\n' : null,
    );
    await text;
    expect(await key, !mobileInput());
    if (mobileInput()) {
      expect(c.state.doc.childCount, 1);
      await ime.edit(text: '\n');
    }
    expectHeading(c);
    // Apple engines notify the action alongside the newline insertion.
    if (defaultTargetPlatform != TargetPlatform.android) {
      await ime.returnAction();
    }
    expectHeading(c);
  }, variant: platforms);

  testWidgets(
    'mobile Return cannot overtake text still queued by the native IME',
    (tester) async {
      final ime = FakeIme(tester), c = headingController();
      await mount(tester, c);
      await ime.edit(text: '## ');
      await ime.edit(text: 'Hea');
      await ime.edit(text: 'ding', queue: true);
      final key = tester.sendKeyEvent(
        LogicalKeyboardKey.enter,
        character: defaultTargetPlatform == TargetPlatform.android
            ? '\n'
            : null,
      );
      final text = ime.flush();
      expect(await key, isFalse);
      await text;
      expect(c.state.doc.childCount, 1);
      expect(c.state.doc.blocks.first.textContent, 'Heading');
      await ime.edit(text: '\n');
      if (defaultTargetPlatform != TargetPlatform.android) {
        await ime.returnAction();
      }
      expectHeading(c);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.iOS,
      TargetPlatform.android,
    }),
  );

  for (final operation in ['backspace', 'delete', 'left']) {
    testWidgets(
      'same-frame text precedes $operation through the platform owner',
      (tester) async {
        final ime = FakeIme(tester),
            c = document(operation == 'delete' ? ' tail' : '');
        await mount(tester, c);
        await ime.edit(text: 'abc');
        final android = defaultTargetPlatform == TargetPlatform.android;
        final androidDelete = android && operation != 'left';
        final queued = mobileInput() && !androidDelete && operation != 'left';
        final text = ime.edit(text: 'd', queue: queued);
        expect(
          c.state.doc.blocks.first.textContent,
          startsWith(queued ? 'abc' : 'abcd'),
        );
        final logical = switch (operation) {
          'backspace' => LogicalKeyboardKey.backspace,
          'delete' => LogicalKeyboardKey.delete,
          _ => LogicalKeyboardKey.arrowLeft,
        };
        final key = android
            ? _AndroidKeyboard(ime).key(logical)
            : tester.sendKeyEvent(logical);
        await text;
        expect(
          await key,
          operation == 'left' || androidDelete || !mobileInput(),
        );
        if (mobileInput()) {
          await ime.flush();
          if (!android && operation != 'left') {
            final caret = ime.value.selection.extentOffset;
            if (operation == 'left') {
              await ime.edit(selectionOnly: true, caret: caret - 1);
            } else {
              await ime.edit(
                from: operation == 'backspace' ? caret - 1 : caret,
                to: operation == 'backspace' ? caret : caret + 1,
              );
            }
          }
        }
        await ime.edit(text: 'X');
        expect(c.state.doc.blocks.first.textContent, switch (operation) {
          'backspace' => 'abcX',
          'delete' => 'abcdXtail',
          _ => 'abcXd',
        });
      },
      variant: platforms,
    );
  }

  testWidgets(
    'mobile document navigation owns keys outside composition',
    (tester) async {
      final c = document('abc');
      final ime = FakeIme(tester);
      await mount(tester, c);
      c.setSelection(const ft.TextSelection(2));
      expect(await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight), true);
      expect(c.state.selection, const ft.TextSelection(3));
      expect(await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft), true);
      expect(c.state.selection, const ft.TextSelection(2));
      await ime.edit(text: 'X');
      expect(c.state.doc.blocks.first.textContent, 'aXbc');
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.iOS,
      TargetPlatform.android,
    }),
  );

  testWidgets('Tab focus traversal stays behind earlier text input', (
    tester,
  ) async {
    final ime = FakeIme(tester), c = document('');
    final target = FocusNode();
    addTearDown(c.dispose);
    addTearDown(target.dispose);
    await tester.pumpWidget(
      CupertinoApp(
        home: Column(
          children: [
            Expanded(child: ft.TiptapEditor(controller: c, autofocus: true)),
            Focus(focusNode: target, child: const SizedBox(height: 30)),
          ],
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    await ime.edit(text: 'Hea');
    final text = ime.edit(text: 'ding', queue: mobileInput());
    expect(
      c.state.doc.blocks.first.textContent,
      mobileInput() ? 'Hea' : 'Heading',
    );
    final key = tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await text;
    expect(await key, !mobileInput());
    if (mobileInput()) {
      expect(target.hasFocus, isFalse);
      await ime.flush();
      await ime.message(
        'TextInputClient.performAction',
        'TextInputAction.next',
      );
    }
    await tester.pump();
    expect(target.hasFocus, isTrue);
    expect(c.state.doc.blocks.first.textContent, 'Heading');
  }, variant: platforms);

  testWidgets(
    'rapid native deltas are not echoed and survive a pending input rule update',
    (tester) async {
      final ime = FakeIme(tester), c = document('');
      await mount(tester, c);
      ime.sent.clear();
      ime.holdUpdates = true;
      await ime.edit(text: '#');
      await ime.edit(text: '#');
      expect(
        ime.sent,
        isEmpty,
        reason: 'ordinary typing must not reset the native input session',
      );
      await ime.edit(text: ' ');
      expect(c.state.doc.blocks.first.type, 'heading');
      expect(c.state.doc.blocks.first.attrs['level'], 2);
      expect(ime.pending, hasLength(1));
      expect(ime.value.text, '\u200b## ');
      await ime.edit(text: '中');
      await ime.edit(text: '文');
      await tester.pump();
      expect(c.state.doc.blocks.first.textContent, '中文');
      expect(c.state.selection.head, 3);
      expect(tester.takeException(), isNull);
    },
    variant: const TargetPlatformVariant({TargetPlatform.iOS}),
  );

  testWidgets(
    'stale oldText is rebased without dropping subsequent native input',
    (tester) async {
      final ime = FakeIme(tester), c = document('');
      await mount(tester, c);
      ime.holdUpdates = true;
      c.exec('insertText', {'text': 'A'});
      expect(ime.value.text, '\u200b');
      await ime.edit(text: 'B');
      await ime.edit(text: 'C');
      await tester.pump();
      expect(c.state.doc.blocks.first.textContent, 'ABC');
      expect(c.state.selection.head, 4);
    },
    variant: const TargetPlatformVariant({TargetPlatform.iOS}),
  );

  testWidgets('iOS newline delta replacing marked text commits it as-is', (
    tester,
  ) async {
    final ime = FakeIme(tester), c = document('');
    await mount(tester, c);
    ime.holdUpdates = true;
    await ime.edit(text: 'Title', composing: const TextRange(start: 1, end: 6));
    await ime.edit(from: 1, to: 6, text: '\n');
    await tester.pump();
    expect(c.state.doc.childCount, 1);
    expect(c.state.doc.blocks.first.textContent, 'Title');
    expect(c.composing, TextRange.empty);
    expect(ime.pending.last.text, '\u200bTitle');
    await ime.edit(selectionOnly: true);
    await ime.edit(text: '\n');
    await ime.returnAction();
    expect(c.state.doc.childCount, 2);
    expect(c.state.doc.blocks.first.textContent, 'Title');
  }, variant: const TargetPlatformVariant({TargetPlatform.iOS}));

  for (final hardware in [false, true]) {
    testWidgets(
      '${hardware ? 'hardware' : 'IME action'} Return commits Pinyin marked text without splitting',
      (tester) async {
        final ime = FakeIme(tester), c = document('');
        await mount(tester, c);
        ime.holdUpdates = true;
        await ime.edit(
          text: 'Title',
          composing: const TextRange(start: 1, end: 6),
        );
        expect(c.composing, const TextRange(start: 1, end: 6));
        if (hardware) {
          final revision = c.revision;
          for (final key in [
            LogicalKeyboardKey.enter,
            LogicalKeyboardKey.backspace,
            LogicalKeyboardKey.delete,
            LogicalKeyboardKey.arrowLeft,
            LogicalKeyboardKey.arrowRight,
            LogicalKeyboardKey.arrowUp,
            LogicalKeyboardKey.arrowDown,
          ]) {
            expect(
              await tester.sendKeyEvent(
                key,
                character:
                    defaultTargetPlatform == TargetPlatform.android &&
                        (key == LogicalKeyboardKey.enter ||
                            key == LogicalKeyboardKey.numpadEnter)
                    ? '\n'
                    : null,
              ),
              isFalse,
              reason: 'Marked-text keys must reach the native IME',
            );
            expect(c.revision, revision);
            expect(c.composing, const TextRange(start: 1, end: 6));
          }
          await ime.message('TextInputClient.performSelectors', [
            'insertNewline:',
            'deleteBackward:',
            'moveLeft:',
          ]);
          expect(c.revision, revision);
          expect(ime.pending, isEmpty);
        } else {
          await ime.returnAction();
        }
        // iOS subsequently acknowledges unmarkText using its own prior state.
        await ime.edit(selectionOnly: true);
        await tester.pump();
        expect(c.state.doc.childCount, 1);
        expect(c.state.doc.blocks.first.textContent, 'Title');
        expect(c.composing, TextRange.empty);
        if (hardware) {
          expect(await tester.sendKeyEvent(LogicalKeyboardKey.enter), isFalse);
        }
        await ime.edit(text: '\n');
        await ime.returnAction();
        await tester.pump();
        expect(c.state.doc.childCount, 2);
        expect(c.state.doc.blocks.first.textContent, 'Title');
        c.exec('undo');
        c.exec('undo');
        expect(c.state.doc.blocks.first.textContent, '');
      },
      variant: const TargetPlatformVariant({TargetPlatform.iOS}),
    );
  }

  testWidgets(
    'IME character insertions keep identical marks in one text node',
    (tester) async {
      final ime = FakeIme(tester), c = document('');
      await mount(tester, c);
      for (final word in ['Heading bold mark', ' **']) {
        for (final char in word.split('')) {
          final start = ime.value.selection.extentOffset;
          await ime.edit(
            text: char,
            composing: TextRange(start: start, end: start + 1),
          );
          await ime.edit(selectionOnly: true);
          expect(c.state.doc.blocks.first.childCount, 1);
        }
      }
      expect(c.state.doc.blocks.first.textContent, 'Heading bold mark **');
    },
    variant: const TargetPlatformVariant({TargetPlatform.iOS}),
  );

  for (final commit in ['composition', 'punctuation']) {
    testWidgets(
      'Pinyin rules through $commit commits keep queued native edits and plain suffixes',
      (tester) async {
        final ime = FakeIme(tester), c = document(' tail');
        await mount(tester, c);
        ime.holdUpdates = true;
        await ime.edit(text: 'a **');
        Future<void> word(String text, String delimiter) async {
          final start = ime.value.selection.extentOffset;
          for (final letter in text.split('')) {
            final end = ime.value.selection.extentOffset + letter.length;
            await ime.edit(
              text: letter,
              composing: TextRange(start: start, end: end),
            );
            final revision = c.revision;
            await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
            await tester.sendKeyEvent(LogicalKeyboardKey.enter);
            expect(c.revision, revision);
            expect(c.state.doc.childCount, 1);
          }
          if (commit == 'composition') {
            await ime.edit(
              text: delimiter,
              composing: TextRange(
                start: start,
                end: ime.value.selection.extentOffset + delimiter.length,
              ),
            );
            await ime.edit(selectionOnly: true);
          } else {
            for (final character in delimiter.split('')) {
              await ime.edit(text: character);
            }
          }
          expect(c.lastTransaction!.metadata['inputRule'], isTrue);
          expect(c.composing, TextRange.empty);
        }

        await word('bold', '**');
        await ime.edit(text: ' b ==');
        await word('mark', '==');
        await ime.edit(text: ' c');
        await tester.pump();
        expect(c.state.doc.blocks.first.toJson(), {
          'type': 'paragraph',
          'content': [
            {'type': 'text', 'text': 'a '},
            {
              'type': 'text',
              'text': 'bold',
              'marks': [
                {'type': 'bold'},
              ],
            },
            {'type': 'text', 'text': ' b '},
            {
              'type': 'text',
              'text': 'mark',
              'marks': [
                {
                  'type': 'highlight',
                  'attrs': {'color': null},
                },
              ],
            },
            {'type': 'text', 'text': ' c tail'},
          ],
        });
        expect(c.state.selection.head, 16);
        expect(await tester.sendKeyEvent(LogicalKeyboardKey.enter), isFalse);
        await ime.edit(text: '\n');
        expect(c.state.doc.childCount, 2);
        expect(c.state.doc.blocks[1].textContent, ' tail');
      },
      variant: const TargetPlatformVariant({TargetPlatform.iOS}),
    );
  }

  testWidgets(
    'the first touch immediately positions the caret and opens an input client',
    (tester) async {
      final ime = FakeIme(tester), c = document('hello world');
      final key = await mount(tester, c, autofocus: false);
      expect(ime.client, isNull);
      final origin = tester.getTopLeft(find.byType(ft.TiptapEditor));
      await tester.tapAt(
        origin + key.currentState!.geometry!.caretRect(5).center,
      );
      await tester.pump();
      expect(c.state.selection.head, 5);
      expect(ime.client, isNotNull);
      expect(ime.visible, isTrue);
      await ime.edit(text: '中');
      expect(c.state.doc.blocks.first.textContent, 'hell中o world');
      // A second tap still selects a word without delaying the first tap.
      await tester.tapAt(
        origin + key.currentState!.geometry!.caretRect(5).center,
      );
      await tester.pump();
      expect(c.state.selection.empty, isFalse);
    },
    variant: const TargetPlatformVariant({TargetPlatform.iOS}),
  );

  testWidgets(
    'a tap that ends Pinyin marked text commits it without syllable separators',
    (tester) async {
      final ime = FakeIme(tester), c = document('');
      final key = await mount(tester, c);
      await ime.edit(
        text: 'ni\u2006hao\u2006ma',
        composing: const TextRange(start: 1, end: 10),
      );
      expect(c.composing, const TextRange(start: 1, end: 10));
      await tester.tapAt(
        tester.getTopLeft(find.byType(ft.TiptapEditor)) +
            key.currentState!.geometry!.caretRect(10).center,
      );
      await tester.pump();
      expect(c.state.doc.blocks.first.textContent, 'nihaoma');
      expect(c.state.selection.head, 8);
      expect(c.composing, TextRange.empty);
      expect(ime.value.text, '\u200bnihaoma');
      expect(ime.value.composing, TextRange.empty);
    },
    variant: const TargetPlatformVariant({TargetPlatform.iOS}),
  );

  testWidgets('a tap past Pinyin marked text lands on the tapped character', (
    tester,
  ) async {
    final ime = FakeIme(tester), c = document('xyz');
    // The host may end the composition itself when told about the tap.
    late final GlobalKey<ft.TiptapEditorState> key;
    key = await mount(
      tester,
      c,
      onEditingTap: () => key.currentState!.finishComposition(),
    );
    await ime.edit(
      text: 'ni\u2006hao\u2006ma',
      composing: const TextRange(start: 1, end: 10),
    );
    expect(c.state.doc.blocks.first.textContent, 'ni\u2006hao\u2006maxyz');
    await tester.tapAt(
      tester.getTopLeft(find.byType(ft.TiptapEditor)) +
          key.currentState!.geometry!.caretRect(12).center +
          const Offset(5, 0),
    );
    await tester.pump();
    expect(c.state.doc.blocks.first.textContent, 'nihaomaxyz');
    expect(c.state.selection.head, 10);
  }, variant: const TargetPlatformVariant({TargetPlatform.iOS}));

  testWidgets(
    'range handles hang their knobs above the start and below the end',
    (tester) async {
      final c = document('hello world');
      final key = await mount(tester, c);
      final origin = tester.getTopLeft(find.byType(ft.TiptapEditor));
      await tester.tapAt(
        origin + key.currentState!.geometry!.caretRect(2).center,
      );
      await tester.pump();
      c.setSelection(const ft.TextSelection(1, 5));
      await tester.pump();
      await tester.pump();
      final start = find.byKey(const ValueKey('tiptap-handle-start'));
      final end = find.byKey(const ValueKey('tiptap-handle-end'));
      expect(start, findsOneWidget);
      expect(end, findsOneWidget);
      final geometry = key.currentState!.geometry!;
      expect(
        tester.getTopLeft(start) + const Offset(22, 22),
        origin + geometry.caretRect(1).topCenter - const Offset(0, 6),
      );
      expect(
        tester.getTopLeft(end) + const Offset(22, 22),
        origin + geometry.caretRect(5).bottomCenter + const Offset(0, 6),
      );
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.iOS,
      TargetPlatform.android,
    }),
  );

  testWidgets(
    'caret ring sits under the caret and hides on typing or after 2 s',
    (tester) async {
      final ime = FakeIme(tester), c = document('hello');
      final key = await mount(tester, c);
      final origin = tester.getTopLeft(find.byType(ft.TiptapEditor));
      final handle = find.byKey(const ValueKey('tiptap-handle-caret'));
      double opacity() => tester
          .widget<AnimatedOpacity>(
            find.ancestor(of: handle, matching: find.byType(AnimatedOpacity)),
          )
          .opacity;
      Future<void> tap(int position) async {
        await tester.tapAt(
          origin + key.currentState!.geometry!.caretRect(position).center,
        );
        await tester.pump();
        await tester.pump();
      }

      await tap(2);
      expect(opacity(), 1);
      // Let the caret finish gliding to the tap.
      await tester.pump(const Duration(milliseconds: 200));
      final caret = key.currentState!.debugCaret.rect!;
      final ring = tester.getTopLeft(handle) + const Offset(22, 8);
      expect(ring.dx, moreOrLessEquals(origin.dx + caret.center.dx));
      expect(ring.dy, moreOrLessEquals(origin.dy + caret.bottom + 8));

      await ime.edit(text: '中');
      await tester.pump();
      expect(opacity(), 0);

      await tester.pump(const Duration(milliseconds: 500));
      await tap(6);
      expect(opacity(), 1);
      await tester.pump(const Duration(milliseconds: 1900));
      expect(opacity(), 1);
      await tester.pump(const Duration(milliseconds: 200));
      expect(opacity(), 0);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.iOS,
      TargetPlatform.android,
    }),
  );

  testWidgets('a long press keeps its word until the finger leaves it', (
    tester,
  ) async {
    final c = document('hello world again');
    final key = await mount(tester, c);
    final origin = tester.getTopLeft(find.byType(ft.TiptapEditor));
    Offset at(int position) =>
        origin + key.currentState!.geometry!.caretRect(position).center;
    (int, int) range() => (c.state.selection.from, c.state.selection.to);
    final gesture = await tester.startGesture(at(9));
    await tester.pump(const Duration(milliseconds: 600));
    expect(range(), (7, 12));
    await gesture.moveTo(at(9) + const Offset(2, 1));
    await tester.pump();
    expect(range(), (7, 12));
    await gesture.moveTo(at(16));
    await tester.pump();
    expect(range(), (7, 16));
    await gesture.up();
    await tester.pump();
  }, variant: const TargetPlatformVariant({TargetPlatform.android}));

  testWidgets('range and caret handles win drags over the scroll view', (
    tester,
  ) async {
    final c = document(List.filled(80, 'hello world').join(' '));
    final key = await mount(tester, c);
    final origin = tester.getTopLeft(find.byType(ft.TiptapEditor));
    await tester.tapAt(
      origin + key.currentState!.geometry!.caretRect(3).center,
    );
    await tester.pump(const Duration(milliseconds: 200));
    c.setSelection(const ft.TextSelection(1, 5));
    await tester.pump();
    final end = find.byKey(const ValueKey('tiptap-handle-end'));
    final scroll = key.currentState!.geometry!.scrollOffset;
    // Mostly vertical, the direction Scrollable would otherwise claim.
    await tester.drag(end, const Offset(30, 60));
    await tester.pump();
    expect(key.currentState!.geometry!.scrollOffset, scroll);
    final selection = c.state.selection;
    expect(selection.from, 1);
    expect(selection.to, greaterThan(5));

    await tester.tapAt(
      origin + key.currentState!.geometry!.caretRect(3).center,
    );
    await tester.pump(const Duration(milliseconds: 500));
    final caret = find.byKey(const ValueKey('tiptap-handle-caret'));
    await tester.drag(caret, const Offset(80, 0));
    await tester.pump();
    expect(c.state.selection.empty, isTrue);
    expect(c.state.selection.from, greaterThan(3));
  }, variant: const TargetPlatformVariant({TargetPlatform.android}));

  testWidgets(
    'ZWJ emoji paragraph matches a plain Text with the same system font',
    (tester) async {
      const family = '👨‍👩‍👧‍👦';
      final ime = FakeIme(tester), c = document('');
      final key = await mount(tester, c);
      await ime.edit(text: family);
      await tester.pump();
      final base = const ft.TiptapEditorStyle().forBlock(
        c.state.doc.blocks.first,
      );
      expect(base.fontFamily, '.AppleSystemUIFont');
      expect(base.fontFamilyFallback, contains('Apple Color Emoji'));
      expect(c.state.doc.blocks.first.textContent, family);
      final rect = key.currentState!.geometry!
          .selectionRects(1, family.length + 1)
          .single;
      FocusManager.instance.primaryFocus!.unfocus();
      await tester.pump();
      await tester.pump();
      final editorBoundary = tester.renderObject<RenderRepaintBoundary>(
        find
            .descendant(
              of: find.byType(ft.TiptapEditor),
              matching: find.byType(RepaintBoundary),
            )
            .first,
      );
      final size = editorBoundary.size;
      Future<List<int>> pixels(RenderRepaintBoundary boundary) async {
        final image = await boundary.toImage();
        final bytes = await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        );
        image.dispose();
        return bytes!.buffer.asUint8List();
      }

      final editorPixels = await tester.runAsync(() => pixels(editorBoundary));
      key.currentState!.requestKeyboard();
      await tester.pump();
      expect(await tester.sendKeyEvent(LogicalKeyboardKey.backspace), isFalse);
      await ime.edit(from: 1, to: ime.value.selection.extentOffset);
      expect(c.state.doc.blocks.first.textContent, '');
      final textKey = GlobalKey();
      await tester.pumpWidget(
        CupertinoApp(
          home: Center(
            child: RepaintBoundary(
              key: textKey,
              child: SizedBox.fromSize(
                size: size,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: Text(family, style: base.copyWith(inherit: false)),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final reference = tester.renderObject<RenderParagraph>(
        find.byType(RichText).last,
      );
      final referenceBox = reference
          .getBoxesForSelection(
            const TextSelection(baseOffset: 0, extentOffset: family.length),
            boxHeightStyle: ui.BoxHeightStyle.strut,
          )
          .single;
      expect(rect.width, referenceBox.right - referenceBox.left);
      expect(rect.height, referenceBox.bottom - referenceBox.top);
      final referencePixels = await tester.runAsync(
        () => pixels(
          tester.renderObject<RenderRepaintBoundary>(find.byKey(textKey)),
        ),
      );
      expect(editorPixels, referencePixels);
    },
    variant: const TargetPlatformVariant({TargetPlatform.iOS}),
  );
}
