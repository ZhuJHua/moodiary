import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_editor/moodiary_editor.dart';

void main() {
  group('EditorSelectedNode', () {
    test('distinguishes explicit null values under different keys', () {
      const a = EditorSelectedNode(type: .image, attrs: {'a': null});
      const b = EditorSelectedNode(type: .image, attrs: {'b': null});

      expect(a, isNot(equals(b)));
    });

    test(
      'separately allocated equal attrs compare equal with same hashCode',
      () {
        final attrsA = <String, Object?>{
          'src': 'a.jpg',
          'widthPercent': 50,
          'alt': null,
        };
        final attrsB = <String, Object?>{
          'alt': null,
          'widthPercent': 50,
          'src': 'a.jpg',
        };
        final a = EditorSelectedNode(type: .image, attrs: attrsA);
        final b = EditorSelectedNode(type: .image, attrs: attrsB);
        final c = a.copyWith(attrs: const {'src': 'b.jpg', 'widthPercent': 50});

        expect(identical(a, b), isFalse);
        expect(a, equals(b));
        expect(a.hashCode, equals(b.hashCode));
        expect(a, isNot(equals(c)));
      },
    );
  });

  group('EditorState', () {
    test('node.attrs distinguishes missing key from explicit null', () {
      const a = EditorState(
        selection: .node,
        node: EditorSelectedNode(type: .attachment, attrs: {'a': null}),
      );
      const b = EditorState(
        selection: .node,
        node: EditorSelectedNode(type: .attachment, attrs: {'b': null}),
      );

      expect(a, isNot(equals(b)));
    });

    test(
      'separately allocated equal node.attrs compare equal with same hashCode',
      () {
        final attrsA = <String, Object?>{
          'src': 'photo.webp',
          'widthPercent': 75,
        };
        final attrsB = <String, Object?>{
          'widthPercent': 75,
          'src': 'photo.webp',
        };
        final a = EditorState(
          selection: .node,
          node: EditorSelectedNode(type: .image, attrs: attrsA),
        );
        final b = EditorState(
          selection: .node,
          node: EditorSelectedNode(type: .image, attrs: attrsB),
        );

        expect(identical(a, b), isFalse);
        expect(a, equals(b));
        expect(a.hashCode, equals(b.hashCode));
      },
    );

    test('contentError affects both equality and hashCode', () {
      const ok = EditorState(contentError: false);
      const err = EditorState(contentError: true);

      expect(ok, isNot(equals(err)));
      expect(ok.hashCode, isNot(equals(err.hashCode)));
      expect(ok.copyWith(contentError: true), equals(err));
    });

    test('marks uses deep set equality regardless of insertion order', () {
      final marksA = <EditorMark>{.bold, .italic, .link};
      final marksB = <EditorMark>{.link, .bold, .italic};
      final marksC = <EditorMark>{.bold, .italic};
      final a = EditorState(marks: marksA);
      final b = EditorState(marks: marksB);
      final c = EditorState(marks: marksC);

      expect(identical(a, b), isFalse);
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a, isNot(equals(c)));
      expect(a.has(.bold), isTrue);
      expect(a.has(.strike), isFalse);
    });

    test('helpers and link record preserve expected semantics', () {
      expect(EditorState.empty, equals(const EditorState()));
      expect(const EditorState(selection: .text).textSelected, isTrue);
      expect(const EditorState(block: .codeBlock).inCodeBlock, isTrue);
      expect(
        const EditorState(
          selection: .caret,
          node: EditorSelectedNode(type: .horizontalRule, attrs: {}),
        ).nodeType,
        EditorNodeType.horizontalRule,
      );
      expect(
        const EditorState(
          selection: .caret,
          node: EditorSelectedNode(type: .image, attrs: {}),
        ).nodeType,
        isNull,
      );

      const withLink1 = EditorState(link: (href: 'https://a.test', text: 'a'));
      const withLink2 = EditorState(link: (href: 'https://a.test', text: 'a'));
      const withLink3 = EditorState(link: (href: 'https://b.test', text: 'a'));
      expect(withLink1, equals(withLink2));
      expect(withLink1.hashCode, equals(withLink2.hashCode));
      expect(withLink1, isNot(equals(withLink3)));
    });
  });
}
