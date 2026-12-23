import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_tiptap/flutter_tiptap.dart';
import 'package:moodiary_lint/testing.dart';

import '../support/nodes.dart';

void main() {
  final schema = Schema.standard();
  const commands = EditorCommands();
  final p = TestNodes(schema).p;
  final doc = TestNodes(schema).doc;
  EditorState exec(
    EditorState s,
    String name, [
    Map<String, dynamic> args = const {},
  ]) => s.apply(commands.execute(s, name, args));

  test(
    'toolbar equality compares formatting sets without depending on order',
    () {
      const first = ToolbarState(
        {'bold', 'italic'},
        'paragraph',
        null,
        true,
        false,
        SelectionKind.text,
        activeNodes: {'bulletList', 'listItem'},
        cellPosition: 7,
      );
      const reordered = ToolbarState(
        {'italic', 'bold'},
        'paragraph',
        null,
        true,
        false,
        SelectionKind.text,
        activeNodes: {'listItem', 'bulletList'},
        cellPosition: 7,
      );
      const otherCell = ToolbarState(
        {'bold', 'italic'},
        'paragraph',
        null,
        true,
        false,
        SelectionKind.text,
        activeNodes: {'bulletList', 'listItem'},
        cellPosition: 12,
      );
      const checkedTask = ToolbarState(
        {'bold', 'italic'},
        'paragraph',
        null,
        true,
        false,
        SelectionKind.text,
        activeNodes: {'bulletList', 'listItem'},
        cellPosition: 7,
        taskChecked: true,
      );
      expect(first, reordered);
      expect(first.hashCode, reordered.hashCode);
      expect(first, isNot(otherCell));
      expect(first, isNot(checkedTask));
    },
  );

  test('persistent tree randomized replacements retain summaries, order and old roots', () {
    final random = Random(42);
    var list = List.generate(
      1000,
      (i) => i % 13 == 0
          ? schema.node('heading', content: [schema.node('text', text: '$i')])
          : p('$i'),
    );
    var tree = BlockTree(list);
    for (var round = 0; round < 1500; round++) {
      final old = tree, oldList = List<Node>.of(list);
      final from = random.nextInt(list.length + 1);
      final to = min(list.length, from + random.nextInt(12));
      final added = List.generate(random.nextInt(12), (i) => p('$round:$i'));
      tree = tree.replace(from, to, added);
      list = [...list.take(from), ...added, ...list.skip(to)];
      expect(tree.toList(), list);
      expect(old.toList(), oldList);
      expect(
        tree.height,
        lessThanOrEqualTo(2 * (log(list.length + 1) / ln2).ceil() + 1),
      );
      expect(
        tree.summary.textLength,
        list.fold<int>(0, (s, n) => s + n.textLength),
      );
      expect(
        tree.summary.headingCount,
        list.where((n) => n.type == 'heading').length,
      );
      var position = 0;
      for (var i = 0; i < tree.length; i++) {
        expect(tree.positionAt(i), position);
        expect(tree.indexAt(position), i);
        expect(tree.indexAt(position + list[i].nodeSize - 1), i);
        position += list[i].nodeSize;
      }
      expect(tree.positionAt(tree.length), position);
      expect(tree.indexAt(position), tree.length);
    }
  });

  test('ProseMirror UTF-16 positions and resolved paths', () {
    final d = doc([p('a😀'), p('中')]);
    expect(d.nodeSize, 10);
    final r = d.resolve(3);
    expect(r.depth, 1);
    expect(r.start(), 1);
    expect(r.end(), 4);
    expect(r.before(), 0);
    expect(r.after(), 5);
    expect(r.parentOffset, 2);
    expect(r.textOffset, 2);
    expect(r.index(0), 0);
    expect(d.resolve(5).depth, 0);
    expect(d.resolve(6).blockIndex, 1);
    expect(() => d.resolve(9), throwsRangeError);
  });

  test('step maps obey associations, deletion flags and inverses', () {
    const map = StepMap(3, 2, 4);
    expect(map.map(3), 3);
    expect(map.map(5), 7);
    expect(map.map(4, -1), 3);
    expect(map.map(4, 1), 7);
    expect(map.mapResult(4).deleted, isTrue);
    expect(map.mapResult(3, -1).deleted, isFalse);
    expect(map.invert().map(map.map(9)), 9);
    expect(const StepMap(3, 0, 2).map(3, -1), 3);
    expect(const StepMap(3, 0, 2).map(3), 5);
  });

  test(
    'steps invert exactly including partial marks and absent attributes',
    () {
      final d = doc([p('abc'), p('def')]);
      final steps = <Step>[
        ReplaceStep(
          2,
          3,
          Slice(Fragment([schema.node('text', text: '中文')]), 0, 0),
        ),
        AddMarkStep(2, 8, schema.mark('highlight')),
        RemoveMarkStep(1, 4, schema.mark('bold')),
        const AttrStep(0, 'future', {
          'nested': [1, 2],
        }),
        const AttrStep(-1, 'future', true),
      ];
      for (final step in steps) {
        expect(
          step.invert(d).apply(step.apply(d).doc).doc.toJson(),
          d.toJson(),
        );
      }
      final marked = AddMarkStep(2, 3, schema.mark('bold')).apply(d).doc;
      final step = AddMarkStep(1, 4, schema.mark('bold'));
      expect(
        step.invert(marked).apply(step.apply(marked).doc).doc.toJson(),
        marked.toJson(),
      );
    },
  );

  final nodes = TestNodes(schema);
  EditorState insert(EditorState state, String text) =>
      exec(state, 'insertText', {'text': text});
  EditorState empty() => EditorState(doc: doc([p()]));
  Node marked(String mark, [String text = 'abcd']) =>
      schema.node('text', text: text, marks: [schema.mark(mark)]);

  for (final (raw, label) in [('***你好***', '你好'), ('___hello___', 'hello')]) {
    test(
      'typing $raw applies and exits both marks, Backspace restores syntax',
      () {
        var s = empty();
        for (final ch in raw.split('')) {
          s = insert(s, ch);
        }
        expect(s.doc.textContent, label);
        expect(s.doc.child(0).child(0).marks.map((m) => m.type), [
          'bold',
          'italic',
        ]);
        expect(s.storedMarks, isEmpty);
        expect(exec(s, 'deleteBackward').doc.textContent, raw);
      },
    );
  }

  for (final plain in [true, false]) {
    test(
      'paste inherits a continuous link only inside its range, plain=$plain',
      () {
        const href = 'https://example.com';
        final link = schema.mark('link', {'href': href});
        final d = doc([
          schema.node(
            'paragraph',
            content: [
              schema.node('text', text: 'abcd', marks: [link]),
            ],
          ),
        ]);
        for (final at in [1, 3, 5]) {
          final state = EditorState(doc: d, selection: TextSelection(at));
          final s = exec(state, 'pasteText', {'text': 'X', 'plain': plain});
          expect(s.doc.textContent, 'abcd'.replaceRange(at - 1, at - 1, 'X'));
          final range = linkAt(s.doc, 3)!;
          expect(
            (range.from, range.to, range.href),
            (at == 1 ? 2 : 1, at == 5 ? 5 : 6, href),
          );
          expect(
            s.doc.resolve(at).nodeAfter!.marks,
            at == 3 ? [link] : isEmpty,
          );
        }
        final toggled = exec(
          EditorState(doc: d, selection: const TextSelection(3)),
          'toggleMark',
          {'type': 'bold'},
        );
        const url = 'https://other.example.org';
        final pasted = exec(toggled, 'pasteText', {
          'text': url,
          'plain': plain,
        });
        expect(linkAt(pasted.doc, 3)!.to, 5 + url.length);
        expect(
          pasted.doc.child(0).child(1).marks,
          containsAll([link, schema.mark('bold')]),
        );
      },
    );
  }

  for (final at in [1, 5]) {
    for (final inside in [false, true]) {
      test('insert link and paste at code boundary $at inside=$inside', () {
        final state = EditorState(
          doc: doc([
            schema.node('paragraph', content: [marked('code')]),
          ]),
          selection: TextSelection(at),
          storedMarks: [if (inside) schema.mark('code')],
        );
        const href = 'https://example.com';
        final linked = exec(state, 'setLink', {'href': href, 'text': 'site'});
        if (inside) {
          expect(linked.doc, same(state.doc));
          expect(linked.selection, state.selection);
        } else {
          expect(linked.doc.textContent, at == 1 ? 'siteabcd' : 'abcdsite');
          expect(linkAt(linked.doc, at)!.href, href);
          expect(linked.doc.resolve(at).nodeAfter!.marks.single.type, 'link');
        }
        for (final text in ['plain', href]) {
          final pasted = exec(state, 'pasteText', {
            'text': text,
            'plain': text == 'plain',
          });
          expect(pasted.doc.textContent, at == 1 ? '${text}abcd' : 'abcd$text');
          final marks = pasted.doc
              .resolve(at)
              .nodeAfter!
              .marks
              .map((m) => m.type);
          expect(
            marks,
            inside
                ? ['code']
                : text == href
                ? ['link']
                : isEmpty,
          );
        }
      });
    }
  }

  test(
    'link and paste respect explicit step out of bold and code boundaries',
    () {
      final boldOut = EditorState(
        doc: doc([
          schema.node('paragraph', content: [marked('bold')]),
        ]),
        selection: const TextSelection(5),
        storedMarks: const [],
      );
      for (final cmd in ['setLink', 'pasteText']) {
        for (final text in ['site', 'https://example.com']) {
          final s = exec(boldOut, cmd, {
            'href': 'https://example.com',
            'text': text,
          });
          expect(
            s.doc.child(0).content.last.marks.map((m) => m.type),
            cmd == 'setLink' || text != 'site' ? ['link'] : isEmpty,
          );
        }
      }

      const href = 'https://example.com';
      final adjacent = doc([
        schema.node(
          'paragraph',
          content: [
            schema.node(
              'text',
              text: 'hello',
              marks: [
                schema.mark('link', {'href': href}),
              ],
            ),
            marked('code', 'world'),
          ],
        ),
      ]);
      final insideEdge = EditorState(
        doc: adjacent,
        selection: const TextSelection(6),
        storedMarks: [schema.mark('code')],
      );
      final codeRange = EditorState(
        doc: adjacent,
        selection: const TextSelection(6, 11),
      );
      for (final (cmd, args) in [
        ('unsetLink', const <String, dynamic>{}),
        ('toggleLink', {'href': href}),
        ('setLink', {'href': 'https://other.org'}),
        ('setLink', {'href': 'https://other.org', 'text': 'hi'}),
      ]) {
        final atInside = commands.execute(insideEdge, cmd, args);
        expect(atInside.docChanged, isFalse);
        expect(atInside.selectionSet, isFalse);
        expect(commands.execute(codeRange, cmd, args).docChanged, isFalse);
      }
      final outsideEdge = EditorState(
        doc: adjacent,
        selection: const TextSelection(6),
        storedMarks: const [],
      );
      final unlinked = exec(outsideEdge, 'unsetLink');
      expect(linkAt(unlinked.doc, 3), isNull);
      expect(unlinked.doc.child(0).content.last.marks.single.type, 'code');
    },
  );

  test('wrap, Backspace and earlier edits remain distinct history events', () {
    for (final prior in [false, true]) {
      for (final time in [100, 2000]) {
        var s = prior
            ? insert(empty(), 'abcd')
            : EditorState(doc: doc([p('abcd')]));
        s = s.apply(s.tr.setSelection(const TextSelection(2, 4)));
        final wrap = s.apply(
          commands.execute(s, 'insertText', {'text': '`'}),
          time: 0,
        );
        final reverted = wrap.apply(
          commands.execute(wrap, 'deleteBackward'),
          time: time,
        );
        expect(reverted.doc, same(s.doc));
        var current = reverted;
        for (final expected in [wrap, s, if (prior) empty()]) {
          expect(current.history.canUndo, isTrue);
          final undone = exec(current, 'undo');
          expect(undone.doc.toJson(), isNot(current.doc.toJson()));
          expect(undone.doc.toJson(), expected.doc.toJson());
          current = undone;
        }
        expect(current.history.canUndo, isFalse);
        final grouped = commands.execute(wrap, 'deleteBackward')
          ..setMeta('closeHistory', false);
        expect(wrap.apply(grouped, time: 100).history.canUndo, prior);
      }
    }
  });

  for (final (prefix, suffix) in [
    ('array[', 'index](example.com)'),
    ('foo*', '*bar**'),
    ('foo *', '*bar**'),
    ('foo ~', '~bar~~'),
    ('foo =', '=bar=='),
    ('foo `', 'bar`'),
  ]) {
    test('Markdown leaves the code delimiter intact in $prefix$suffix', () {
      final code = schema.node(
        'text',
        text: prefix,
        marks: [schema.mark('code')],
      );
      final state = EditorState(
        doc: doc([
          schema.node('paragraph', content: [code]),
        ]),
        selection: TextSelection(prefix.length + 1),
        storedMarks: const [],
      );
      final result = insert(state, suffix);
      expect(result.doc.textContent, prefix + suffix);
      expect(result.doc.child(0).child(0).text, prefix);
      expect(result.doc.child(0).child(0).marks, code.marks);
      expect(result.storedMarks, isEmpty);
      expect(result.canUndoInputRule, isFalse);
    });
  }

  for (final (label, url, expectedHref) in [
    ('OpenAI', 'https://openai.com', 'https://openai.com'),
    (
      'Rust',
      'https://en.wikipedia.org/wiki/Rust_(programming_language)',
      'https://en.wikipedia.org/wiki/Rust_(programming_language)',
    ),
    ('site', 'example.com', 'https://example.com'),
    ('email', 'mailto:hello@example.com', 'mailto:hello@example.com'),
    ('Contact', 'hello@example.com', 'mailto:hello@example.com'),
    ('example.org ', 'https://example.com', 'https://example.com'),
  ]) {
    test('Markdown link $label keeps the exact range and restores syntax', () {
      final raw = '[$label]($url)';
      var s = empty();
      for (final ch in raw.split('')) {
        s = insert(s, ch);
      }
      final link = linkAt(s.doc, 1)!;
      expect(
        (link.from, link.to, link.href),
        (1, label.length + 1, expectedHref),
      );
      expect(s.storedMarks, isEmpty);
      expect(exec(s, 'deleteBackward').doc.textContent, raw);
    });
  }

  test('Markdown link retains bold label, converts pasted autolinked URLs and guards linked labels', () {
    final bold = insert(empty(), '[**Bold**');
    final s = exec(bold, 'insertText', {
      'text': '](https://example.com)',
      'committed': false,
      'composition': 1,
    });
    final linked = exec(s, 'commitComposition', {'composition': 1});
    expect(linked.doc.textContent, 'Bold');
    expect(linked.doc.child(0).child(0).marks.map((m) => m.type), [
      'link',
      'bold',
    ]);
    expect(linked.storedMarks, [schema.mark('bold')]);
    expect(exec(linked, 'deleteBackward').doc.toJson(), s.doc.toJson());

    var pasted = insert(empty(), '[Moodiary](');
    pasted = exec(pasted, 'pasteText', {'text': 'https://moodiary.app/docs'});
    expect(linkAt(pasted.doc, 13)!.href, 'https://moodiary.app/docs');
    final converted = insert(pasted, ')');
    expect(converted.doc.textContent, 'Moodiary');
    final range = linkAt(converted.doc, 1)!;
    expect(
      (range.from, range.to, range.href),
      (1, 9, 'https://moodiary.app/docs'),
    );
    final reverted = exec(converted, 'deleteBackward');
    expect(reverted.doc.textContent, '[Moodiary](https://moodiary.app/docs)');
    expect(linkAt(reverted.doc, 13)!.href, 'https://moodiary.app/docs');

    final existing = schema.node(
      'text',
      text: '[Moodiary](',
      marks: [
        schema.mark('link', {'href': 'https://existing.example.com'}),
      ],
    );
    final guarded = EditorState(
      doc: doc([
        schema.node('paragraph', content: [existing]),
      ]),
      selection: TextSelection(existing.nodeSize + 1),
    );
    final untouched = insert(guarded, 'https://moodiary.app)');
    expect(untouched.doc.textContent, '[Moodiary](https://moodiary.app)');
    expect(untouched.canUndoInputRule, isFalse);
  });

  test(
    'Markdown ignores images, partial links, prose, atoms and unsafe schemes',
    () {
      const image = '[alt](https://example.com/a.png)';
      for (final raw in [
        '!$image',
        '![${'x' * (500 - image.length + 3)}](https://example.com/a.png)',
        '[note](todo)',
        '[x](https:///)',
        '[x](https://?)',
        '[x](http://#a)',
        '[x](HTTPS://user@example.com)',
        '[2026](日记)',
        '[ ](https://example.com)',
        '[x](javascript:alert(1))',
        '[a\ufffcb](https://example.com)',
        '[x](foo.example.com,)',
      ]) {
        final s = insert(empty(), raw);
        expect(s.doc.textContent, raw);
        expect(s.canUndoInputRule, isFalse);
      }
    },
  );

  test(
    'backtick wraps a backward selection and restores direction and marks',
    () {
      final initial = EditorState(
        doc: doc([p('abcd')]),
        selection: const TextSelection(4, 2),
        storedMarks: [schema.mark('italic')],
      );
      final s = insert(initial, '`');
      expect(s.doc.child(0).child(1).text, 'bc');
      expect(s.doc.child(0).child(1).marks.single.type, 'code');
      expect(s.selection, const TextSelection(4));
      expect(s.storedMarks, isEmpty);
      final restored = exec(s, 'deleteBackward');
      expect(restored.selection, initial.selection);
      expect(restored.storedMarks, initial.storedMarks);
      expect(restored.doc.toJson(), initial.doc.toJson());
      for (final content in [
        [marked('code')],
        [marked('bold', 'a'), schema.node('hardBreak'), marked('italic', 'bc')],
      ]) {
        final selected = EditorState(
          doc: doc([schema.node('paragraph', content: content)]),
          selection: const TextSelection(1, 5),
        );
        expect(insert(selected, '`').doc.textContent, '`');
      }
    },
  );

  for (final marker in ['[ ] ', '[x] ', '[X] ']) {
    test('task marker $marker works in one commit and after a bullet rule', () {
      for (final prefix in ['- ', '+ ', '* ']) {
        final direct = insert(empty(), '$prefix$marker');
        final bullet = insert(empty(), prefix);
        final converted = insert(bullet, marker);
        expect(converted.doc.toJson(), direct.doc.toJson());
        expect(converted.doc.child(0).type, 'taskList');
        expect(converted.toolbar.taskChecked, marker != '[ ] ');
        expect(
          exec(direct, 'deleteBackward').doc.textContent,
          '$prefix$marker',
        );
        expect(
          exec(converted, 'deleteBackward').doc.child(0).type,
          'bulletList',
        );
      }
    });

    for (final nested in [false, true]) {
      test(
        'middle bullet $marker preserves descendants and exact history, nested=$nested',
        () {
          final children = [
            p('second'),
            nodes.list([nodes.textItem('child')]),
          ];
          final list = nodes.list([
            nodes.textItem('a'),
            nodes.item([p(), ...children]),
            nodes.textItem('z'),
          ]);
          final root = nested
              ? nodes.list([
                  nodes.item([p('outer'), list]),
                ])
              : list;
          final d = doc([p('before'), root, p('after')]);
          final start =
              d.child(0).nodeSize +
              (nested ? 2 + p('outer').nodeSize : 0) +
              3 +
              list.child(0).nodeSize;
          final initial = EditorState(doc: d, selection: TextSelection(start));
          final converted = insert(initial, marker);
          final parent = nested
              ? converted.doc.child(1).child(0)
              : converted.doc;
          expect(parent.content.skip(1).take(3).map((n) => n.type), [
            'bulletList',
            'taskList',
            'bulletList',
          ]);
          final item = parent.child(2).child(0);
          expect(item.type, 'taskItem');
          expect(item.attrs['checked'], marker != '[ ] ');
          expect(
            item.content.skip(1).map((n) => n.toJson()),
            children.map((n) => n.toJson()),
          );
          final pos = converted.doc.resolve(converted.selection.head);
          expect(pos.node(pos.depth - 1).type, 'taskItem');
          expect(pos.parentOffset, 0);
          final end = nested ? 2 : 4;
          for (final cmd in ['deleteBackward', 'undo']) {
            final tr = commands.execute(converted, cmd);
            final r = tr.replacedBlocks!;
            expect((r.from, r.oldTo, r.newTo), (1, end, 2));
            final restored = converted.apply(tr);
            if (cmd == 'undo') {
              expect(restored.doc.toJson(), d.toJson());
              final redo = commands.execute(restored, 'redo');
              final range = redo.replacedBlocks!;
              expect((range.from, range.oldTo, range.newTo), (1, 2, end));
              expect(redo.doc.toJson(), converted.doc.toJson());
            } else {
              final raw = exec(initial, 'insertText', {
                'text': marker,
                'committed': false,
              });
              expect(restored.doc.toJson(), raw.doc.toJson());
              expect(restored.selection, raw.selection);
            }
          }
        },
      );
    }
  }

  test(
    'task conversion preserves the other items at either edge and inside cells',
    () {
      for (final first in [true, false]) {
        final list = nodes.list([
          if (!first) nodes.textItem('a'),
          nodes.item([p()]),
          if (first) nodes.textItem('z'),
        ]);
        final table = nodes.table([
          schema.node(
            'tableRow',
            content: [
              nodes.cell([list]),
            ],
          ),
        ]);
        final initial = EditorState(
          doc: doc([table]),
          selection: TextSelection(6 + (first ? 0 : list.child(0).nodeSize)),
        );
        final s = insert(initial, '[ ] ');
        final cell = s.doc.child(0).child(0).child(0);
        expect(cell.childCount, 2);
        expect(cell.child(first ? 0 : 1).type, 'taskList');
        expect(cell.child(first ? 1 : 0).textContent, first ? 'z' : 'a');
        expect(s.toolbar.taskChecked, isFalse);
        expect(exec(s, 'undo').doc.toJson(), initial.doc.toJson());
      }
    },
  );

  for (final count in [2, 3]) {
    test(
      'joining $count blocks into one task list maps both history directions',
      () {
        final task = insert(empty(), '[ ] ').doc.child(0);
        final initial = EditorState(
          doc: doc([task, p(), if (count == 3) task]),
          selection: TextSelection(task.nodeSize + 1),
        );
        void bounds(Transaction tr, int oldTo, int newTo) {
          final r = tr.replacedBlocks!;
          expect((r.from, r.oldTo, r.newTo), (0, oldTo, newTo));
        }

        final join = commands.execute(initial, 'insertText', {'text': '[x] '});
        bounds(join, count, 1);
        final s = initial.apply(join);
        expect(s.doc.blocks.single.childCount, count);
        final back = commands.execute(s, 'deleteBackward');
        bounds(back, 1, count);
        expect(back.doc.child(1).textContent, '[x] ');
        final undo = commands.execute(s, 'undo');
        bounds(undo, 1, count);
        expect(undo.doc.toJson(), initial.doc.toJson());
        final redo = commands.execute(s.apply(undo), 'redo');
        bounds(redo, count, 1);
        expect(redo.doc.toJson(), s.doc.toJson());
      },
    );
  }

  for (final mark in [
    'bold',
    'code',
    'italic',
    'strike',
    'underline',
    'highlight',
    'link',
  ]) {
    test(
      'Enter at end exits $mark, midpoint inherits inclusive marks, soft break retains them',
      () {
        final block = schema.node('paragraph', content: [marked(mark)]);
        for (final list in [false, true]) {
          final d = doc([
            list
                ? nodes.list([
                    nodes.item([block]),
                  ])
                : block,
          ]);
          EditorState at(int offset) => EditorState(
            doc: d,
            selection: TextSelection((list ? 3 : 1) + offset),
          );
          final command = list ? 'splitListItem' : 'splitBlock';
          final end = exec(at(4), command);
          expect(end.toolbar.activeMarks, isEmpty);
          expect(
            insert(end, 'x').doc.resolve(end.selection.head).nodeAfter!.marks,
            isEmpty,
          );
          final mid = exec(at(2), command);
          expect(mid.storedMarks, isNull);
          expect(
            mid.toolbar.activeMarks,
            mark == 'link' ? isEmpty : contains(mark),
          );
          expect(
            exec(at(2), 'hardBreak').toolbar.activeMarks,
            mark == 'link' ? isEmpty : contains(mark),
          );
        }
      },
    );
  }

  test('Backspace demotes empty headings in place before joining or exiting a container', () {
    for (var level = 1; level <= 6; level++) {
      final heading = schema.node('heading', attrs: {'level': level});
      Node table(bool header) => nodes.table([
        schema.node(
          'tableRow',
          content: [
            nodes.cell([heading], header: header),
          ],
        ),
      ]);
      for (final (d, head) in [
        (doc([heading]), 1),
        (doc([p('a'), heading]), 4),
        (
          doc([
            schema.node('blockquote', content: [heading]),
          ]),
          2,
        ),
        (
          doc([
            nodes.list([
              nodes.item([p('a'), heading]),
            ]),
          ]),
          6,
        ),
        (doc([table(false)]), 4),
        (doc([table(true)]), 4),
      ]) {
        final before = EditorState(doc: d, selection: TextSelection(head));
        expect(before.doc.resolve(head).parent.type, 'heading');
        final after = exec(before, 'deleteBackward');
        expect(after.doc.resolve(head).parent.type, 'paragraph');
        expect(after.selection, before.selection);
        expect(after.doc.content.size, before.doc.content.size);
      }
    }
    final ruled = insert(empty(), '## ');
    expect(exec(ruled, 'deleteBackward').doc.textContent, '## ');
  });

  test('a fence alone on its line becomes a code block on Enter', () {
    for (final (fence, language) in [
      ('```', null),
      ('```dart', 'dart'),
      ('···', null),
    ]) {
      final d = doc([p(fence)]);
      final state = EditorState(
        doc: d,
        selection: TextSelection(1 + fence.length),
      );
      final next = commands.execute(state, 'splitBlock').doc;
      expect(next.blocks.single.type, 'codeBlock');
      expect(next.blocks.single.attrs['language'], language);
      expect(next.blocks.single.textContent, '');
    }
    final mid = EditorState(
      doc: doc([p('```x')]),
      selection: const TextSelection(3),
    );
    expect(commands.execute(mid, 'splitBlock').doc.blocks.length, 2);
  });

  test(
    'transactions expose exact edited block ranges and share untouched nodes',
    () {
      final d = doc([p('a'), p('b'), p('c')]);
      final state = EditorState(doc: d, selection: const TextSelection(5));
      final tr = commands.execute(state, 'insertText', {'text': 'x'});
      expect(
        [
          tr.replacedBlocks!.from,
          tr.replacedBlocks!.oldTo,
          tr.replacedBlocks!.newTo,
        ],
        [1, 2, 2],
      );
      expect(tr.doc.blocks[0], same(d.blocks[0]));
      expect(tr.doc.blocks[2], same(d.blocks[2]));
      expect(d.blocks[1].textContent, 'b');
      final split = commands.execute(state, 'splitBlock');
      expect(
        [
          split.replacedBlocks!.from,
          split.replacedBlocks!.oldTo,
          split.replacedBlocks!.newTo,
        ],
        [1, 2, 3],
      );
      expect(
        () => EditorState(doc: doc([p('other')])).apply(tr),
        throwsStateError,
      );
    },
  );

  test(
    'history delay, adjacency, depth, selection and composition grouping',
    () {
      var s = EditorState(
        doc: doc([p('abc')]),
        selection: const TextSelection(2),
        history: History(depth: 2),
      );
      s = s.apply(commands.execute(s, 'insertText', {'text': 'x'}), time: 0);
      s = s.apply(commands.execute(s, 'insertText', {'text': 'y'}), time: 499);
      s = exec(s, 'undo');
      expect(s.doc.blocks[0].textContent, 'abc');
      expect(s.selection, const TextSelection(2));
      s = exec(s, 'redo');
      expect(s.doc.blocks[0].textContent, 'axybc');
      s = s.apply(commands.execute(s, 'insertText', {'text': 'z'}), time: 1500);
      s = s.apply(commands.execute(s, 'insertText', {'text': '!'}), time: 2500);
      s = exec(exec(s, 'undo'), 'undo');
      expect(s.history.canUndo, isFalse);
      var composing = EditorState(doc: doc([p('')]));
      composing = composing.apply(
        commands.execute(composing, 'insertText', {
          'text': '#',
          'committed': false,
          'composition': 1,
        }),
        time: 0,
      );
      composing = composing.apply(
        commands.execute(composing, 'insertText', {
          'text': ' ',
          'committed': false,
          'composition': 1,
        }),
        time: 10000,
      );
      expect(composing.doc.blocks[0].type, 'paragraph');
      expect(exec(composing, 'undo').doc.blocks[0].textContent, '');
    },
  );

  test('leading heading Backspace is unchanged and non-atom opaque blocks are selected', () {
    final heading = schema.node(
      'heading',
      attrs: {'level': 2},
      content: [schema.node('text', text: '标题')],
    );
    var state = EditorState(
      doc: doc([heading]),
      selection: const TextSelection(1),
    );
    state = exec(state, 'deleteBackward');
    expect(state.doc.blocks[0].type, 'heading');
    final opaque = schema.fromJson({
      'type': 'future',
      'attrs': {
        'data': [1, 2],
      },
    });
    state = EditorState(
      doc: doc([p('a'), opaque, p('b')]),
      selection: const TextSelection(5),
    );
    state = exec(state, 'deleteBackward');
    expect(state.selection, isA<NodeSelection>());
    expect(state.doc.blocks[1], same(opaque));
    state = exec(state, 'deleteBackward');
    expect(state.doc.childCount, 2);
    expect(state.selection, const TextSelection(4));
  });

  test('unknown attrs and marks are deeply immutable and survive edits', () {
    final raw = {
      'type': 'doc',
      'attrs': {
        'v': 3,
        'future': [1],
      },
      'content': [
        {
          'type': 'paragraph',
          'attrs': {
            'future': {
              'x': [2],
            },
          },
          'content': [
            {
              'type': 'text',
              'text': 'abc',
              'attrs': {'future': true},
              'marks': [
                {
                  'type': 'comment',
                  'attrs': <String, dynamic>{},
                  'future': [3],
                },
                {
                  'type': 'highlight',
                  'attrs': {
                    'color': null,
                    'future': [4],
                  },
                },
              ],
            },
          ],
        },
      ],
    };
    final d = schema.fromJson(raw);
    expect(d.toJson(), raw);
    expect(() => (d.attrs['future'] as List).add(2), throwsUnsupportedError);
    final state = exec(
      EditorState(doc: d, selection: const TextSelection(2)),
      'insertText',
      {'text': '中'},
    );
    expect(state.doc.blocks[0].attrs, d.blocks[0].attrs);
    expect(
      state.doc.blocks[0].content.first.marks.map((m) => m.toJson()).toList(),
      (raw['content'] as List).first['content'].first['marks'],
    );
  });

  test('opaque corpus round trips structurally', () {
    final corpus = jsonDecode(
      File(
        '$repoRoot/packages/foundation/flutter_tiptap/test/fixtures/documents.json',
      ).readAsStringSync(),
    ) as List;
    for (final (index, fixture) in corpus.indexed) {
      final input = fixture['doc'] as Map<String, dynamic>;
      final d = schema.fromJson(input);
      Map<String, dynamic> canonical(Map<String, dynamic> node) {
        if (!schema.nodes.containsKey(node['type'])) return node;
        final attrs = {...?node['attrs'] as Map<String, dynamic>?};
        if (node['type'] == 'image') {
          final alt = attrs.remove('alt'), title = attrs.remove('title');
          attrs.remove('width');
          attrs.remove('height');
          attrs['name'] ??= alt is String && alt.isNotEmpty
              ? alt
              : title is String && title.isNotEmpty
              ? title
              : null;
          if (attrs.containsKey('widthPercent')) {
            attrs['widthPercent'] = clampWidthPercent(attrs['widthPercent']);
          }
        }
        if (node['type'] == 'video' || node['type'] == 'audio') {
          final filename = attrs.remove('filename');
          if (filename is String) attrs['src'] ??= filename;
        }
        if (node['type'] == 'diaryLink') attrs.remove('mentionSuggestionChar');
        return {
          ...node,
          if (schema.nodes[node['type']]!.attrs.isNotEmpty ||
              node['attrs'] != null)
            'attrs': {...schema.nodes[node['type']]!.attrs, ...attrs},
          if (node['content'] != null)
            'content': (node['content'] as List)
                .map((n) => canonical(n as Map<String, dynamic>))
                .toList(),
        };
      }

      expect(d.toJson(), canonical(input), reason: 'document $index');
      expect(schema.parse(d.toJsonString()).toJson(), d.toJson());
    }
  });

  test('async parse and incremental encoding round trip', () async {
    final d = doc([p('a'), p('b'), p('c')]);
    expect((await schema.parseAsync(d.toJsonString())).toJson(), d.toJson());
    final codec = DocumentCodec();
    codec.encode(d);
    final state = exec(
      EditorState(doc: d, selection: const TextSelection(5)),
      'insertText',
      {'text': 'x'},
    );
    expect(jsonDecode(codec.encode(state.doc)), state.doc.toJson());
    expect(codec.encode(state.doc), codec.encode(state.doc));
  });

  test('toolbar queries are local and stored marks take precedence', () {
    var s = EditorState(doc: doc([p('abc')]));
    s = exec(s, 'toggleMark', {'type': 'bold'});
    expect(s.toolbar.activeMarks, {'bold'});
    expect(s.toolbar.blockType, 'paragraph');
    expect(s.toolbar.selectionKind, SelectionKind.text);
    s = exec(s, 'insertText', {'text': '中'});
    expect(s.toolbar.canUndo, isTrue);
    s = exec(s, 'selectAll');
    expect(s.toolbar.selectionKind, SelectionKind.all);
  });
  test('selection toolbar coverage, mixed blocks and subtree ranges', () {
    final bold = schema.mark('bold');
    final d = doc([
      schema.node(
        'paragraph',
        attrs: {'level': 'future'},
        content: [
          schema.node('text', text: 'ab', marks: [bold]),
          schema.node('text', text: 'cd'),
        ],
      ),
      schema.node(
        'heading',
        attrs: {'level': 2},
        content: [
          schema.node('text', text: 'ef', marks: [bold]),
        ],
      ),
    ]);
    expect(
      EditorState(
        doc: d,
        selection: const TextSelection(1, 3),
      ).toolbar.activeMarks,
      {'bold'},
    );
    expect(
      EditorState(
        doc: d,
        selection: const TextSelection(1, 5),
      ).toolbar.activeMarks,
      isEmpty,
    );
    expect(
      EditorState(doc: d, selection: AllSelection(d)).toolbar.blockType,
      isNull,
    );
    expect(EditorState(doc: d).toolbar.headingLevel, isNull);
    expect(d.blocks.summaryBetween(1, 2).headingCount, 1);
    expect(d.blocks.summaryBetween(1, 1).blockCount, 0);
    expect(d.blocks.slice(1, 2).first, same(d.blocks[1]));
  });

  test('composition rules run on commit and undo invalidates only the edited block', () {
    var s = EditorState(
      doc: doc([p('before'), p(''), p('after')]),
      selection: const TextSelection(9),
    );
    s = s.apply(
      commands.execute(s, 'insertText', {
        'text': '## ',
        'committed': false,
        'composition': 7,
      }),
      time: 0,
    );
    expect(s.doc.blocks[1].type, 'paragraph');
    s = s.apply(
      commands.execute(s, 'commitComposition', {'composition': 7}),
      time: 2000,
    );
    expect(s.doc.blocks[1].type, 'heading');
    final undo = commands.execute(s, 'undo');
    expect(
      [
        undo.replacedBlocks!.from,
        undo.replacedBlocks!.oldTo,
        undo.replacedBlocks!.newTo,
      ],
      [1, 2, 2],
    );
    s = s.apply(undo);
    expect(s.doc.blocks[1].textContent, '');
    expect(s.selection, const TextSelection(9));
  });

  test('all-selection insertion replaces content and non-atom insertion replaces the selected placeholder', () {
    final d = doc([p('abc'), p('def')]);
    var s = exec(
      EditorState(doc: d, selection: AllSelection(d)),
      'insertText',
      {'text': '中文'},
    );
    expect(s.doc.childCount, 1);
    expect(s.doc.blocks.first.textContent, '中文');
    expect(s.selection, const TextSelection(3));
    final opaqueDoc = doc([
      schema.fromJson({'type': 'future'}),
      p(''),
    ]);
    s = exec(
      EditorState(doc: opaqueDoc, selection: NodeSelection(opaqueDoc, 0)),
      'insertText',
      {'text': 'x'},
    );
    expect(s.doc.blocks.first.type, 'paragraph');
    expect(s.selection, const TextSelection(2));
  });
  test(
    'non-history edits survive undo and redo, including edits before the event',
    () {
      for (final before in [false, true]) {
        var s = EditorState(
          doc: doc([p('abc'), p('def')]),
          selection: const TextSelection(2),
        );
        s = exec(s, 'insertText', {'text': 'X'});
        s = exec(s, 'setTextSelection', {'anchor': before ? 1 : 8});
        final patch = commands.execute(s, 'insertText', {'text': 'Y'})
          ..setMeta('addToHistory', false);
        s = s.apply(patch);
        s = exec(s, 'undo');
        expect(s.doc.blocks[0].textContent, before ? 'Yabc' : 'abc');
        expect(s.doc.blocks[1].textContent, before ? 'def' : 'dYef');
        s = exec(s, 'redo');
        expect(s.doc.blocks[0].textContent, before ? 'YaXbc' : 'aXbc');
        expect(s.doc.blocks[1].textContent, before ? 'def' : 'dYef');
      }
    },
  );

  test('non-history attrs, marks and formatting are rebased without resurrecting text', () {
    var s = EditorState(
      doc: doc([p('abc')]),
      selection: const TextSelection(2),
    );
    s = exec(s, 'insertText', {'text': 'X'});
    s = s.apply(
      s.tr
          .step(const AttrStep(-1, 'future', true))
          .setMeta('addToHistory', false),
    );
    s = s.apply(
      s.tr
          .step(AddMarkStep(1, 5, schema.mark('bold')))
          .setMeta('addToHistory', false),
    );
    s = s.apply(
      commands
          .execute(s, 'setHeading', {'level': 2})
          .setMeta('addToHistory', false),
    );
    s = exec(s, 'undo');
    expect(s.doc.attrs['future'], isTrue);
    expect(s.doc.blocks[0].type, 'heading');
    expect(s.doc.blocks[0].textContent, 'abc');
    expect(s.doc.blocks[0].content.first.marks, [schema.mark('bold')]);
    s = exec(s, 'redo');
    expect(s.doc.blocks[0].textContent, 'aXbc');
  });

  test('non-history changes after undo also survive redo', () {
    var s = EditorState(
      doc: doc([p('abc')]),
      selection: const TextSelection(2),
    );
    s = exec(s, 'insertText', {'text': 'X'});
    s = exec(s, 'undo');
    s = exec(s, 'setTextSelection', {'anchor': 1});
    s = s.apply(
      commands
          .execute(s, 'insertText', {'text': 'Y'})
          .setMeta('addToHistory', false),
    );
    s = exec(s, 'redo');
    expect(s.doc.blocks[0].textContent, 'YaXbc');
    s = exec(s, 'undo');
    expect(s.doc.blocks[0].textContent, 'Yabc');
  });
  test(
    'host atom registry extends the defaults without changing opaque JSON',
    () {
      final custom = Schema.standard(
        opaqueAtomTypes: {
          'horizontalRule',
          'image',
          'video',
          'audio',
          'attachment',
          'futureVideo',
        },
      );
      final raw = {
        'type': 'futureVideo',
        'attrs': {
          'src': 'v.mp4',
          'future': [1, 2],
        },
      };
      final d = custom.node(
        'doc',
        content: [
          custom.fromJson(raw),
          custom.node('paragraph', content: [custom.node('text', text: 'a')]),
        ],
      );
      final state = EditorState(doc: d, selection: const TextSelection(2));
      expect(d.blocks.first.isAtom, isTrue);
      expect(d.blocks.first.toJson(), raw);
      final tr = commands.execute(state, 'deleteBackward');
      expect(tr.doc.childCount, 1);
      expect(tr.doc.blocks.first.textContent, 'a');
      expect(tr.selection, const TextSelection(1));
    },
  );
}
