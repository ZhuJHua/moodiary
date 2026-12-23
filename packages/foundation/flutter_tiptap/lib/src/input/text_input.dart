part of '../editor.dart';

class _InputWindow {
  const _InputWindow(this.start, this.placeholder);
  final int start;
  final bool placeholder;
}

class _TiptapTextInput with TextInputClient, DeltaTextInputClient {
  _TiptapTextInput(this.owner);
  static const _sentinel = '\u200b';
  static const _floatingDrainDuration = Duration(milliseconds: 150);
  static const _floatingScrollZone = 28.0;
  static const _floatingCursorPadding = EdgeInsets.symmetric(
    horizontal: 0.75,
    vertical: 1.5,
  );
  final TiptapEditorState owner;
  TextInputConnection? _connection;
  (String?, double, FontWeight?, TextDirection, TextAlign)? _lastStyle;
  TextEditingValue _value = TextEditingValue.empty;
  TextEditingValue? _platformValue;
  // Native text before the platform acknowledges an input rule's rewrite.
  TextEditingValue? _rulePlatformValue;
  // Undoing a wrap restores a selection where the IME still sees one caret.
  ({TextEditingValue native, m.EditorState restored})? _restoredPlatformRange;
  _InputWindow? _window;
  bool _applying = false, _freshComposition = false;
  int _serial = 0;
  int? _composition;
  List<m.Mark>? _compositionMarks;
  int? _batchDocumentOffset;
  int? _selectedToInBatch;
  m.Selection? _selectionAtBatchStart;
  Offset? _floatingOrigin, _floatingPreviousOffset;
  ({m.Selection selection, m.Node document})? _floatingTarget;
  Timer? _floatingDrainTimer, _floatingAutoScroll;
  double? _floatingScrollOffset;
  m.Selection? _floatingSelection;
  m.Node? _floatingDoc;
  bool get _floatingDragging => _floatingPreviousOffset != null;
  bool get _hasFloatingState =>
      _floatingDragging || _floatingDrainTimer != null;
  int? get _activeComposition =>
      controller.composing._hasMarkedText ? _composition : null;

  TiptapController get controller => owner.widget.controller;
  bool get attached => _connection?.attached == true;
  @override
  TextEditingValue get currentTextEditingValue => _value;
  @override
  AutofillScope? get currentAutofillScope => null;

  void open() {
    if (owner.widget.readOnly ||
        !owner.widget.keyboardEnabled ||
        !owner._focusNode.hasPrimaryFocus) {
      return;
    }
    synchronize();
    if (!attached) {
      _lastStyle = null;
      _connection = TextInput.attach(
        this,
        TextInputConfiguration(
          viewId: View.of(owner.context).viewId,
          inputType: TextInputType.multiline,
          inputAction: TextInputAction.newline,
          allowedMimeTypes: const [
            'image/png',
            'image/jpeg',
            'image/webp',
            'image/gif',
          ],
          enableDeltaModel: true,
          textCapitalization: TextCapitalization.sentences,
          keyboardAppearance: owner.widget.style.keyboardAppearance,
        ),
      );
      _connection!.setEditingState(_value);
      _platformValue = _value;
    }
    _connection!.show();
    owner._scheduleGeometry();
  }

  @override
  void insertContent(KeyboardInsertedContent content) {
    if (!owner.widget.readOnly && content.mimeType.startsWith('image/')) {
      unawaited(owner.pasteImage(content));
    }
  }

  void close({bool commit = true}) {
    _clearFloatingCursor();
    if (commit) {
      finishComposition();
    } else {
      cancelComposition();
    }
    _connection?.close();
    _connection = null;
    _platformValue = null;
    _rulePlatformValue = null;
    _restoredPlatformRange = null;
  }

  void _clearCompositionState() {
    _composition = null;
    _compositionMarks = null;
    _freshComposition = false;
  }

  void cancelComposition() {
    _restoredPlatformRange = null;
    _rulePlatformValue = null;
    _clearCompositionState();
  }

  /// Commits the composition and returns how the commit moved document
  /// positions.
  m.Mapping? finishComposition() {
    if (_composition == null) return null;
    final applying = _applying;
    _applying = true;
    final marked = controller.composing;
    final commit = controller.exec('commitComposition', {
      'composition': _composition,
      if (marked._hasMarkedText) 'marked': (from: marked.start, to: marked.end),
    });
    controller._setComposing(TextRange.empty);
    _clearCompositionState();
    _value = _value.copyWith(composing: TextRange.empty);
    _applying = applying;
    if (!applying) synchronize();
    return commit.mapping;
  }

  void synchronize() {
    if (!controller.state.canUndoInputRule) _rulePlatformValue = null;
    if (_applying && _window != null) return;
    if (!identical(_restoredPlatformRange?.restored, controller.state)) {
      _restoredPlatformRange = null;
    }
    _readWindow();
    if (attached && !_sameEditingState(_value, _platformValue)) {
      _connection!.setEditingState(_value);
      _platformValue = _value;
    }
  }

