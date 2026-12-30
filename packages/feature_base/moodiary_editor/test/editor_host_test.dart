import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_tiptap/flutter_tiptap.dart' as ft;
import 'package:moodiary_editor/moodiary_editor.dart';
import 'package:moodiary_editor/src/toolbar/editor_toolbar_host.dart';
import 'package:moodiary_editor/src/toolbar/floating_bars.dart';
import 'package:moodiary_editor/src/toolbar/mobile_editor_toolbar.dart';
import 'package:moodiary_editor/src/toolbar/mobile_toolbar_button.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_native/moodiary_native.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:moodiary_storage/testing.dart';
import 'package:mui/mui.dart';
import 'package:mui/testing.dart';

String _doc(String text) => jsonEncode({
  'type': 'doc',
  'attrs': {'v': 2},
  'content': [
    {
      'type': 'paragraph',
      'content': [
        if (text.isNotEmpty) {'type': 'text', 'text': text},
      ],
    },
  ],
});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  MoodiaryEditorHost host({
    String text = 'abc',
    bool readOnly = false,
    void Function(String)? onChanged,
  }) {
    final h = MoodiaryEditorHost(
      MoodiaryEditor(
        initialContent: _doc(text),
        readOnly: readOnly,
        onChanged: onChanged,
      ),
    );
    addTearDown(h.dispose);
    return h;
  }

  Future<(MoodiaryEditorController, ft.TiptapController)> mountEditor(
    WidgetTester tester, {
    String text = 'abcd',
    bool withToolbar = false,
    Future<String?> Function(String, String)? onSaveImage,
  }) async {
    KVStore.installForTesting(MemoryKVStorage());
    addTearDown(KVStore.resetForTesting);
    final controller = MoodiaryEditorController();
    Widget body = MoodiaryEditor(
      controller: controller,
      initialContent: _doc(text),
      onSaveImage: onSaveImage,
    );
    if (withToolbar) {
      body = EditorToolbarHost(
        controller: controller,
        editable: true,
        onInsertMedia: (_) async {},
        child: body,
      );
    }
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        child: TranslationProvider(
          child: MuiTestApp(home: MScaffold(body: body)),
        ),
      ),
    );
    await tester.pump();
    final editor = tester
        .widget<ft.TiptapEditor>(find.byType(ft.TiptapEditor))
        .controller;
    return (controller, editor);
  }

  const photo = PhotoAsset(
    id: 'asset',
    isVideo: false,
    width: 1200,
    height: 600,
    createdMs: 0,
    modifiedMs: 0,
    durationMs: 0,
    isFavourite: false,
  );
  testWidgets('photo insertion follows edits without moving a newer caret', (
    tester,
  ) async {
    final (controller, editor) = await mountEditor(tester);
    editor.setSelection(const ft.TextSelection(3));
    final target = controller.photoInsertion()!;
    editor.setSelection(const ft.TextSelection(1));
    editor.exec('insertText', {'text': 'X'});
    expect(editor.state.doc.childCount, 1);
    target.insert(photo, 'image-a.jpg');
    target.insert(photo, 'image-b.jpg');
    target.dispose();
    final doc = editor.state.doc;
    expect(doc.childCount, 4);
    expect(doc.child(0).textContent, 'Xab');
    expect(doc.child(1).attrs['src'], 'image-a.jpg');
    expect(doc.child(2).attrs['src'], 'image-b.jpg');
    expect(doc.child(3).textContent, 'cd');
    expect(editor.state.selection.head, 2);
    await controller.flush();
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('two batches at one paragraph caret keep submission order', (
    tester,
  ) async {
    final (controller, editor) = await mountEditor(tester);
    editor.setSelection(const ft.TextSelection(3));
    final first = controller.photoInsertion()!;
    final second = controller.photoInsertion()!;
    first.insert(photo, 'image-a.jpg');
    first.dispose();
    second.insert(photo, 'image-b.jpg');
    second.dispose();
    final doc = editor.state.doc;
    expect(doc.child(0).textContent, 'ab');
    expect(doc.child(1).attrs['src'], 'image-a.jpg');
    expect(doc.child(2).attrs['src'], 'image-b.jpg');
    expect(doc.child(3).textContent, 'cd');
    await controller.flush();
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('deleting the photo anchor falls back to the new caret', (
    tester,
  ) async {
    final (controller, editor) = await mountEditor(tester);
    editor.setSelection(const ft.TextSelection(3));
    final target = controller.photoInsertion()!;
    editor.apply(
      editor.state.tr.replace(2, 4).setSelection(const ft.TextSelection(1)),
    );
    target.insert(photo, 'image-a.jpg');
    target.dispose();
    expect(editor.state.doc.child(0).type, 'image');
    expect(editor.state.doc.child(1).textContent, 'ad');
    await controller.flush();
    await tester.pumpWidget(const SizedBox.shrink());
  });

  group('selection and storedMarks lifecycle', () {
    testWidgets(
      'holding and restoring preserves saved ranges and explicit plain typing',
      (tester) async {
        final h = host();
        h.editor.setSelection(const ft.TextSelection(1, 3));
        await h.holdSelection();
        h.editor.setSelection(const ft.TextSelection(4));
        await h.exec(.toggleItalic, null);
        expect(h.editor.state.doc.child(0).child(0).text, 'ab');
        expect(
          h.editor.state.doc.child(0).child(0).marks.single.type,
          'italic',
        );

        final plain = host();
        plain.editor.setSelection(const ft.TextSelection(1, 4));
        await plain.exec(.toggleBold, null);
        plain.editor.setSelection(const ft.TextSelection(4));
        expect(plain.state.value.has(.bold), isTrue);
        await plain.holdSelection();
        await plain.exec(.toggleBold, null);
        expect(plain.editor.state.storedMarks, isEmpty);
        await plain.holdSelection();
        await plain.focus();
        expect(plain.editor.state.storedMarks, isEmpty);
        expect(plain.state.value.has(.bold), isFalse);
        plain.editor.exec('insertText', {'text': 'x'});
        expect(plain.editor.state.doc.child(0).content.last.marks, isEmpty);
        await plain.holdSelection();
        plain.clearHeldSelection();
        plain.editor.setSelection(const ft.TextSelection(1));
        await plain.focus();
        expect(plain.editor.state.selection, const ft.TextSelection(1));
        await h.flush();
        await plain.flush();
        await tester.pump();
      },
    );

    for (final blur in [true, false]) {
      testWidgets(
        'Find and held selection restore the outside of a code run (blur=$blur)',
        (tester) async {
          final (controller, editor) = await mountEditor(tester);
          await controller.focus();
          await tester.pump();
          editor.setSelection(const ft.TextSelection(3, 5));
          await controller.exec(.toggleCode);
          editor.setSelection(const ft.TextSelection(5));
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
          await tester.pump();
          expect(editor.state.storedMarks, isEmpty);
          await controller.holdSelection();
          editor.setSelection(const ft.TextSelection(5));
          expect(editor.state.toolbar.activeMarks, contains('code'));
          await controller.focus();
          expect(editor.state.storedMarks, isEmpty);
          expect(controller.focusTarget.value, EditorFocusTarget.editor);
          controller.openSearch();
          if (blur) await controller.blur();
          await tester.pump();
          await controller.exec(.search, {'query': 'ab'});
          expect(editor.state.selection, const ft.TextSelection(1, 3));
          expect(editor.state.storedMarks, isNull);
          await controller.closeSearch();
          await tester.pump();
          expect(editor.state.selection, const ft.TextSelection(5));
          expect(editor.state.storedMarks, isEmpty);
          editor.exec('insertText', {'text': 'X'});
          expect(editor.state.doc.textContent, 'abcdX');
          expect(editor.state.doc.child(0).content.last.marks, isEmpty);
          await controller.blur();
          await tester.pumpWidget(const SizedBox());
        },
      );
    }

    testWidgets('cancelled picker with no focus releases the held selection', (
      tester,
    ) async {
      final (controller, editor) = await mountEditor(tester);
      editor.setSelection(const ft.TextSelection(2, 4));
      expect(controller.focusTarget.value, EditorFocusTarget.none);
      await controller.holdSelection();
      await controller.withInputSuspended(() async => null);
      editor.setSelection(const ft.TextSelection(5));
      await controller.focus();
      expect(editor.state.selection, const ft.TextSelection(5));
      await controller.blur();
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets(
      'openSearch leaves later selections intact, commits IME composition, and handles shrinking replaceAll',
      (tester) async {
        final (controller, editor) = await mountEditor(tester);
        await controller.focus();
        await tester.pump();
        editor.setSelection(const ft.TextSelection(1));
        var heldSync = false;
        unawaited(controller.holdSelection().then((_) => heldSync = true));
        expect(heldSync, isTrue);
        controller.clearHeldSelection();

        final editorState = tester.state<ft.TiptapEditorState>(
          find.byType(ft.TiptapEditor),
        );
        final before = editorState.debugInputValue;
        const composed = 'ni\u2006hao';
        final at = before.selection.start;
        editorState.debugApplyDeltas([
          TextEditingDeltaInsertion(
            oldText: before.text,
            textInserted: composed,
            insertionOffset: at,
            selection: TextSelection.collapsed(offset: at + composed.length),
            composing: TextRange(start: at, end: at + composed.length),
          ),
        ]);
        expect(editor.composing.isCollapsed, isFalse);
        await controller.exec(.search, {'query': 'ab'});
        expect(editor.composing, TextRange.empty);
        expect(editor.state.doc.textContent, 'nihaoabcd');
        await controller.exec(.clearSearch);

        editor.setSelection(const ft.TextSelection(10));
        controller.openSearch();
        editor.setSelection(const ft.TextSelection(6, 8));
        await controller.exec(.toggleBold);
        expect(editor.state.selection, const ft.TextSelection(6, 8));
        expect(editor.state.doc.textContent, 'nihaoabcd');
        expect(
          editor.state.doc
              .child(0)
              .content
              .any(
                (n) => n.text == 'ab' && n.marks.any((m) => m.type == 'bold'),
              ),
          isTrue,
        );
        await controller.closeSearch();
        await tester.pump();

        editor.setSelection(const ft.TextSelection(10));
        await controller.focus();
        await tester.pump();
        controller.openSearch();
        await controller.blur();
        await tester.pump();
        await controller.exec(.search, {'query': 'nihaoabcd'});
        await controller.exec(.replaceAll, {'text': 'x'});
        expect(editor.state.doc.textContent, 'x');
        await controller.closeSearch();
        await tester.pump();
        expect(editor.state.doc.textContent, 'x');
        expect(controller.focusTarget.value, EditorFocusTarget.editor);
        await controller.blur();
        await tester.pumpWidget(const SizedBox());
      },
    );
  });

  group('inline code mark and toolbar exclusions', () {
    testWidgets(
      'adjacent link and inline code suppress link state and LinkBar inside code',
      (tester) async {
        final (controller, editor) = await mountEditor(
          tester,
          text: '',
          withToolbar: true,
        );
        await controller.focus();
        await tester.pump();
        final schema = editor.state.doc.schema;
        editor.replaceDocument(
          schema.node(
            'doc',
            content: [
              schema.node(
                'paragraph',
                content: [
                  schema.node(
                    'text',
                    text: 'hello',
                    marks: [
                      schema.mark('link', {'href': 'https://example.com'}),
                    ],
                  ),
                  schema.node(
                    'text',
                    text: 'world',
                    marks: [schema.mark('code')],
                  ),
                ],
              ),
            ],
          ),
        );
        editor.apply(
          editor.state.tr
              .setSelection(const ft.TextSelection(6))
              .setStoredMarks([schema.mark('code')]),
        );
        await tester.pump();
        expect(controller.state.value.has(.code), isTrue);
        expect(controller.state.value.has(.link), isFalse);
        expect(controller.state.value.link, isNull);
        expect(controller.state.value.isToolActive(.link), isFalse);
        expect(controller.state.value.isToolEnabled(.link), isFalse);
        expect(find.byType(LinkBar), findsNothing);

        editor.apply(
          editor.state.tr
              .setSelection(const ft.TextSelection(6))
              .setStoredMarks(const []),
        );
        await tester.pump();
        expect(controller.state.value.has(.code), isFalse);
        expect(controller.state.value.has(.link), isTrue);
        expect(controller.state.value.link?.href, 'https://example.com');
        expect(controller.state.value.isToolActive(.link), isTrue);
        expect(controller.state.value.isToolEnabled(.link), isTrue);
        expect(find.byType(LinkBar), findsOneWidget);
        await controller.blur();
        await tester.pumpWidget(const SizedBox());
      },
    );

    testWidgets(
      'inline code and codeBlock disable conflicting tools, format segments, and link sheet',
      (tester) async {
        final (controller, _) = await mountEditor(
          tester,
          text: '',
          withToolbar: true,
        );
        await controller.focus();
        await tester.pump();
        await tester.pump();
        await controller.exec(.toggleCode);
        await tester.pump();
        expect(controller.state.value.has(.code), isTrue);
        final toolbar = tester.widget<MobileEditorToolbar>(
          find.byType(MobileEditorToolbar),
        );
        for (final tool in [
          ToolbarTool.bold,
          ToolbarTool.italic,
          ToolbarTool.underline,
          ToolbarTool.strike,
          ToolbarTool.highlight,
          ToolbarTool.link,
        ]) {
          expect(toolbar.enabledOf(tool), isFalse, reason: tool.name);
        }
        expect(toolbar.enabledOf(.inlineCode), isTrue);
        expect(toolbar.enabledOf(.clearFormat), isTrue);
        final context = tester.element(find.byType(MobileEditorToolbar));
        await controller.editLink(context);
        expect(controller.focusTarget.value, EditorFocusTarget.editor);
        controller.panel.showPanel(.format);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        final segments = tester.widgetList<MobileToolbarButton>(
          find.byType(MobileToolbarButton),
        );
        for (final tool in [
          ToolbarTool.bold,
          ToolbarTool.italic,
          ToolbarTool.underline,
          ToolbarTool.strike,
          ToolbarTool.highlight,
          ToolbarTool.inlineCode,
        ]) {
          final segment = segments.singleWhere(
            (s) => s.surface == .block && s.label == tool.label(context),
          );
          expect(
            segment.onTap != null,
            tool == ToolbarTool.inlineCode,
            reason: tool.name,
          );
        }
        MInkWell clearFormatButton() => tester.widget<MInkWell>(
          find.ancestor(
            of: find.text(ToolbarTool.clearFormat.label(context)),
            matching: find.byType(MInkWell),
          ),
        );
        expect(clearFormatButton().enabled, isTrue);
        await controller.exec(.toggleCodeBlock);
        await tester.pump();
        expect(controller.state.value.inCodeBlock, isTrue);
        expect(controller.state.value.isToolEnabled(.clearFormat), isFalse);
        expect(clearFormatButton().enabled, isFalse);
        await tester.pumpWidget(const SizedBox());
      },
    );
  });

  test('URI-only Android image content uses the Pigeon resolver', () async {
    const channel = BasicMessageChannel<Object?>(
      'dev.flutter.pigeon.moodiary_native.ImageTransferApi.readContentUri',
      ImageTransferApi.pigeonChannelCodec,
    );
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockDecodedMessageHandler(channel, (message) async {
      expect(message, ['content://keyboard/photo']);
      return [
        Uint8List.fromList([1, 2, 3]),
      ];
    });
    addTearDown(() => messenger.setMockDecodedMessageHandler(channel, null));
    final received = <String>[];
    final h = MoodiaryEditorHost(
      MoodiaryEditor(
        initialContent: _doc(''),
        onSaveImage: (data, name) async {
          received.add(data);
          return 'image-saved.png';
        },
      ),
    );
    addTearDown(h.dispose);
    await h.pasteImage(
      const KeyboardInsertedContent(
        mimeType: 'image/png',
        uri: 'content://keyboard/photo',
      ),
    );
    expect(received, ['data:image/png;base64,AQID']);
  });
  group('pasted Markdown detection', () {
    Iterable<String> types(String text) =>
        (parsePastedMarkdown(text)!['content'] as List).map(
          (node) => (node as Map)['type'] as String,
        );

    for (final text in [
      '普通一行字',
      '- 买菜',
      '1. 单行也可能是普通文字',
      '第一行\n第二行',
      '#没有空格',
      'a == b',
      '2*3*4',
      'https://a.b',
    ]) {
      test('keeps "$text" as text', () {
        expect(parsePastedMarkdown(text), isNull);
      });
    }
    test('parses lines that only have Markdown in one place', () {
      expect(types('# 标题'), ['heading']);
      expect(types('---'), ['horizontalRule']);
      expect(types('这是 **加粗**'), ['paragraph']);
      expect(types('[链接](https://a.b)'), ['paragraph']);
      expect(types('第一段\n\n---\n\n第二段'), [
        'paragraph',
        'horizontalRule',
        'paragraph',
      ]);
      expect(types('明天\n- 买菜'), ['paragraph', 'bulletList']);
    });
    test('parses a typical AI answer', () {
      expect(
        types(
          '### 概念\n\n正文 **重点**\n第二行\n\n---\n\n'
          '| 名称 | 说明 |\n| --- | --- |\n| A | B |\n\n'
          '```dart\nvoid main() {}\n```\n',
        ),
        ['heading', 'paragraph', 'horizontalRule', 'table', 'codeBlock'],
      );
      final paragraph =
          (parsePastedMarkdown('一 **二**\n三')!['content'] as List).single as Map;
      expect((paragraph['content'] as List).map((n) => n['type']), [
        'text',
        'text',
        'hardBreak',
        'text',
      ]);
    });
  });
  test('all EditorCommand values have a dispatch path', () async {
    for (final command in EditorCommand.values) {
      final h = host(text: '');
      await h.exec(command, {
        'level': 2,
        'name': 'image-test.png',
        'displayName': 'test',
        'href': 'https://example.com',
        'text': 'x',
        'percent': 50,
        'variant': 'dashed',
        'query': 'x',
      });
    }
  });
  test(
    'toolbar mapping includes marks, headings, lists, link and table context',
    () async {
      final h = host();
      h.editor.setSelection(const ft.TextSelection(1, 4));
      await h.exec(EditorCommand.toggleBold, null);
      expect(h.state.value.has(EditorMark.bold), isTrue);
      await h.exec(EditorCommand.setHeading, {'level': 2});
      expect(h.state.value.block, EditorBlock.heading2);
      await h.exec(EditorCommand.setHeading, {'level': 2});
      expect(h.state.value.block, EditorBlock.paragraph);
      await h.exec(EditorCommand.toggleBulletList, null);
      expect(h.state.value.list, EditorList.bullet);
      expect(h.state.value.canOutdent, isTrue);
      expect(h.state.value.selectedText, 'abc');
      expect(h.state.value.canUndo, isTrue);
      await h.exec(EditorCommand.setLink, {
        'href': 'https://example.com',
        'text': 'abc',
      });
      expect(h.state.value.link?.href, 'https://example.com');
      await h.exec(EditorCommand.insertTable, null);
      expect(h.state.value.inTable, isTrue);
    },
  );
  testWidgets(
    'autosave debounces, flush delivers first edit before completing, swap is silent',
    (tester) async {
      final events = <String>[],
          h = host(text: '', onChanged: (json) => events.add(json));
      h.editor.exec('insertText', {'text': 'first'});
      await tester.pump(const Duration(milliseconds: 299));
      expect(events, isEmpty);
      await h.flush();
      expect(events, hasLength(1));
      expect(events.single, contains('first'));
      h.editor.exec('insertText', {'text': ' second'});
      await h.swapDocument(content: _doc('new'));
      expect(events, hasLength(2));
      expect(events.last, contains('second'));
      await tester.pump(const Duration(seconds: 1));
      expect(events, hasLength(2));
      expect(h.editor.state.doc.textContent, 'new');
      expect(h.state.value.canUndo, isFalse);
      h.editor.exec('insertText', {'text': 'X'});
      await tester.pump(const Duration(milliseconds: 300));
      expect(events, hasLength(3));
    },
  );
  for (final content in [
    jsonEncode({
      'type': 'doc',
      'attrs': {'v': 4},
      'content': [
        {
          'type': 'paragraph',
          'content': [
            {'type': 'text', 'text': 'future'},
          ],
        },
      ],
    }),
    '{"type":"doc","content":[',
    jsonEncode({
      'type': 'doc',
      'content': [
        {'type': 'unknown', 'content': []},
      ],
    }),
    jsonEncode({
      'type': 'doc',
      'content': [
        {
          'type': 'bulletList',
          'content': [
            {
              'type': 'listItem',
              'content': [
                {'type': 'text', 'text': 'loose'},
              ],
            },
          ],
        },
      ],
    }),
  ]) {
    test(
      'broken or newer schema is read-only and never saved: $content',
      () async {
        final saved = <String>[],
            h = MoodiaryEditorHost(
              MoodiaryEditor(initialContent: content, onChanged: saved.add),
            );
        addTearDown(h.dispose);
        expect(h.readOnly, isTrue);
        expect(h.state.value.contentError, isTrue);
        final before = h.editor.json;
        for (final command in [
          EditorCommand.toggleBold,
          EditorCommand.insertImage,
          EditorCommand.undo,
          EditorCommand.replaceAll,
        ]) {
          await h.exec(command, {'name': 'image-test.png', 'text': 'bad'});
        }
        await h.flush();
        expect(h.editor.json, before);
        expect(saved, isEmpty);
        h.update(MoodiaryEditor(initialContent: content, readOnly: false));
        expect(h.readOnly, isTrue);
        await h.swapDocument(content: _doc('valid'));
        expect(h.readOnly, isFalse);
        expect(h.state.value.contentError, isFalse);
      },
    );
  }
  test(
    'read-only permits search and previews while blocking mutations',
    () async {
      final h = host(text: 'abc abc', readOnly: true), before = h.editor.json;
      await h.exec(EditorCommand.search, {'query': 'abc'});
      expect(h.search.value?.total, 2);
      await h.exec(EditorCommand.searchNext, null);
      expect(h.search.value?.current, 2);
      await h.exec(EditorCommand.replaceAll, {'text': 'bad'});
      await h.exec(EditorCommand.toggleBold, null);
      expect(h.editor.json, before);
    },
  );
  for (final nextType in ['none', 'empty paragraph', 'paragraph', 'heading']) {
    test(
      'exitCode preserves the document and caret with $nextType after code',
      () async {
        final schema = ft.Schema.standard();
        final code = schema.node(
          'codeBlock',
          content: [schema.node('text', text: 'code')],
        );
        final next = switch (nextType) {
          'none' => null,
          'empty paragraph' => schema.node('paragraph'),
          'paragraph' => schema.node(
            'paragraph',
            content: [schema.node('text', text: 'next')],
          ),
          _ => schema.node(
            'heading',
            attrs: {'level': 2},
            content: [schema.node('text', text: 'next')],
          ),
        };
        final document = schema.node('doc', content: [code, ?next]);
        final h = host(text: '');
        h.editor.replaceDocument(document);
        h.editor.setSelection(const ft.TextSelection(3));
        await h.exec(EditorCommand.exitCode, null);
        final expected = schema.node(
          'doc',
          content: [
            code,
            if (nextType != 'empty paragraph') schema.node('paragraph'),
            ?next,
          ],
        );
        expect(h.editor.state.doc.toJson(), expected.toJson());
        expect(h.editor.state.selection, ft.TextSelection(code.nodeSize + 1));
      },
    );
  }
  test('media args, ephemeral width preview, hr update and exitCode', () async {
    final h = host(text: '');
    await h.exec(EditorCommand.insertImage, {
      'name': 'image-test.png',
      'displayName': 'Photo',
    });
    final image = h.editor.state.doc.child(0);
    h.editor.setSelection(ft.NodeSelection(h.editor.state.doc, 0));
    final before = h.editor.json;
    await h.exec(EditorCommand.previewMediaWidth, {'percent': 50});
    expect(h.editor.json, before);
    await h.exec(EditorCommand.setMediaWidth, {'percent': 50});
    expect(h.editor.state.doc.child(0).attrs['widthPercent'], 50);
    expect(image.attrs['name'], 'Photo');
    await h.exec(EditorCommand.setMediaName, {'name': 'renamed'});
    expect(h.state.value.node?.attrs['name'], 'renamed');
    await h.exec(EditorCommand.insertHorizontalRule, {'variant': 'double'});
    expect(
      h.editor.state.doc.content.any((n) => n.type == 'horizontalRule'),
      isTrue,
    );
    final schema = ft.Schema.standard();
    h.editor.replaceDocument(
      schema.node(
        'doc',
        content: [schema.node('codeBlock'), schema.node('paragraph')],
      ),
    );
    await h.exec(EditorCommand.exitCode, null);
    expect(h.editor.state.doc.childCount, 2);
  });
  test(
    'search, wraparound, CJK replacement and undo use the shared API',
    () async {
      final h = host(text: '中文 中文');
      await h.exec(EditorCommand.search, {'query': '中文'});
      expect(h.search.value?.current, 1);
      await h.exec(EditorCommand.searchPrev, null);
      expect(h.search.value?.current, 2);
      await h.exec(EditorCommand.replaceAll, {'text': '字'});
      expect(h.editor.state.doc.textContent, '字 字');
      await h.exec(EditorCommand.undo, null);
      expect(h.editor.state.doc.textContent, '中文 中文');
      await h.exec(EditorCommand.clearSearch, null);
      expect(h.search.value, isNull);
    },
  );
  test(
    'link text joins adjacent differently marked runs without inserting spaces',
    () async {
      final h = host();
      final schema = ft.Schema.standard(),
          link = schema.mark('link', {'href': 'https://example.com'});
      h.editor.replaceDocument(
        schema.node(
          'doc',
          content: [
            schema.node(
              'paragraph',
              content: [
                schema.node(
                  'text',
                  text: 'bo',
                  marks: [link, schema.mark('bold')],
                ),
                schema.node('text', text: 'ld', marks: [link]),
              ],
            ),
          ],
        ),
      );
      expect(h.state.value.link, isNull);
      h.editor.setSelection(const ft.TextSelection(2));
      expect(h.state.value.link?.text, 'bold');
    },
  );
  testWidgets('pending file insertion expires on edit or detach', (
    tester,
  ) async {
    final (controller, editor) = await mountEditor(tester);
    final valid = controller.insertionGuard();
    expect(valid(), isTrue);
    editor.setSelection(const ft.TextSelection(1, 3));
    await controller.exec(.toggleBold);
    expect(valid(), isFalse);
    final attached = controller.insertionGuard();
    await tester.pumpWidget(const SizedBox());
    expect(attached(), isFalse);
  });

  test('stale pasted image cannot enter a swapped document', () async {
    final saved = Completer<String?>(),
        h = MoodiaryEditorHost(
          MoodiaryEditor(
            initialContent: _doc(''),
            onSaveImage: (_, _) => saved.future,
          ),
        );
    addTearDown(h.dispose);
    final pending = h.pasteImage(
      TransferredImage(
        bytes: Uint8List.fromList([1, 2]),
        mime: 'image/png',
        name: 'image.png',
      ),
    );
    await h.swapDocument(content: _doc('other'));
    saved.complete('image-test.png');
    await pending;
    expect(h.editor.state.doc.childCount, 1);
    expect(h.editor.state.doc.textContent, 'other');
  });
  void clipboard(
    WidgetTester tester, {
    String text = '',
    String? html,
    int images = 1,
  }) {
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockDecodedMessageHandler(
      const BasicMessageChannel<Object?>(
        'dev.flutter.pigeon.moodiary_native.HtmlClipboardApi.read',
        HtmlClipboardApi.pigeonChannelCodec,
      ),
      (_) async => [HtmlClipboardContent(text: text, html: html)],
    );
    messenger.setMockDecodedMessageHandler(
      const BasicMessageChannel<Object?>(
        'dev.flutter.pigeon.moodiary_native.ImageTransferApi.readClipboardImages',
        ImageTransferApi.pigeonChannelCodec,
      ),
      (_) async => [
        List.generate(
          images,
          (i) => TransferredImage(
            bytes: Uint8List.fromList([1]),
            mime: 'image/png',
            name: '$i.png',
          ),
        ),
      ],
    );
  }

  testWidgets('a selection change stops the whole clipboard image batch', (
    tester,
  ) async {
    clipboard(tester, images: 2);
    final saved = Completer<String?>();
    final names = <String>[];
    final (_, editor) = await mountEditor(
      tester,
      onSaveImage: (_, name) {
        names.add(name);
        return saved.future;
      },
    );
    final pending = tester
        .widget<ft.TiptapEditor>(find.byType(ft.TiptapEditor))
        .onPasteClipboard!();
    await tester.pump();
    expect(names, ['0.png']);
    editor.setSelection(const ft.TextSelection(1, 3));
    saved.complete('local.png');
    await pending;
    expect(names, ['0.png']);
    expect(editor.state.doc.textContent, 'abcd');
    expect(editor.state.doc.childCount, 1);
  });

  for (final (label, text, images, bitmap) in [
    ('browser graphic', '', 1, true),
    ('Office prose', 'plain', 1, false),
    ('HTML only', '', 0, false),
  ]) {
    testWidgets('clipboard prefers the correct representation for $label', (
      tester,
    ) async {
      clipboard(
        tester,
        text: text,
        images: images,
        html: bitmap
            ? '<img src="blob:remote">'
            : '<p><strong>rich</strong></p>',
      );
      final names = <String>[];
      final (_, editor) = await mountEditor(
        tester,
        text: '',
        onSaveImage: (_, name) async {
          names.add(name);
          return 'local.png';
        },
      );
      await tester
          .widget<ft.TiptapEditor>(find.byType(ft.TiptapEditor))
          .onPasteClipboard!();
      if (bitmap) {
        expect(names, ['0.png']);
        expect(editor.state.doc.toJson().toString(), contains('local.png'));
      } else {
        expect(names, isEmpty);
        expect(editor.state.doc.textContent, 'rich');
        expect(editor.state.doc.child(0).child(0).marks.single.type, 'bold');
      }
    });
  }

  testWidgets('native clipboard round-trips formatted HTML', (tester) async {
    HtmlClipboardContent? clip;
    final messenger = tester.binding.defaultBinaryMessenger;
    BasicMessageChannel<Object?> channel(String method) =>
        BasicMessageChannel<Object?>(
          'dev.flutter.pigeon.moodiary_native.HtmlClipboardApi.$method',
          HtmlClipboardApi.pigeonChannelCodec,
        );
    messenger.setMockDecodedMessageHandler(channel('write'), (msg) async {
      clip = (msg! as List).single as HtmlClipboardContent;
      return [null];
    });
    messenger.setMockDecodedMessageHandler(
      channel('read'),
      (_) async => [clip],
    );
    final (src, srcEditor) = await mountEditor(tester, text: 'bold text');
    srcEditor.setSelection(const ft.TextSelection(1, 5));
    await src.exec(.toggleBold);
    srcEditor.setSelection(const ft.TextSelection(1, 10));
    final srcView = tester.widget<ft.TiptapEditor>(
      find.byType(ft.TiptapEditor),
    );
    await srcEditor.copy(write: srcView.onCopyClipboard);
    expect(clip?.text, 'bold text');
    expect(clip?.html, contains('>bold</strong>'));

    final (dst, dstEditor) = await mountEditor(tester, text: '');
    final dstView = tester.widget<ft.TiptapEditor>(
      find.byType(ft.TiptapEditor),
    );
    expect(await dstView.onPasteClipboard!(), isTrue);
    expect(dstEditor.state.doc.textContent, 'bold text');
    expect(dstEditor.state.doc.child(0).child(0).marks.single.type, 'bold');
    await dst.flush();
    await tester.pumpWidget(const SizedBox());
  });
}
