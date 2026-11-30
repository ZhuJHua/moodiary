part of '../moodiary_editor.dart';

const _asyncLoadThreshold = 24 * 1024;

final _standardSchema = ft.Schema.standard();

typedef _LoadedDocument = ({
  ft.Node doc,
  String? error,
  TiptapMetadata metadata,
  Map<String, List<ft.Node>> imageNodes,
});

const _nodeMediaKinds = {
  'image': MediaKind.image,
  'video': MediaKind.video,
  'audio': MediaKind.audio,
  'attachment': MediaKind.attachment,
};

String _nodeDiaryLinkText(Map<String, Object?> attrs) {
  final label = attrs['label'];
  if (label is String && label.isNotEmpty) return label;
  final id = attrs['id'];
  return id is String ? id : '';
}

void _collectNodeInline(ft.Fragment content, StringBuffer buf) {
  for (final node in content) {
    if (node.text case final text?) buf.write(text);
    if (node.type == 'hardBreak') buf.write(' ');
    if (node.type == ft.referenceNodeType) {
      buf.write(_nodeDiaryLinkText(node.attrs));
    }
    if (node.content.isNotEmpty) _collectNodeInline(node.content, buf);
  }
}

TiptapMetadata _extractNodeMetadata(
  ft.Node doc, {
  String? contentText,
  Map<String, List<ft.Node>>? imageNodes,
}) {
  var matchOffset = contentText == null ? -1 : 0;
  StringBuffer? buf;
  void emit(String chunk) {
    if (chunk.isEmpty) return;
    if (matchOffset >= 0) {
      if (contentText!.startsWith(chunk, matchOffset)) {
        matchOffset += chunk.length;
        return;
      }
      buf = StringBuffer();
      if (matchOffset > 0) buf!.write(contentText.substring(0, matchOffset));
      matchOffset = -1;
    }
    (buf ??= StringBuffer()).write(chunk);
  }

  var first = true;
  void separate() {
    if (first) {
      first = false;
    } else {
      emit('\n');
    }
  }

  final headings = <({int level, String text})>[];
  void walk(ft.Node node, {required bool collectHeadings}) {
    final type = node.type;
    switch (type) {
      case 'text':
        if (node.text case final text?) emit(MediaMarkup.strip(text));
      case 'hardBreak':
        emit('\n');
      case ft.referenceNodeType:
        emit(MediaMarkup.strip(_nodeDiaryLinkText(node.attrs)));
      case 'horizontalRule':
        return;
      default:
        if (_nodeMediaKinds[type] case final kind?) {
          if (kind == MediaKind.image && imageNodes != null) {
            final src = node.attrs['src'];
            if (src is String && _isSafeMediaName(src)) {
              (imageNodes[src] ??= <ft.Node>[]).add(node);
            }
          }
          final rawName = node.attrs['name'];
          final name = rawName is String
              ? MediaMarkup.sanitizeName(rawName)
              : '';
          if (name.isEmpty) return;
          separate();
          emit(MediaMarkup.mark(kind, name));
          return;
        }
        if (type == 'heading' && collectHeadings) {
          final rawLevel = node.attrs['level'];
          final level = rawLevel is int ? rawLevel.clamp(1, 6) : 1;
          final headingBuf = StringBuffer();
          _collectNodeInline(node.content, headingBuf);
          headings.add((level: level, text: headingBuf.toString().trim()));
        }
        if (node.isTextblock) separate();
        final nextHeadings = collectHeadings && type != 'table';
        for (final child in node.content) {
          walk(child, collectHeadings: nextHeadings);
        }
    }
  }

  for (final child in doc.content) {
    walk(child, collectHeadings: true);
  }

  final String plainText;
  if (matchOffset >= 0) {
    plainText = matchOffset == contentText!.length
        ? contentText
        : contentText.substring(0, matchOffset);
  } else {
    plainText = buf?.toString() ?? '';
  }
  return TiptapMetadata.fromExtracted(
    plainText: plainText,
    headings: headings,
    contentText: contentText,
  );
}