  void _readWindow() {
    final state = controller.state,
        selection = state.selection,
        doc = state.doc;
    final head = doc.resolve(selection.head),
        anchor = doc.resolve(selection.anchor);
    if (selection is! m.TextSelection ||
        !head.parent.isTextblock ||
        !anchor.parent.isTextblock ||
        head.start() != anchor.start()) {
      _window = _InputWindow(selection.from, true);
      _value = TextEditingValue(
        text: '$_sentinel\ufffc',
        selection: TextSelection(
          baseOffset: selection.anchor <= selection.head ? 1 : 2,
          extentOffset: selection.anchor <= selection.head ? 2 : 1,
        ),
      );
    } else {
      final text = head.parent.content.inlineText(breaks: true);
      final start = head.start(), composing = controller.composing;
      _window = _InputWindow(start, false);
      final comp =
          composing.isValid &&
              composing.start >= start &&
              composing.end <= start + text.length
          ? TextRange(
              start: composing.start - start + 1,
              end: composing.end - start + 1,
            )
          : TextRange.empty;
      _value = TextEditingValue(
        text: '$_sentinel$text',
        selection: TextSelection(
          baseOffset: (selection.anchor - start + 1).clamp(1, text.length + 1),
          extentOffset: (selection.head - start + 1).clamp(1, text.length + 1),
        ),
        composing: comp,
      );
    }
  }

  // A collapsed composing range and TextRange.empty both mean no marked text.
  bool _sameEditingState(TextEditingValue a, TextEditingValue? b) =>
      b != null &&
      a.text == b.text &&
      a.selection.baseOffset == b.selection.baseOffset &&
      a.selection.extentOffset == b.selection.extentOffset &&
      (a.composing == b.composing ||
          (!a.composing._hasMarkedText && !b.composing._hasMarkedText));

  ({int prefix, int suffix}) _commonAffixes(String a, String b) {
    var prefix = 0, suffix = 0;
    while (prefix < a.length &&
        prefix < b.length &&
        a.codeUnitAt(prefix) == b.codeUnitAt(prefix)) {
      prefix++;
    }
    while (suffix < a.length - prefix &&
        suffix < b.length - prefix &&
        a.codeUnitAt(a.length - suffix - 1) ==
            b.codeUnitAt(b.length - suffix - 1)) {
      suffix++;
    }
    return (prefix: prefix, suffix: suffix);
  }

  // Native deltas can refer to the state before an outbound setEditingState.
  int _rebaseOffset(String before, String after, int offset) {
    if (offset < 0 || before == after) return offset;
    final (:prefix, :suffix) = _commonAffixes(before, after);
    final oldEnd = before.length - suffix, newEnd = after.length - suffix;
    if (offset < prefix) return offset;
    if (offset > oldEnd) return offset + after.length - before.length;
    return newEnd;
  }

  @override
  void updateEditingValueWithDeltas(List<TextEditingDelta> textEditingDeltas) {
    _applyDeltas(textEditingDeltas, fromPlatform: true);
  }

  void deleteFromKey({required bool backward}) {
    final selection = _value.selection;
    if (!selection.isValid) return;
    var from = selection.start, to = selection.end;
    if (selection.isCollapsed) {
      if (backward && from > 0) {
        from -= m.graphemeBefore(_value.text, from).length;
      } else if (!backward && to < _value.text.length) {
        to += m.graphemeAfter(_value.text, to).length;
      }
    }
    if (from == to || controller.state.selection is m.GapSelection) {
      // Forward Delete at the window edge can join the following block.
      finishComposition();
      controller.exec(backward ? 'deleteBackward' : 'deleteForward');
      return;
    }
    final range = TextRange(start: from, end: to);
    final next = _value.replaced(range, '');
    _applyDeltas([
      TextEditingDeltaDeletion(
        oldText: _value.text,
        deletedRange: range,
        selection: next.selection,
        composing: next.composing,
      ),
    ], fromPlatform: false);
  }

  void insertNewline() {
    finishComposition();
    final selection = _value.selection;
    if (!selection.isValid) return;
    _applyDeltas([
      TextEditingDeltaReplacement(
        oldText: _value.text,
        replacedRange: TextRange(start: selection.start, end: selection.end),
        replacementText: '\n',
        selection: TextSelection.collapsed(offset: selection.start + 1),
        composing: TextRange.empty,
      ),
    ], fromPlatform: false);
  }

  bool _isPureSelectionDeltaBatch(List<TextEditingDelta> deltas) {
    final composing = _value.composing;
    final hasMarkedText = composing._hasMarkedText;
    return deltas.isNotEmpty &&
        deltas.every(
          (d) =>
              d is TextEditingDeltaNonTextUpdate &&
              (hasMarkedText
                  ? d.oldText == _value.text && d.composing == composing
                  : !d.composing._hasMarkedText),
        );
  }

