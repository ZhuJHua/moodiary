part of 'editor_widget.dart';

final _markdownInline = RegExp(
  r'\*\*[^*\n]+\*\*|~~[^~\n]+~~|`[^`\n]+`|!?\[[^\]\n]+\]\([^)\s]+\)',
);
final _markdownHeadingOrRule = RegExp(
  r'^\s{0,3}(?:#{1,6}\s+\S|-{3,}\s*$|\*{3,}\s*$|_{3,}\s*$)',
);
final _markdownBlock = RegExp(
  r'^\s{0,3}(?:[-*+]\s+\S|\d+[.)]\s+\S|>\s?\S|```|~~~|\|.*\|\s*$)',
);

// A single line only counts when it can't be an ordinary list-like note.
bool _looksLikeMarkdown(String text) {
  if (_markdownInline.hasMatch(text)) return true;
  final lines = text
      .replaceAll('\r\n', '\n')
      .replaceAll('\r', '\n')
      .split('\n')
      .where((line) => line.trim().isNotEmpty)
      .toList();
  return lines.any(
    (line) =>
        _markdownHeadingOrRule.hasMatch(line) ||
        lines.length > 1 && _markdownBlock.hasMatch(line),
  );
}

@visibleForTesting
Map<String, dynamic>? parsePastedMarkdown(String text) {
  if (!_looksLikeMarkdown(text)) return null;
  final json = MarkdownToTiptap.convert(text, hardBreaks: true);
  return json == null ? null : jsonDecode(json) as Map<String, dynamic>;
}

class _SystemPaste implements SystemPasteClient {
  static final instance = _SystemPaste._();
  _SystemPaste._() {
    SystemPasteClient.setUp(this);
  }
  MoodiaryEditorHost? _owner;

  void setOwner(MoodiaryEditorHost host, bool owns) {
    if (!owns && _owner != host) return;
    _owner = owns ? host : null;
    unawaited(SystemPasteApi().setEnabled(owns).catchError((Object _) {}));
  }

  @override
  void onPaste() => _owner?.editorKey.currentState?.paste();
}

extension _HostTransfer on MoodiaryEditorHost {
  Future<void> copyClipboard(String text, String html) async {
    try {
      await HtmlClipboardApi().write(
        HtmlClipboardContent(text: text, html: html),
      );
    } on MissingPluginException {
      await Clipboard.setData(ClipboardData(text: text));
    } on PlatformException {
      await Clipboard.setData(ClipboardData(text: text));
    }
  }

  Future<bool> pasteClipboard() async {
    if (readOnly) return false;
    final generation = _generation, revision = editor.revision;
    bool stale() =>
        _disposed ||
        readOnly ||
        generation != _generation ||
        revision != editor.revision;
    HtmlClipboardContent? content;
    try {
      content = await HtmlClipboardApi().read();
    } on MissingPluginException {
      // The editor can still use Flutter's plain-text clipboard.
    } on PlatformException catch (error, stack) {
      _log(
        'HTML clipboard read failed',
        error: error,
        stack: stack,
        level: 1000,
      );
    }
    if (stale()) return true;
    final richText =
        content != null &&
        (content.html?.isNotEmpty ?? false) &&
        content.text.trim().isNotEmpty;
    if (!richText) {
      final images = await _clipboardImages();
      if (stale()) return true;
      if (images.isNotEmpty) {
        for (final image in images) {
          if (generation != _generation || !await importImage(image)) break;
        }
        return true;
      }
    }
    if (content?.html case final html? when html.isNotEmpty) {
      await editor.pasteHtml(
        html,
        text: content?.text,
        onPasteText: parsePastedMarkdown,
      );
      return true;
    }
    if (content == null || content.text.isEmpty) return false;
    await editor.paste(text: content.text, onPasteText: parsePastedMarkdown);
    return true;
  }

  Future<List<TransferredImage>> _clipboardImages() async {
    try {
      return await ImageTransferApi().readClipboardImages(null);
    } on MissingPluginException {
      // Fall through to HTML or plain text.
    } on PlatformException catch (error, stack) {
      _log(
        'Image clipboard read failed',
        error: error,
        stack: stack,
        level: 1000,
      );
    }
    return const [];
  }

  Future<bool> importImage(Object payload) async {
    if (readOnly || _disposed) return false;
    final generation = _generation, revision = editor.revision;
    bool stale() =>
        _disposed ||
        readOnly ||
        generation != _generation ||
        revision != editor.revision;
    String? dataUri;
    var name = 'image.png';
    try {
      if (payload is TransferredImage) {
        if (!payload.mime.startsWith('image/')) return true;
        name = payload.name;
        dataUri = 'data:${payload.mime};base64,${base64Encode(payload.bytes)}';
      }
      if (payload is KeyboardInsertedContent) {
        if (!payload.mimeType.startsWith('image/')) return true;
        name = 'image.${payload.mimeType.split('/').last}';
        var bytes = payload.data;
        if (bytes == null &&
            Uri.tryParse(payload.uri)?.scheme == 'content' &&
            defaultTargetPlatform == TargetPlatform.android) {
          bytes = await ImageTransferApi().readContentUri(payload.uri);
        }
        if (bytes != null) {
          dataUri = 'data:${payload.mimeType};base64,${base64Encode(bytes)}';
        }
      }
      if (stale()) return false;
      if (dataUri == null || !dataUri.startsWith('data:image/')) return true;
      final saved = await _configuration.onSaveImage?.call(dataUri, name);
      if (stale()) return false;
      if (saved != null) {
        await exec(EditorCommand.insertImage, {'name': saved});
      }
      return true;
    } catch (error, stack) {
      _log('image import failed', error: error, stack: stack, level: 1000);
      return !stale();
    }
  }
}