_LoadedDocument _loadDocument(String content, {String? contentText}) {
  final schema = _standardSchema;
  Map<String, dynamic>? rawDoc;
  try {
    final startsWithBrace =
        content.isNotEmpty &&
        (content.codeUnitAt(0) == 0x7B || content.trimLeft().startsWith('{'));
    ft.Node doc;
    if (startsWithBrace) {
      final decoded = jsonDecode(content);
      if (decoded is! Map<String, dynamic> || decoded['type'] != 'doc') {
        throw const FormatException('Expected document');
      }
      rawDoc = decoded;
      final attrs = decoded['attrs'];
      final v = attrs is Map ? attrs['v'] : null;
      if (v is num && v > 3) {
        throw const FormatException('Newer document schema');
      }
      final json = v is int && v == 3
          ? decoded
          : TiptapContent.normalizeDoc(decoded);
      doc = schema.fromJson(json);
      void validate(ft.Node node) {
        if (node.isOpaque) {
          throw FormatException('Invalid node: ${node.type}');
        }
        if (!node.isLeaf && !schema.validContent(node.type, node.content)) {
          throw FormatException('Invalid node: ${node.type}');
        }
      }

      validate(doc);
      doc.descendants((node, position, parent, index) {
        validate(node);
        return !node.isTextblock;
      });
    } else {
      doc = schema.node(
        'doc',
        content: [
          for (final line in content.split('\n'))
            schema.node(
              'paragraph',
              content: [if (line.isNotEmpty) schema.node('text', text: line)],
            ),
        ],
      );
    }
    final fixed = ft.fixTables(doc);
    final imageNodes = <String, List<ft.Node>>{};
    return (
      doc: fixed,
      error: null,
      metadata: _extractNodeMetadata(
        fixed,
        contentText: contentText,
        imageNodes: imageNodes,
      ),
      imageNodes: imageNodes,
    );
  } catch (error) {
    final message = error.toString();
    // Keep readable portions without ever replacing the persisted source.
    ft.Node? fallback;
    try {
      final raw = rawDoc ?? jsonDecode(content);
      if (raw is Map && raw['type'] == 'doc') {
        final parsed = schema.fromJson(raw.cast<String, dynamic>());
        bool valid(ft.Node n) =>
            !n.isOpaque &&
            (n.isLeaf || schema.validContent(n.type, n.content)) &&
            n.content.every(valid);
        fallback = valid(parsed)
            ? ft.fixTables(parsed)
            : schema.node(
                'doc',
                content: [
                  schema.node(
                    'paragraph',
                    content: [
                      if (parsed.textContent.isNotEmpty)
                        schema.node('text', text: parsed.textContent),
                    ],
                  ),
                ],
              );
      }
    } catch (_) {}
    fallback ??= schema.node(
      'doc',
      content: [
        schema.node(
          'paragraph',
          content: [if (content.isNotEmpty) schema.node('text', text: content)],
        ),
      ],
    );
    final imageNodes = <String, List<ft.Node>>{};
    return (
      doc: fallback,
      error: message,
      metadata: _extractNodeMetadata(
        fallback,
        contentText: contentText,
        imageNodes: imageNodes,
      ),
      imageNodes: imageNodes,
    );
  }
}

Future<_LoadedDocument> _loadDocumentAsync(
  String content, {
  String? contentText,
}) => Isolate.run(() => _loadDocument(content, contentText: contentText));

Future<TiptapMetadata> _metadataForContentText(
  TiptapMetadata metadata,
  String? contentText,
) async => (contentText?.length ?? 0) >= _asyncLoadThreshold
    ? Isolate.run(() => metadata.forContentText(contentText))
    : metadata.forContentText(contentText);

extension _HostLoading on MoodiaryEditorHost {
  FutureOr<TiptapMetadata> _metadataForDocument(ft.Node doc, {String? json}) {
    if (identical(doc, _metadataDocument) && _metadata != null) {
      return _metadata!;
    }
    if (identical(doc, _countDocument) && _countResult != null) {
      return _countResult!;
    }
    _countDocument = doc;
    final FutureOr<TiptapMetadata> result;
    if (_largeDocument || doc.content.size >= _asyncLoadThreshold) {
      final encoded = json ?? doc.toJsonString();
      result = Isolate.run(() => TiptapContent.parse(encoded).metadata());
    } else {
      result = _extractNodeMetadata(doc);
    }
    _countResult = result;
    return result;
  }

  Future<void> _finishLoad(
    String content,
    int generation,
    String? contentText,
  ) async {
    _loadingContent = content;
    final configuration = _configuration;
    final loaded = await _loadDocumentAsync(content, contentText: contentText);
    if (_disposed || generation != _generation) return;
    final effectiveContentText =
        configuration.initialContent == content &&
            configuration.initialContentText == contentText &&
            _configuration.initialContent == content
        ? _configuration.initialContentText
        : contentText;
    final metadata = effectiveContentText == contentText
        ? loaded.metadata
        : await _metadataForContentText(loaded.metadata, effectiveContentText);
    if (_disposed || generation != _generation) return;
    _loadingContent = null;
    _installDocument((
      doc: loaded.doc,
      error: loaded.error,
      metadata: metadata,
      imageNodes: loaded.imageNodes,
    ), contentText: effectiveContentText);
    _notifyHost();
  }

  void _installDocument(_LoadedDocument result, {String? contentText}) {
    _protected = result.error != null;
    editor.replaceDocument(result.doc);
    _lastDocument = editor.state.doc;
    _indexedImageDoc = editor.state.doc;
    _imageNodesBySrc = result.imageNodes;
    _loading = false;
    _count.value = result.metadata.characterCount;
    _probeDocumentImages(result.imageNodes);
    _deriveState();
    _scheduleCount(initial: result.metadata, contentText: contentText);
  }

  void _scheduleCount({
    bool debounce = false,
    TiptapMetadata? initial,
    String? contentText,
  }) {
    _countTimer?.cancel();
    final doc = editor.state.doc;
    final configuration = _configuration;
    final followContentText =
        initial != null && contentText == configuration.initialContentText;
    Future<void> count() async {
      if (_disposed || _loading || !identical(doc, editor.state.doc)) return;
      var value = initial ?? await _metadataForDocument(doc);
      if (_disposed || _loading || !identical(doc, editor.state.doc)) return;
      if (followContentText &&
          configuration.initialContent == _configuration.initialContent &&
          contentText != _configuration.initialContentText) {
        value = await _metadataForContentText(
          value,
          _configuration.initialContentText,
        );
      }
      if (_disposed || _loading || !identical(doc, editor.state.doc)) return;
      _publishMetadata(doc, value);
    }

    if (debounce) {
      _countTimer = Timer(const Duration(milliseconds: 300), count);
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(count()));
    }
  }

  void _publishMetadata(ft.Node doc, TiptapMetadata value) {
    _metadataDocument = doc;
    _metadata = value;
    _count.value = value.characterCount;
    _configuration.onMetadataChanged?.call(value);
    _notifyHost(view: false);
  }
}