  // macOS replaces all marked text but reports only its selected clause.
  // https://github.com/flutter/flutter/issues/153065
  TextEditingDelta _repairMarkedDelta(TextEditingDelta delta) {
    final native = _platformValue;
    if (defaultTargetPlatform != TargetPlatform.macOS ||
        native == null ||
        delta.oldText != native.text ||
        !native.composing._hasMarkedText ||
        native.selection.isCollapsed ||
        delta.composing.start != native.composing.start) {
      return delta;
    }
    final clause = native.selection, reported = delta.apply(native).text;
    final end = clause.end + reported.length - native.text.length;
    if (end - clause.start != delta.composing.end - delta.composing.start) {
      return delta;
    }
    return TextEditingDelta.fromJSON({
      'oldText': native.text,
      'deltaStart': native.composing.start,
      'deltaEnd': native.composing.end,
      'deltaText': reported.substring(clause.start, end),
      'selectionBase': delta.selection.baseOffset,
      'selectionExtent': delta.selection.extentOffset,
      'composingBase': delta.composing.start,
      'composingExtent': delta.composing.end,
    });
  }

  void _applyDeltas(
    List<TextEditingDelta> textEditingDeltas, {
    required bool fromPlatform,
  }) {
    if (owner.widget.readOnly ||
        !owner.widget.keyboardEnabled ||
        !owner._focusNode.hasPrimaryFocus) {
      return;
    }
    if (defaultTargetPlatform == TargetPlatform.iOS &&
        fromPlatform &&
        _hasFloatingState) {
      if (_isPureSelectionDeltaBatch(textEditingDeltas)) {
        final last = textEditingDeltas.last as TextEditingDeltaNonTextUpdate;
        final nativeNext = last.apply(TextEditingValue(text: last.oldText));
        if (_floatingDragging) {
          // Record drifted native state so a no-move End still resyncs UIKit.
          _platformValue = nativeNext;
        } else if (last.oldText == _value.text && last.selection.isValid) {
          // Same-text drift after End: push the committed caret back. Drop
          // stale packets from another paragraph.
          _platformValue = nativeNext;
          synchronize();
        }
        return;
      }
      _clearFloatingCursor();
    }
    // Keep application synchronous so desktop commands see every earlier delta.
    _applying = true;
    _batchDocumentOffset = null;
    _selectedToInBatch = null;
    _selectionAtBatchStart = controller.state.selection;
    TextEditingValue? lastNativeNext;
    try {
      for (var i = 0; i < textEditingDeltas.length; i++) {
        final delta = fromPlatform
            ? _repairMarkedDelta(textEditingDeltas[i])
            : textEditingDeltas[i];
        final nativeNext = delta.apply(TextEditingValue(text: delta.oldText));
        if (fromPlatform) _platformValue = lastNativeNext = nativeNext;
        if (!fromPlatform || delta.oldText == _value.text) {
          _rulePlatformValue = null;
          _restoredPlatformRange = null;
        }
        final backspace = _selectsBackspace(
          delta,
          textEditingDeltas.elementAtOrNull(i + 1),
        );
        final pending = _restoredPlatformRange;
        if (pending != null && backspace) continue;
        _restoredPlatformRange = null;
        int? from, to;
        var text = '';
        switch (delta) {
          case TextEditingDeltaInsertion():
            from = to = delta.insertionOffset;
            text = delta.textInserted;
          case TextEditingDeltaDeletion():
            from = delta.deletedRange.start;
            to = delta.deletedRange.end;
          case TextEditingDeltaReplacement():
            from = delta.replacedRange.start;
            to = delta.replacedRange.end;
            text = delta.replacementText;
          case TextEditingDeltaNonTextUpdate():
            break;
        }
        if (pending != null &&
            delta.oldText == pending.native.text &&
            from != null &&
            to != null) {
          _editRestoredRange(pending.native, nativeNext, from, to, text);
          continue;
        }
        // Recognize a delayed Backspace in native coordinates, before rebasing.
        if (text.isEmpty &&
            from != null &&
            to != null &&
            _isRuleBackspace(delta.oldText, from, to)) {
          _rulePlatformValue = null;
          _undoRule(nativeNext);
          continue;
        }
        var next = nativeNext;
        if (delta.oldText != _value.text) {
          final before = _value.text;
          if (from != null && to != null) {
            final insertion = from == to;
            from = _rebaseOffset(delta.oldText, before, from);
            to = insertion
                ? from
                : math.max(from, _rebaseOffset(delta.oldText, before, to));
          }
          final rebased = from == null
              ? before
              : before.replaceRange(from, to!, text);
          int position(int offset) =>
              _rebaseOffset(nativeNext.text, rebased, offset);
          next = _mapEditingValue(nativeNext, rebased, position);
        }
        _process(next, from, to, text, backspace: backspace);
      }
    } finally {
      _applying = false;
      _batchDocumentOffset = null;
    }
    _rulePlatformValue = controller.state.canUndoInputRule
        ? lastNativeNext
        : null;
    synchronize();
    owner._scheduleGeometry(reveal: true);
  }

