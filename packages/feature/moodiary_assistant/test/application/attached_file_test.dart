import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_agent/moodiary_agent.dart';
import 'package:moodiary_assistant/src/application/attached_file.dart';
import 'package:moodiary_assistant/src/application/diary_citation.dart';
import 'package:moodiary_files/moodiary_files.dart';

void main() {
  group('attached file codec', () {
    test('empty file list leaves user text untouched', () {
      expect(encodeAttachedFiles(const [], 'Hello world'), 'Hello world');
      final parsed = splitAttachedFiles('Hello world');
      expect(parsed.files, isEmpty);
      expect(parsed.text, 'Hello world');
    });

    test('round-trips multiple files even when content embeds [file:...] headers and fences', () {
      const trickyBody =
          'First line\n'
          '[file:"injected.md":999]\n'
          '````md\n'
          'nested fence with 😀 emoji and 中文\n'
          '````\n'
          '[diary:fake-id]\n'
          'Last line';
      const files = <AttachedTextFile>[
        (name: 'spec:v1].md', content: trickyBody),
        (name: 'config.json', content: '{"ok": true}'),
      ];

      final withPrompt = encodeAttachedFiles(files, 'Summarize both files');
      final parsedWithPrompt = splitAttachedFiles(withPrompt);
      expect(parsedWithPrompt.files, files);
      expect(parsedWithPrompt.text, 'Summarize both files');

      final emptyPrompt = encodeAttachedFiles(files, '');
      final parsedEmpty = splitAttachedFiles(emptyPrompt);
      expect(parsedEmpty.files, files);
      expect(parsedEmpty.text, '');

      final cited = citeDiary(withPrompt, 'diary-42');
      final (:diaryId, text: afterCite) = splitDiaryCitation(cited);
      expect(diaryId, 'diary-42');
      final parsedCited = splitAttachedFiles(afterCite);
      expect(parsedCited.files, files);
      expect(parsedCited.text, 'Summarize both files');

      final formatted = attachedFilesForModel(files, 'Summarize both files');
      expect(formatted, contains('Attached file "spec:v1].md":\n`````md\n'));
      expect(formatted, contains('Attached file "config.json":\n````json\n'));
      expect(formatted, endsWith('\n\nSummarize both files'));
    });

    test('extracts normalized file extensions cleanly', () {
      expect(attachedFileExtension('Notes.MD'), 'md');
      expect(attachedFileExtension('/tmp/dir/data.tar.json'), 'json');
      expect(attachedFileExtension('.gitignore'), '');
      expect(attachedFileExtension('README'), '');
    });
  });

  group('readAttachedTextFiles', () {
    test('reads valid UTF-8 and strips UTF-8 BOM', () async {
      final bytes = Uint8List.fromList([
        0xEF,
        0xBB,
        0xBF,
        ...utf8.encode('# Weekly Review\nAll good.'),
      ]);
      final result = await readAttachedTextFiles([
        XFile.fromData(bytes, path: 'review.md'),
      ]);
      expect(result.failure, isNull);
      expect(result.files, [
        (name: 'review.md', content: '# Weekly Review\nAll good.'),
      ]);
    });

    test('rejects oversized files (> 512 KB) and binary data', () async {
      final huge = Uint8List(kMaxAttachedTextFileBytes + 1);
      final tooLarge = await readAttachedTextFiles([
        XFile.fromData(huge, path: 'huge.log'),
      ]);
      expect(tooLarge.files, isEmpty);
      expect(tooLarge.failure, TextFileReadFailure.tooLarge);

      final binary = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x00, 0xFF]);
      final invalid = await readAttachedTextFiles([
        XFile.fromData(binary, path: 'bad.txt'),
      ]);
      expect(invalid.files, isEmpty);
      expect(invalid.failure, TextFileReadFailure.unsupportedText);
    });

    test('extracts clean Markdown from a saved HTML webpage', () async {
      final nuxtPayload = List.filled(400, '"route":"/docs/guide"').join(',');
      final html =
          '''
<!DOCTYPE html>
<html lang="en">
  <head>
    <meta charset="utf-8">
    <title>Getting Started — Demo Docs</title>
    <style>body { color: #111; } .nav { display: flex; }</style>
  </head>
  <body>
    <nav>
      <a href="/">Home</a>
      <a href="/pricing">Pricing</a>
      <button>Search</button>
    </nav>
    <aside>
      <h2>On this page</h2>
      <a href="#install">Install</a>
    </aside>
    <dialog open><p>Accept cookies to continue</p></dialog>
    <main>
      <article>
        <h1>Getting Started <a class="header-anchor" href="#getting-started">#</a></h1>
        <p>
          Read <code>config.yaml</code> before running.<br>
          Works offline too.
        </p>
        <h2>Code Example <a class="header-anchor" href="#code">#</a></h2>
        <details class="toc-inline"><summary>TOC</summary><ol><li>TOC Noise</li></ol></details>
        <details class="article-details"><summary>Expandable Example</summary><p>Details body kept.</p></details>
        <figure data-language="dart">
          <figcaption class="code-label"><span>dart</span><button>Copy</button></figcaption>
          <pre class="shiki"><code><span class="line"><span style="color:#c678dd">void</span><span> main() {</span></span>
<span class="line"></span>
<span class="line"><span>  print(</span><span style="color:#98c379">'hello'</span><span>);</span></span>
<span class="line"><span>}</span></span></code></pre>
        </figure>
        <svg viewBox="0 0 24 24"><path d="M0 0h24v24H0z"/><text>SVG NOISE</text></svg>
        <table>
          <thead>
            <tr><th>Option</th><th>Default</th><th>Notes</th></tr>
          </thead>
          <tbody>
            <tr><td><code>timeout</code></td><td>30s</td><td>A | B</td></tr>
            <tr><td><code>retries</code></td><td>3</td><td>Max attempts</td></tr>
          </tbody>
        </table>
        <blockquote>
          <p>Keep attachments concise.</p>
        </blockquote>
        <ul>
          <li>First item</li>
          <li>Second item<ul><li>Nested item</li></ul></li>
        </ul>
        <hr>
        <form><input value="feedback"><button>Submit</button></form>
        <iframe src="https://example.com/embed">Embedded frame</iframe>
        <noscript>Enable JavaScript</noscript>
        <template><p>Hidden template</p></template>
      </article>
    </main>
    <footer>Copyright 2026 Demo Inc.</footer>
    <script id="__NUXT_DATA__" type="application/json">[$nuxtPayload]</script>
  </body>
</html>
''';

      final result = await readAttachedTextFiles([
        XFile.fromData(utf8.encode(html), path: '/tmp/docs.html'),
      ]);
      expect(result.failure, isNull);
      expect(result.files, hasLength(1));

      final file = result.files.single;
      expect(file.name, 'docs.html');
      final text = file.content;

      expect(text.length, lessThan(html.length ~/ 10));
      expect(
        text,
        startsWith('# Getting Started — Demo Docs\n\n# Getting Started'),
      );
      expect(
        text,
        contains('Read `config.yaml` before running.\nWorks offline too.'),
      );
      expect(text, contains('## Code Example'));
      expect(
        text,
        contains("```dart\nvoid main() {\n\n  print('hello');\n}\n```"),
      );
      expect(
        text,
        contains(
          '| Option | Default | Notes |\n'
          '| --- | --- | --- |\n'
          '| `timeout` | 30s | A \\| B |\n'
          '| `retries` | 3 | Max attempts |',
        ),
      );
      expect(text, contains('> Keep attachments concise.'));
      expect(text, contains('- First item\n- Second item\n  - Nested item'));
      expect(text, contains('---'));
      expect(text, isNot(contains('\n\n\n')));

      // Boilerplate and permalink `#` anchors are stripped.
      expect(text, contains('Expandable Example'));
      expect(text, contains('Details body kept.'));
      expect(text, isNot(contains('TOC Noise')));
      expect(text, isNot(contains('\ndart\n\n```dart')));
      expect(text, isNot(contains('__NUXT_DATA__')));
      expect(text, isNot(contains('/docs/guide')));
      expect(text, isNot(contains('display: flex')));
      expect(text, isNot(contains('Pricing')));
      expect(text, isNot(contains('On this page')));
      expect(text, isNot(contains('Accept cookies')));
      expect(text, isNot(contains('SVG NOISE')));
      expect(text, isNot(contains('Copy')));
      expect(text, isNot(contains('Submit')));
      expect(text, isNot(contains('Embedded frame')));
      expect(text, isNot(contains('Enable JavaScript')));
      expect(text, isNot(contains('Hidden template')));
      expect(text, isNot(contains('Copyright 2026')));
      expect(text, isNot(contains('# Getting Started #')));
      expect(text, isNot(contains('## Code Example #')));

      // Extracted HTML wraps with an `md` fence for the model.
      final formatted = attachedFilesForModel(result.files, 'Summarize');
      expect(formatted, startsWith('Attached file "docs.html":\n````md\n'));
      expect(formatted, endsWith('\n````\n\nSummarize'));
    });

    test('deduplicates <title> when it matches the first <h1>', () async {
      const html = '''
<html>
  <head><title>Release Notes</title></head>
  <body>
    <main>
      <h1>Release Notes <a href="#top">#</a></h1>
      <p>Bug fixes and speedups.</p>
    </main>
  </body>
</html>
''';
      final result = await readAttachedTextFiles([
        XFile.fromData(utf8.encode(html), path: 'release.html'),
      ]);
      expect(
        result.files.single.content,
        '# Release Notes\n\nBug fixes and speedups.',
      );
    });

    test('extracts plain HTML snippets without <article>/<main> and preserves non-HTML files verbatim', () async {
      const snippet = '''
<h2>Quick Note</h2>
<p>Check <code>foo()</code> now.</p>
<pre><code class="language-ts"><span class="line"><span>const a = 1;</span></span><span class="line"><span>  const b = 2;</span></span></code></pre>
''';
      const markdown =
          '# Raw Markdown\n\n<div>keep raw tags</div>\n\n\nThree breaks kept.\n';
      const plainText = '<p>Literal HTML inside txt</p>   \n';

      final result = await readAttachedTextFiles([
        XFile.fromData(utf8.encode(snippet), path: 'snippet.htm'),
        XFile.fromData(utf8.encode(markdown), path: 'notes.md'),
        XFile.fromData(utf8.encode(plainText), path: 'raw.txt'),
      ]);

      expect(result.failure, isNull);
      expect(result.files, hasLength(3));
      expect(
        result.files[0].content,
        '## Quick Note\n\nCheck `foo()` now.\n\n```ts\nconst a = 1;\n  const b = 2;\n```',
      );
      expect(result.files[1].content, markdown);
      expect(result.files[2].content, plainText);
    });

    test('falls back to raw text when HTML contains no extractable content', () async {
      const rawHtml =
          '<!DOCTYPE html><html><body><script>var x = 1;</script></body></html>';
      final result = await readAttachedTextFiles([
        XFile.fromData(utf8.encode(rawHtml), path: 'empty.html'),
      ]);

      expect(result.failure, isNull);
      expect(result.files.single.content, rawHtml);
    });

    test('preserves callout <aside> inside <article> while stripping sidebar <aside> and ignored-ancestor roots', () async {
      const html = '''
<!DOCTYPE html>
<html>
  <head><title>Callout Docs</title></head>
  <body>
    <aside class="sidebar">
      <article>
        <h2>Sidebar Promo Card</h2>
        <p>Should never be selected as the main article.</p>
      </article>
      <p>Sidebar navigation links</p>
    </aside>
    <template>
      <main><p>Template main should be ignored</p></main>
    </template>
    <main>
      <aside class="toc">
        <h2>Table of contents</h2>
        <a href="#intro">Intro</a>
      </aside>
      <article>
        <h1>Callout Docs</h1>
        <p>Main explanation paragraph.</p>
        <aside data-callout="info">
          <svg viewBox="0 0 16 16"><text>ICON</text></svg>
          <p><strong>Info:</strong> Remember to back up first.</p>
        </aside>
        <p>After callout.</p>
      </article>
    </main>
  </body>
</html>
''';
      final result = await readAttachedTextFiles([
        XFile.fromData(utf8.encode(html), path: 'callouts.html'),
      ]);

      expect(result.failure, isNull);
      final text = result.files.single.content;
      expect(text, contains('# Callout Docs'));
      expect(text, contains('Main explanation paragraph.'));
      expect(text, contains('Info: Remember to back up first.'));
      expect(text, contains('After callout.'));
      expect(text, isNot(contains('Sidebar Promo Card')));
      expect(text, isNot(contains('Sidebar navigation links')));
      expect(text, isNot(contains('Table of contents')));
      expect(text, isNot(contains('Template main should be ignored')));
      expect(text, isNot(contains('ICON')));
    });

    test(
      'prefers <main> when it contains multiple <article> elements',
      () async {
        const html = '''
<!DOCTYPE html>
<html>
  <head><title>Changelog</title></head>
  <body>
    <aside><p>Global sidebar</p></aside>
    <main>
      <aside><p>Main-level sidebar</p></aside>
      <article>
        <h2>v2.0</h2>
        <p>First release notes.</p>
        <aside data-callout="warning">
          <p>Breaking change warning.</p>
        </aside>
      </article>
      <article>
        <h2>v1.9</h2>
        <p>Second release notes.</p>
      </article>
    </main>
  </body>
</html>
''';
        final result = await readAttachedTextFiles([
          XFile.fromData(utf8.encode(html), path: 'changelog.html'),
        ]);

        expect(result.failure, isNull);
        final text = result.files.single.content;
        expect(text, contains('# Changelog'));
        expect(text, contains('## v2.0'));
        expect(text, contains('First release notes.'));
        expect(text, contains('Breaking change warning.'));
        expect(text, contains('## v1.9'));
        expect(text, contains('Second release notes.'));
        expect(text, isNot(contains('Global sidebar')));
        expect(text, isNot(contains('Main-level sidebar')));
      },
    );
  });
}
