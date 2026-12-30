part of 'editor_widget.dart';

class _PhotoInsertion implements PhotoInsertion {
  _PhotoInsertion(this.host, this.valid) {
    host.editorKey.currentState?.finishComposition();
    host._restore();
    host._placeAtEnd();
    final selection = host.editor.state.selection;
    position = selection is ft.NodeSelection ? selection.to : selection.head;
    host._photoTargets.add(this);
  }
  final MoodiaryEditorHost host;
  final bool Function() valid;
  int? position;
  void map(ft.Transaction? tr) {
    final pos = position;
    if (pos == null) return;
    final mapped = tr?.mapping.mapResult(
      pos,
      tr.metadata['photoInsertion'] == true ? 1 : -1,
    );
    position = mapped == null || mapped.deleted ? null : mapped.pos;
  }

  @override
  void dispose() => host._photoTargets.remove(this);

  @override
  void insert(PhotoAsset asset, String name) {
    if (!valid()) throw StateError('Photo target closed');
    host.editorKey.currentState?.finishComposition();
    final editor = host.editor;
    final s = editor.state;
    final doc = s.doc;
    final caret = position ?? s.selection.head;
    final pos = doc.resolve(caret);
    final type = asset.isVideo ? 'video' : 'image';
    final attrs = {'src': name, 'name': null};
    if (!asset.isVideo) {
      if (asset.width > 0 && asset.height > 0) {
        host._recordImageRatio(name, asset.width / asset.height, probed: true);
      }
      host._newPhotos.add(name);
    }
    host.clearHeldSelection();
    final node = doc.schema.node(type, attrs: attrs);
    final block = pos.parent;
    // A direct step keeps the user's selection, which insertAtomBlock would move.
    if (block.isTextblock &&
        pos
            .node(pos.depth - 1)
            .canReplace(
              pos.index(pos.depth - 1),
              pos.index(pos.depth - 1) + 1,
              ft.Fragment([if (pos.parentOffset > 0) block, node, block]),
            )) {
      final tr = s.tr;
      final int after;
      if (pos.parentOffset == 0) {
        final at = pos.before();
        tr.step(ft.ReplaceStep(at, at, ft.Slice(ft.Fragment([node]), 0, 0)));
        after = caret + node.nodeSize;
      } else {
        final left = block.copy(ft.Fragment.empty);
        final right = pos.parentOffset == block.content.size
            ? doc.schema.node('paragraph')
            : left;
        tr.step(
          ft.ReplaceStep(
            caret,
            caret,
            ft.Slice(ft.Fragment([left, node, right]), 1, 1),
          ),
        );
        after = caret + node.nodeSize + 2;
      }
      if (s.selection.head == caret) {
        tr.setSelection(ft.TextSelection(after));
      } else {
        tr.setMeta('reveal', false);
      }
      tr.setMeta('photoInsertion', true);
      editor.apply(tr);
      position = after;
    } else {
      editor.setSelection(
        block.isTextblock ? ft.TextSelection(caret) : ft.GapSelection(caret),
        reveal: false,
      );
      final tr = editor.exec('insertAtomBlock', {'type': type, 'attrs': attrs});
      position = tr.selection.head;
      if (s.selection.head != caret) {
        editor.setSelection(s.selection.map(tr.doc, tr.mapping), reveal: false);
      }
    }
  }
}