  void _editRestoredRange(
    TextEditingValue native,
    TextEditingValue next,
    int from,
    int to,
    String text,
  ) {
    final caret = native.selection.extentOffset;
    if (text.isEmpty && _isBackspace(native.text, from, to, caret)) {
      controller.exec('deleteBackward');
      controller._setComposing(TextRange.empty);
      _value = next;
      _batchDocumentOffset =
          controller.state.selection.head - next.selection.extentOffset;
      return;
    }

    // Insertion at the gap replaces the selection, a backward one included.
    final range = _value.selection;
    final insertion = from == caret && to == caret;
    final suffixShift = range.end - caret;
    final start = insertion
        ? range.start
        : from < caret
        ? from
        : from + suffixShift;
    final end = insertion || to > caret ? to + suffixShift : to;
    final rebased = _value.text.replaceRange(start, end, text);
    int mapped(int offset) => offset < from
        ? offset
        : (offset + start - from).clamp(0, rebased.length);
    _process(_mapEditingValue(next, rebased, mapped), start, end, text);
  }

  TextEditingValue _mapEditingValue(
    TextEditingValue native,
    String text,
    int Function(int) position,
  ) => TextEditingValue(
    text: text,
    selection: native.selection.copyWith(
      baseOffset: position(native.selection.baseOffset),
      extentOffset: position(native.selection.extentOffset),
    ),
    composing: native.composing.isValid
        ? TextRange(
            start: position(native.composing.start),
            end: position(native.composing.end),
          )
        : TextRange.empty,
  );

  void _undoRule(TextEditingValue native) {
    controller.exec('undoInputRule');
    controller._setComposing(TextRange.empty);
    final state = controller.state;
    if (!state.selection.empty &&
        native.selection.isCollapsed &&
        native.selection.isValid) {
      _restoredPlatformRange = (native: native, restored: state);
      _readWindow();
      _batchDocumentOffset = null;
    } else {
      _value = native;
      _batchDocumentOffset = state.selection.to - native.selection.extentOffset;
    }
  }

  bool _isBackspace(String text, int start, int end, int caret) =>
      start < end &&
      end == caret &&
      m.graphemeBefore(text, end).length == end - start;

  bool _isRuleBackspace(String oldText, int start, int end) {
    final rule = _rulePlatformValue;
    return rule != null &&
        controller.state.canUndoInputRule &&
        oldText == rule.text &&
        _isBackspace(oldText, start, end, rule.selection.extentOffset);
  }

  // iOS Backspace selects the grapheme before the caret, then deletes it in the
  // same batch. Treating that as a select-all would clear the document. The
  // editor's caret decides, because _value may be stale.
  bool _selectsBackspace(TextEditingDelta delta, TextEditingDelta? next) {
    if (delta is! TextEditingDeltaNonTextUpdate ||
        next is! TextEditingDeltaDeletion ||
        next.oldText != delta.oldText ||
        _window?.placeholder != false ||
        delta.composing._hasMarkedText) {
      return false;
    }
    final range = next.deletedRange, selection = controller.state.selection;
    if (delta.selection.start != range.start ||
        delta.selection.end != range.end) {
      return false;
    }
    if (delta.oldText != _value.text) {
      final pending = _restoredPlatformRange?.native;
      return pending != null &&
              pending.text == delta.oldText &&
              _isBackspace(
                delta.oldText,
                range.start,
                range.end,
                pending.selection.extentOffset,
              ) ||
          _isRuleBackspace(delta.oldText, range.start, range.end);
    }
    final end = _batchDocumentOffset == null
        ? _window!.start + range.end - 1
        : (range.end + _batchDocumentOffset!).clamp(
            0,
            controller.state.doc.content.size,
          );
    return m.graphemeBefore(_value.text, range.end).length ==
            range.end - range.start &&
        selection is m.TextSelection &&
        selection.empty &&
        selection.head == end;
  }

  void _syncSelection(m.EditorState temporary) {
    final state = controller.state;
    if (temporary.selection != state.selection ||
        !listEquals(temporary.storedMarks, state.storedMarks)) {
      controller.apply(
        state.tr
            .setSelection(temporary.selection)
            .setStoredMarks(temporary.storedMarks),
      );
    }
  }

