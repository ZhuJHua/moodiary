import 'package:freezed_annotation/freezed_annotation.dart';

import 'toolbar_tools.dart';

part 'editor_state.freezed.dart';

enum EditorBlock {
  paragraph,
  heading1,
  heading2,
  heading3,
  heading4,
  heading5,
  heading6,
  blockquote,
  codeBlock;

  int? get headingLevel => switch (this) {
    heading1 => 1,
    heading2 => 2,
    heading3 => 3,
    heading4 => 4,
    heading5 => 5,
    heading6 => 6,
    _ => null,
  };
}

enum EditorList { bullet, ordered, task }

enum EditorPanel { insert, format, block, record, photo }

enum EditorSelectionKind { caret, text, node }

enum EditorMark { bold, italic, underline, strike, code, highlight, link }

enum EditorNodeType { image, video, audio, attachment, horizontalRule }

@freezed
abstract class EditorSelectedNode with _$EditorSelectedNode {
  const factory EditorSelectedNode({
    required EditorNodeType type,
    required Map<String, Object?> attrs,
  }) = _EditorSelectedNode;
}

typedef EditorLinkInfo = ({String href, String text});

typedef EditorDiaryLink = ({String id, String label});

typedef DiaryLinkPreview = ({String text, String date, String? category});

@freezed
abstract class EditorState with _$EditorState {
  const factory EditorState({
    @Default(<EditorMark>{}) Set<EditorMark> marks,
    @Default(EditorBlock.paragraph) EditorBlock block,
    EditorList? list,
    @Default(false) bool canIndent,
    @Default(false) bool canOutdent,
    @Default(false) bool canUndo,
    @Default(false) bool canRedo,
    @Default(EditorSelectionKind.caret) EditorSelectionKind selection,
    EditorSelectedNode? node,
    @Default(false) bool inTable,
    EditorLinkInfo? link,
    EditorDiaryLink? diaryLink,
    @Default('') String selectedText,
    @Default(false) bool contentError,
  }) = _EditorState;

  const EditorState._();

  static const empty = EditorState();

  bool has(EditorMark mark) => marks.contains(mark);

  bool get textSelected => selection == .text;

  bool get inCodeBlock => block == .codeBlock;

  EditorNodeType? get nodeType =>
      selection == .node || selection == .caret && node?.type == .horizontalRule
      ? node?.type
      : null;

  bool isToolActive(ToolbarTool tool) => switch (tool) {
    .bold => has(.bold),
    .italic => has(.italic),
    .underline => has(.underline),
    .strike => has(.strike),
    .highlight => has(.highlight),
    .inlineCode => has(.code),
    .link => link != null,
    .bulletList => list == .bullet,
    .orderedList => list == .ordered,
    .task => list == .task,
    .quote => block == .blockquote,
    .codeBlock => block == .codeBlock,
    _ => false,
  };

  bool isMarkEnabled(EditorMark mark) =>
      !inCodeBlock && (mark == .code || !has(.code));

  bool isToolEnabled(ToolbarTool tool) => switch (tool) {
    .table => !inTable,
    .bold ||
    .italic ||
    .underline ||
    .strike ||
    .highlight ||
    .link => isMarkEnabled(.bold),
    .inlineCode => isMarkEnabled(.code),
    .clearFormat => !inCodeBlock,
    _ => true,
  };
}