  void _process(
    TextEditingValue next,
    int? from,
    int? to,
    String text, {
    bool backspace = false,
  }) {
    if (_window == null) synchronize();
    var window = _window!;
    if (from == null && !backspace && next.selection.baseOffset == 0) {
      _selectedToInBatch = next.selection.extentOffset;
    }
    // Android's select-all spans the editable, sentinel included.
    if (from == null &&
        !backspace &&
        next.selection.baseOffset == 0 &&
        next.selection.extentOffset == next.text.length &&
        (defaultTargetPlatform != TargetPlatform.iOS || next.text.length > 1)) {
      finishComposition();
      controller.exec('selectAll');
      _value = next;
      return;
    }
    if (from == 0 &&
        to == _value.text.length &&
        !window.placeholder &&
        controller.state.selection is m.AllSelection) {
      controller.exec('selectAll');
      window = const _InputWindow(0, true);
    }
    final wasComposing = _value.composing._hasMarkedText;
    final composing = next.composing._hasMarkedText;
    if (defaultTargetPlatform == TargetPlatform.iOS &&
        wasComposing &&
        (text == '\n' || text == '\r' || text == '\r\n')) {
      // UIKit may report Return as replacing the marked range with a newline.
      finishComposition();
      _value = next;
      _batchDocumentOffset =
          controller.state.selection.head - next.selection.extentOffset;
      return;
    }
    int docOffset(int offset, {bool end = false}) =>
        (_batchDocumentOffset != null
                ? offset + _batchDocumentOffset!
                : window.placeholder
                ? (end
                      ? controller.state.selection.to
                      : controller.state.selection.from)
                : window.start + math.max<int>(0, offset - 1))
            .clamp(0, controller.state.doc.content.size);

    if (composing && _composition == null) {
      _composition = ++_serial;
      _freshComposition = true;
      // Reconversion of earlier text must use the marks there, not at the caret.
      final state = controller.state;
      _compositionMarks =
          from != null &&
              to != null &&
              (state.selection is m.GapSelection ||
                  !window.placeholder && state.selection is m.TextSelection) &&
              state.selection.empty &&
              docOffset(from) == state.selection.from &&
              docOffset(to) == state.selection.to &&
              docOffset(next.composing.start) == state.selection.from
          ? state.storedMarks
          : null;
    }
    var base = window.start, structural = false, rule = false;
    if (from != null && to != null) {
      // An IME's "clear" selects from the sentinel, then deletes in one batch.
      if (from == 0 &&
          to > 0 &&
          to == _selectedToInBatch &&
          text.isEmpty &&
          controller.state.selection is! m.AllSelection) {
        final selection = _selectionAtBatchStart!;
        controller.exec('deleteBefore', {
          'position': !window.placeholder
              ? window.start + to - 1
              : to <= 1
              ? selection.from
              : selection.to,
        });
        structural = true;
      } else if (text.isEmpty &&
          from < to &&
          !window.placeholder &&
          controller.state.canUndoInputRule &&
          docOffset(to, end: true) == controller.state.selection.head) {
        _undoRule(next);
        return;
      } else if (from == 0 && to == 1 && text.isEmpty && !window.placeholder) {
        controller.exec('deleteBackward');
        structural = true;
      } else if (text.isEmpty &&
          from < to &&
          window.placeholder &&
          controller.state.selection is m.GapSelection) {
        controller.exec('deleteBackward');
        structural = true;
      } else {
        final a = docOffset(from), b = docOffset(to, end: true);
        final state = controller.state;
        final same = a == state.selection.from && b == state.selection.to;
        final wrapSelection =
            same &&
            !state.selection.empty &&
            state.selection is m.TextSelection &&
            !composing &&
            !wasComposing;
        final currentMarks = same ? state.storedMarks : null;
        final preservedMarks =
            _composition != null && (composing || wasComposing)
            ? _compositionMarks ?? currentMarks
            : currentMarks;
        final temporary = wrapSelection
            ? state
            : state.apply(
                state.tr
                    .setSelection(
                      window.placeholder &&
                              (state.selection is m.NodeSelection ||
                                  state.selection is m.GapSelection)
                          ? state.selection
                          : m.TextSelection(a, b),
                    )
                    .setStoredMarks(preservedMarks),
              );
        if (text == '\t' && !composing) {
          final tab = controller.commands.execute(temporary, 'tab');
          if (tab.docChanged || tab.selectionSet) {
            controller.apply(tab);
            structural = true;
          } else {
            owner._perform('tab');
            structural = true;
          }
        } else if (text.length > 1 &&
            !composing &&
            !wasComposing &&
            controller._isCopied(text)) {
          // The iOS menu's Paste inserts only the clipboard's plain text.
          _syncSelection(temporary);
          controller._pasteCopied(text);
          structural = true;
        } else if (text == '\n' || text == '\r' || text == '\r\n') {
          controller.apply(
            controller.commands.execute(temporary, 'splitBlock'),
          );
          structural = true;
        } else if (text.contains('\n') || text.contains('\r')) {
          _syncSelection(temporary);
          controller.insertCommittedLines(text, owner.widget.onPasteText);
          structural = true;
        } else {
          final tr = controller.commands.execute(temporary, 'insertText', {
            'text': text,
            'wrapSelection': wrapSelection,
            'committed': text.isNotEmpty && !composing && !wasComposing,
            'composition': _composition,
          });
          if (_freshComposition) {
            tr.setMeta('closeHistory', true);
            _freshComposition = false;
          }
          controller.apply(tr);
          rule = tr.metadata['inputRule'] == true;
          if (window.placeholder) {
            base = controller.state.selection.head - text.length;
          }
        }
      }
    }
    _value = next;
    if (!structural && !rule && !backspace) {
      final length = controller.state.doc.content.size;
      int position(int offset) {
        if (_batchDocumentOffset != null) {
          return (offset + _batchDocumentOffset!).clamp(0, length);
        }
        if (window.placeholder && from == null) {
          return offset <= 1
              ? controller.state.selection.from
              : controller.state.selection.to;
        }
        return (base + math.max<int>(0, offset - 1)).clamp(0, length);
      }

      if (next.selection.isValid) {
        final selection = m.TextSelection(
          position(next.selection.baseOffset),
          position(next.selection.extentOffset),
        );
        if (selection != controller.state.selection) {
          final tr = controller.state.tr.setSelection(selection)
            ..setMeta('composition', _composition);
          if (composing && _composition != null && _compositionMarks != null) {
            tr.setStoredMarks(_compositionMarks);
          }
          controller.apply(tr);
        }
      }
      controller._setComposing(
        composing
            ? TextRange(
                start: position(next.composing.start),
                end: position(next.composing.end),
              )
            : TextRange.empty,
      );
    } else {
      controller._setComposing(TextRange.empty);
    }
    if (wasComposing && !composing) {
      final committed = controller.exec('commitComposition', {
        'composition': _composition,
      });
      rule = rule || committed.metadata['inputRule'] == true;
      _clearCompositionState();
      controller._setComposing(TextRange.empty);
    }
    if (rule || (from != null && (window.placeholder || structural))) {
      _batchDocumentOffset =
          controller.state.selection.to - next.selection.extentOffset;
      _window = _InputWindow(base, false);
    }
  }

  @override
  void updateEditingValue(TextEditingValue value) {
    final (:prefix, :suffix) = _commonAffixes(value.text, _value.text);
    updateEditingValueWithDeltas([
      TextEditingDeltaReplacement(
        oldText: _value.text,
        replacedRange: TextRange(
          start: prefix,
          end: _value.text.length - suffix,
        ),
        replacementText: value.text.substring(
          prefix,
          value.text.length - suffix,
        ),
        selection: value.selection,
        composing: value.composing,
      ),
    ]);
  }

  void updateGeometry() {
    final render = owner._render;
    if (!attached || render == null || !render.attached || !render.hasSize) {
      return;
    }
    final style = owner.widget.style,
        caret = render._caretForInput(controller.state.selection.head);
    _connection!.setEditableSizeAndTransform(
      render.size,
      render.getTransformTo(null),
    );
    _connection!.setCaretRect(caret);
    final composing = controller.composing;
    final rects = composing._hasMarkedText
        ? render.selectionRects(composing.start, composing.end)
        : <Rect>[];
    _connection!.setComposingRect(
      rects.isEmpty ? caret : rects.reduce((a, b) => a.expandToInclude(b)),
    );
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      _connection!.setSelectionRects([
        SelectionRect(position: _value.selection.extentOffset, bounds: caret),
      ]);
    }
    final node = controller.state.doc
        .resolve(controller.state.selection.head)
        .parent;
    final base = style.forBlock(node);
    final nextStyle = (
      base.fontFamily,
      base.fontSize ?? 17.0,
      base.fontWeight,
      style.textDirection,
      style.textAlign,
    );
    if (nextStyle == _lastStyle) return;
    _lastStyle = nextStyle;
    _connection!.updateStyle(
      TextInputStyle(
        fontFamily: base.fontFamily,
        fontSize: base.fontSize ?? 17,
        fontWeight: base.fontWeight,
        textDirection: style.textDirection,
        textAlign: style.textAlign,
      ),
    );
  }

  @override
  void performAction(TextInputAction action) {
    if (owner.widget.readOnly) return;
    if (action == TextInputAction.newline) {
      // Android's IME_ACTION_NONE inserts nothing; Apple also sends a delta.
      if (defaultTargetPlatform == TargetPlatform.android) insertNewline();
      return;
    }
    finishComposition();
    if (action == TextInputAction.next || action == TextInputAction.previous) {
      owner._perform(action == TextInputAction.next ? 'tab' : 'shiftTab');
    } else if (action == TextInputAction.done) {
      owner._focusNode.unfocus();
    }
  }

  @override
  void performPrivateCommand(String action, Map<String, dynamic> data) {}

  void _stopFloatingAutoScroll() {
    _floatingAutoScroll?.cancel();
    _floatingAutoScroll = null;
  }

  void _clearFloatingDrain() {
    _floatingDrainTimer = null;
    _floatingSelection = null;
    _floatingDoc = null;
  }

  void _clearFloatingCursor() {
    _floatingDrainTimer?.cancel();
    _floatingDrainTimer = null;
    _stopFloatingAutoScroll();
    _floatingOrigin = null;
    _floatingPreviousOffset = null;
    _floatingTarget = null;
    _floatingSelection = null;
    _floatingDoc = null;
    _floatingScrollOffset = null;
    owner._caret.clearFloating();
  }

  Rect _boundFloatingRect(Rect rect, Rect bounds) => Rect.fromLTWH(
    rect.left.clamp(
      bounds.left,
      math.max(bounds.left, bounds.right - rect.width),
    ),
    rect.top.clamp(
      bounds.top,
      math.max(bounds.top, bounds.bottom - rect.height),
    ),
    rect.width,
    rect.height,
  );

  m.Selection _resolveFloatingSelection(
    _RenderEditorViewport render,
    Offset hitPoint,
  ) {
    final doc = controller.state.doc;
    final position = render.positionForOffset(hitPoint);
    final resolved = doc.resolve(position);
    if (!resolved.parent.isTextblock) {
      final atom = resolved.nodeAfter;
      if (atom != null && atom.isLeaf) {
        final rect = render.rowRect(position);
        final before = hitPoint.dy < rect.center.dy;
        return m.Selection.beside(
          doc,
          before ? position : position + atom.nodeSize,
          bias: before ? -1 : 1,
        );
      }
    }
    return m.Selection.near(doc, position);
  }

  void _updateFloatingAt(_RenderEditorViewport render, Rect rect, Rect bounds) {
    // Discard movement beyond the edges so reversing moves inward at once.
    final bounded = _boundFloatingRect(rect, bounds);
    final hitPoint = bounded.center;
    final targetSelection = _resolveFloatingSelection(render, hitPoint);
    var floating = bounded;
    if (targetSelection is m.TextSelection) {
      final targetRect = render._targetCaretRect(targetSelection);
      floating = _boundFloatingRect(
        Rect.fromCenter(
          center: hitPoint,
          width: targetRect.width + _floatingCursorPadding.horizontal,
          height: targetRect.height + _floatingCursorPadding.vertical,
        ),
        bounds,
      );
    }
    _floatingScrollOffset = render.scrollOffset;
    _floatingTarget = (
      selection: targetSelection,
      document: controller.state.doc,
    );
    owner._caret.setFloating(floating);
  }

  double _floatingScrollSpeed(Rect rect, Rect bounds) {
    final zone = math.min(_floatingScrollZone, bounds.height / 3);
    if (zone <= 0 || rect.height >= bounds.height) return 0;
    final topGap = rect.top - bounds.top,
        bottomGap = bounds.bottom - rect.bottom;
    if (topGap < zone && topGap <= bottomGap) {
      return -(zone - topGap) / 2;
    }
    if (bottomGap < zone) {
      return (zone - bottomGap) / 2;
    }
    return 0;
  }

  double? _nextFloatingScrollOffset() {
    final render = owner._render, rect = owner._caret.floatingRect;
    final scroll = owner._scroll;
    if (!_floatingDragging ||
        _activeComposition != null ||
        !owner.mounted ||
        !scroll.hasClients ||
        !scroll.position.hasContentDimensions ||
        render == null ||
        !render.attached ||
        !render.hasSize ||
        rect == null) {
      return null;
    }
    final speed = _floatingScrollSpeed(rect, owner._floatingBounds(render));
    if (speed == 0) return null;
    final position = scroll.position;
    if (speed < 0
        ? scroll.offset <= position.minScrollExtent
        : scroll.offset >= position.maxScrollExtent) {
      return null;
    }
    return (scroll.offset + speed).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
  }

  void _syncFloatingAutoScroll(double dy) {
    final next = _nextFloatingScrollOffset();
    if (next == null) {
      _stopFloatingAutoScroll();
      return;
    }
    if (_floatingAutoScroll == null &&
        (next - owner._scroll.offset) * dy <= 0) {
      return;
    }
    _floatingAutoScroll ??= Timer.periodic(const Duration(milliseconds: 16), (
      _,
    ) {
      final target = _nextFloatingScrollOffset();
      if (target == null) {
        _stopFloatingAutoScroll();
        return;
      }
      owner._scroll.jumpTo(target);
    });
  }

  void _syncFloatingAfterScroll(_RenderEditorViewport render) {
    if (!_floatingDragging || render.scrollOffset == _floatingScrollOffset) {
      return;
    }
    final rect = owner._caret.floatingRect;
    if (rect == null) return;
    _updateFloatingAt(render, rect, owner._floatingBounds(render));
  }

  @override
  void updateFloatingCursor(RawFloatingCursorPoint point) {
    final isiOS = defaultTargetPlatform == TargetPlatform.iOS;
    final render = owner._render, geometry = owner.geometry;
    if (geometry == null ||
        render == null ||
        !render.attached ||
        owner.widget.readOnly) {
      if (isiOS) _clearFloatingCursor();
      return;
    }
    if (point.state == FloatingCursorDragState.Start) {
      if (isiOS) {
        if (!owner._foreground || !owner._tickerEnabled) {
          _clearFloatingCursor();
          return;
        }
        _clearFloatingCursor();
        if (_activeComposition == null) finishComposition();
        owner._hideContextMenu();
        owner._tapMenuTimer?.cancel();
        owner._tapMenuTimer = null;
        owner._hideCaretHandle();
        var selection = controller.state.selection;
        final doc = controller.state.doc;
        var normalized = selection;
        if (normalized is m.TextSelection && !normalized.empty) {
          normalized = m.TextSelection(normalized.head);
        } else if (normalized is m.AllSelection) {
          normalized = m.Selection.near(doc, normalized.to, bias: -1);
        }
        if (normalized is m.NodeSelection) {
          normalized = m.Selection.beside(doc, normalized.to);
        }
        if (normalized != selection && _activeComposition == null) {
          owner._selectSelection(normalized);
        }
        owner._reveal = false;
        owner._revealSnaps = false;
        if (owner._revealTarget != null && owner._scroll.hasClients) {
          owner._revealTarget = null;
          owner._scroll.jumpTo(owner._scroll.offset);
        }
        selection = controller.state.selection;
        final currentDoc = controller.state.doc;
        final Rect startCaret;
        if (selection is m.GapSelection) {
          final style = owner.widget.style;
          final height =
              (style.paragraph.fontSize ?? 17) *
              (style.paragraph.height ?? 1.5) *
              style.caretHeightFactor;
          startCaret = Rect.fromCenter(
            center: render._gapCaretRect(selection.head).center,
            width: style.caretWidth,
            height: height,
          );
        } else {
          startCaret = render._targetCaretRect(selection);
        }
        final bounds = owner._floatingBounds(render);
        _floatingOrigin = startCaret.center;
        _floatingPreviousOffset = point.offset ?? Offset.zero;
        _floatingSelection = selection;
        _floatingDoc = currentDoc;
        _floatingScrollOffset = render.scrollOffset;
        _floatingTarget = (selection: selection, document: currentDoc);
        owner._caret.setFloating(
          _boundFloatingRect(
            _floatingCursorPadding.inflateRect(startCaret),
            bounds,
          ),
        );
      } else {
        finishComposition();
        _floatingOrigin = geometry
            .caretRect(controller.state.selection.head)
            .center;
      }
      return;
    }
    if (_floatingOrigin != null &&
        point.state == FloatingCursorDragState.Update) {
      final offset = point.offset ?? Offset.zero;
      if (isiOS) {
        final previousOffset = _floatingPreviousOffset;
        final rect = owner._caret.floatingRect;
        if (previousOffset == null || rect == null) return;
        final delta = offset - previousOffset;
        _floatingPreviousOffset = offset;
        _updateFloatingAt(
          render,
          rect.shift(delta),
          owner._floatingBounds(render),
        );
        _syncFloatingAutoScroll(delta.dy);
      } else {
        owner._selectPosition(
          geometry.positionForOffset(_floatingOrigin! + offset),
        );
      }
      return;
    }
    if (point.state == FloatingCursorDragState.End) {
      if (!isiOS) {
        _floatingOrigin = null;
        return;
      }
      final target = _floatingTarget;
      _stopFloatingAutoScroll();
      _floatingOrigin = null;
      _floatingPreviousOffset = null;
      _floatingTarget = null;
      _floatingScrollOffset = null;
      if (target != null && identical(target.document, controller.state.doc)) {
        final composition = _activeComposition;
        final marked = controller.composing;
        final selection = composition == null
            ? target.selection
            : m.TextSelection(
                target.selection.head.clamp(marked.start, marked.end),
              );
        _floatingSelection = selection;
        _floatingDoc = target.document;
        _floatingDrainTimer?.cancel();
        _floatingDrainTimer = Timer(
          _floatingDrainDuration,
          _clearFloatingDrain,
        );
        if (selection != controller.state.selection) {
          owner._selectSelection(selection, composition: composition);
        } else if (selection != target.selection) {
          owner._scheduleGeometry(reveal: true);
        }
        synchronize();
        if (_floatingDrainTimer != null) {
          final animate = selection is m.TextSelection;
          owner._caret.clearFloating(animate: animate);
          if (!animate) owner._snapCaret = true;
          owner._updateCaret(render);
        }
      } else {
        _clearFloatingCursor();
      }
    }
  }

  @override
  void showAutocorrectionPromptRect(int start, int end) =>
      owner._scheduleGeometry(reveal: true);
  @override
  bool onFocusReceived() {
    owner._focusNode.requestFocus();
    return true;
  }

  @override
  void connectionClosed() {
    _clearFloatingCursor();
    _connection = null;
    finishComposition();
  }

  @override
  void showToolbar() => owner._showContextMenu();
  @override
  void performSelector(String selectorName) =>
      owner._performSelector(selectorName);
}
