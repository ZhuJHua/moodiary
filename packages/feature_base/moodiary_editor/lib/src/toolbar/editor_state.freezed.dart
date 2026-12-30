// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'editor_state.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$EditorSelectedNode {

 EditorNodeType get type; Map<String, Object?> get attrs;
/// Create a copy of EditorSelectedNode
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$EditorSelectedNodeCopyWith<EditorSelectedNode> get copyWith => _$EditorSelectedNodeCopyWithImpl<EditorSelectedNode>(this as EditorSelectedNode, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as EditorSelectedNode;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is EditorSelectedNode&&(identical(other.type, _this.type) || other.type == _this.type)&&const DeepCollectionEquality().equals(other.attrs, _this.attrs));
}


@override
int get hashCode {
  final _this = this as EditorSelectedNode;
  return Object.hash(runtimeType,_this.type,const DeepCollectionEquality().hash(_this.attrs));
}

@override
String toString() {
  final _this = this as EditorSelectedNode;
  return 'EditorSelectedNode(type: ${_this.type}, attrs: ${_this.attrs})';
}


}

/// @nodoc
abstract mixin class $EditorSelectedNodeCopyWith<$Res>  {
  factory $EditorSelectedNodeCopyWith(EditorSelectedNode value, $Res Function(EditorSelectedNode) _then) = _$EditorSelectedNodeCopyWithImpl;
@useResult
$Res call({
 EditorNodeType type, Map<String, Object?> attrs
});




}
/// @nodoc
class _$EditorSelectedNodeCopyWithImpl<$Res>
    implements $EditorSelectedNodeCopyWith<$Res> {
  _$EditorSelectedNodeCopyWithImpl(this._self, this._then);

  final EditorSelectedNode _self;
  final $Res Function(EditorSelectedNode) _then;

/// Create a copy of EditorSelectedNode
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? type = null,Object? attrs = null,}) {
  return _then(EditorSelectedNode(
type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as EditorNodeType,attrs: null == attrs ? _self.attrs : attrs // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>,
  ));
}

}



/// @nodoc


class _EditorSelectedNode implements EditorSelectedNode {
  const _EditorSelectedNode({required this.type, required  Map<String, Object?> attrs}): _attrs = attrs;
  

@override final  EditorNodeType type;
 final  Map<String, Object?> _attrs;
@override Map<String, Object?> get attrs {
  if (_attrs is EqualUnmodifiableMapView) return _attrs;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_attrs);
}


/// Create a copy of EditorSelectedNode
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$EditorSelectedNodeCopyWith<_EditorSelectedNode> get copyWith => __$EditorSelectedNodeCopyWithImpl<_EditorSelectedNode>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _EditorSelectedNode&&(identical(other.type, type) || other.type == type)&&const DeepCollectionEquality().equals(other.attrs, _attrs));
}


@override
int get hashCode {
    return Object.hash(runtimeType,type,const DeepCollectionEquality().hash(_attrs));
}

@override
String toString() {
    return 'EditorSelectedNode(type: $type, attrs: $attrs)';
}


}

/// @nodoc
abstract mixin class _$EditorSelectedNodeCopyWith<$Res> implements $EditorSelectedNodeCopyWith<$Res> {
  factory _$EditorSelectedNodeCopyWith(_EditorSelectedNode value, $Res Function(_EditorSelectedNode) _then) = __$EditorSelectedNodeCopyWithImpl;
@override @useResult
$Res call({
 EditorNodeType type, Map<String, Object?> attrs
});




}
/// @nodoc
class __$EditorSelectedNodeCopyWithImpl<$Res>
    implements _$EditorSelectedNodeCopyWith<$Res> {
  __$EditorSelectedNodeCopyWithImpl(this._self, this._then);

  final _EditorSelectedNode _self;
  final $Res Function(_EditorSelectedNode) _then;

/// Create a copy of EditorSelectedNode
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? type = null,Object? attrs = null,}) {
  return _then(_EditorSelectedNode(
type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as EditorNodeType,attrs: null == attrs ? _self._attrs : attrs // ignore: cast_nullable_to_non_nullable
as Map<String, Object?>,
  ));
}


}

/// @nodoc
mixin _$EditorState {

 Set<EditorMark> get marks; EditorBlock get block; EditorList? get list; bool get canIndent; bool get canOutdent; bool get canUndo; bool get canRedo; EditorSelectionKind get selection; EditorSelectedNode? get node; bool get inTable; EditorLinkInfo? get link; EditorDiaryLink? get diaryLink; String get selectedText; bool get contentError;
/// Create a copy of EditorState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$EditorStateCopyWith<EditorState> get copyWith => _$EditorStateCopyWithImpl<EditorState>(this as EditorState, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as EditorState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is EditorState&&const DeepCollectionEquality().equals(other.marks, _this.marks)&&(identical(other.block, _this.block) || other.block == _this.block)&&(identical(other.list, _this.list) || other.list == _this.list)&&(identical(other.canIndent, _this.canIndent) || other.canIndent == _this.canIndent)&&(identical(other.canOutdent, _this.canOutdent) || other.canOutdent == _this.canOutdent)&&(identical(other.canUndo, _this.canUndo) || other.canUndo == _this.canUndo)&&(identical(other.canRedo, _this.canRedo) || other.canRedo == _this.canRedo)&&(identical(other.selection, _this.selection) || other.selection == _this.selection)&&(identical(other.node, _this.node) || other.node == _this.node)&&(identical(other.inTable, _this.inTable) || other.inTable == _this.inTable)&&(identical(other.link, _this.link) || other.link == _this.link)&&(identical(other.diaryLink, _this.diaryLink) || other.diaryLink == _this.diaryLink)&&(identical(other.selectedText, _this.selectedText) || other.selectedText == _this.selectedText)&&(identical(other.contentError, _this.contentError) || other.contentError == _this.contentError));
}


@override
int get hashCode {
  final _this = this as EditorState;
  return Object.hash(runtimeType,const DeepCollectionEquality().hash(_this.marks),_this.block,_this.list,_this.canIndent,_this.canOutdent,_this.canUndo,_this.canRedo,_this.selection,_this.node,_this.inTable,_this.link,_this.diaryLink,_this.selectedText,_this.contentError);
}

@override
String toString() {
  final _this = this as EditorState;
  return 'EditorState(marks: ${_this.marks}, block: ${_this.block}, list: ${_this.list}, canIndent: ${_this.canIndent}, canOutdent: ${_this.canOutdent}, canUndo: ${_this.canUndo}, canRedo: ${_this.canRedo}, selection: ${_this.selection}, node: ${_this.node}, inTable: ${_this.inTable}, link: ${_this.link}, diaryLink: ${_this.diaryLink}, selectedText: ${_this.selectedText}, contentError: ${_this.contentError})';
}


}

/// @nodoc
abstract mixin class $EditorStateCopyWith<$Res>  {
  factory $EditorStateCopyWith(EditorState value, $Res Function(EditorState) _then) = _$EditorStateCopyWithImpl;
@useResult
$Res call({
 Set<EditorMark> marks, EditorBlock block, EditorList? list, bool canIndent, bool canOutdent, bool canUndo, bool canRedo, EditorSelectionKind selection, EditorSelectedNode? node, bool inTable, EditorLinkInfo? link, EditorDiaryLink? diaryLink, String selectedText, bool contentError
});


$EditorSelectedNodeCopyWith<$Res>? get node;

}
/// @nodoc
class _$EditorStateCopyWithImpl<$Res>
    implements $EditorStateCopyWith<$Res> {
  _$EditorStateCopyWithImpl(this._self, this._then);

  final EditorState _self;
  final $Res Function(EditorState) _then;

/// Create a copy of EditorState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? marks = null,Object? block = null,Object? list = freezed,Object? canIndent = null,Object? canOutdent = null,Object? canUndo = null,Object? canRedo = null,Object? selection = null,Object? node = freezed,Object? inTable = null,Object? link = freezed,Object? diaryLink = freezed,Object? selectedText = null,Object? contentError = null,}) {
  return _then(EditorState(
marks: null == marks ? _self.marks : marks // ignore: cast_nullable_to_non_nullable
as Set<EditorMark>,block: null == block ? _self.block : block // ignore: cast_nullable_to_non_nullable
as EditorBlock,list: freezed == list ? _self.list : list // ignore: cast_nullable_to_non_nullable
as EditorList?,canIndent: null == canIndent ? _self.canIndent : canIndent // ignore: cast_nullable_to_non_nullable
as bool,canOutdent: null == canOutdent ? _self.canOutdent : canOutdent // ignore: cast_nullable_to_non_nullable
as bool,canUndo: null == canUndo ? _self.canUndo : canUndo // ignore: cast_nullable_to_non_nullable
as bool,canRedo: null == canRedo ? _self.canRedo : canRedo // ignore: cast_nullable_to_non_nullable
as bool,selection: null == selection ? _self.selection : selection // ignore: cast_nullable_to_non_nullable
as EditorSelectionKind,node: freezed == node ? _self.node : node // ignore: cast_nullable_to_non_nullable
as EditorSelectedNode?,inTable: null == inTable ? _self.inTable : inTable // ignore: cast_nullable_to_non_nullable
as bool,link: freezed == link ? _self.link : link // ignore: cast_nullable_to_non_nullable
as EditorLinkInfo?,diaryLink: freezed == diaryLink ? _self.diaryLink : diaryLink // ignore: cast_nullable_to_non_nullable
as EditorDiaryLink?,selectedText: null == selectedText ? _self.selectedText : selectedText // ignore: cast_nullable_to_non_nullable
as String,contentError: null == contentError ? _self.contentError : contentError // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}
/// Create a copy of EditorState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$EditorSelectedNodeCopyWith<$Res>? get node {
    if (_self.node == null) {
    return null;
  }

  return $EditorSelectedNodeCopyWith<$Res>(_self.node!, (value) {
    return _then(_self.copyWith(node: value));
  });
}
}



/// @nodoc


class _EditorState extends EditorState {
  const _EditorState({ Set<EditorMark> marks = const <EditorMark>{}, this.block = EditorBlock.paragraph, this.list, this.canIndent = false, this.canOutdent = false, this.canUndo = false, this.canRedo = false, this.selection = EditorSelectionKind.caret, this.node, this.inTable = false, this.link, this.diaryLink, this.selectedText = '', this.contentError = false}): _marks = marks,super._();
  

 final  Set<EditorMark> _marks;
@override@JsonKey() Set<EditorMark> get marks {
  if (_marks is EqualUnmodifiableSetView) return _marks;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableSetView(_marks);
}

@override@JsonKey() final  EditorBlock block;
@override final  EditorList? list;
@override@JsonKey() final  bool canIndent;
@override@JsonKey() final  bool canOutdent;
@override@JsonKey() final  bool canUndo;
@override@JsonKey() final  bool canRedo;
@override@JsonKey() final  EditorSelectionKind selection;
@override final  EditorSelectedNode? node;
@override@JsonKey() final  bool inTable;
@override final  EditorLinkInfo? link;
@override final  EditorDiaryLink? diaryLink;
@override@JsonKey() final  String selectedText;
@override@JsonKey() final  bool contentError;

/// Create a copy of EditorState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$EditorStateCopyWith<_EditorState> get copyWith => __$EditorStateCopyWithImpl<_EditorState>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _EditorState&&const DeepCollectionEquality().equals(other.marks, _marks)&&(identical(other.block, block) || other.block == block)&&(identical(other.list, list) || other.list == list)&&(identical(other.canIndent, canIndent) || other.canIndent == canIndent)&&(identical(other.canOutdent, canOutdent) || other.canOutdent == canOutdent)&&(identical(other.canUndo, canUndo) || other.canUndo == canUndo)&&(identical(other.canRedo, canRedo) || other.canRedo == canRedo)&&(identical(other.selection, selection) || other.selection == selection)&&(identical(other.node, node) || other.node == node)&&(identical(other.inTable, inTable) || other.inTable == inTable)&&(identical(other.link, link) || other.link == link)&&(identical(other.diaryLink, diaryLink) || other.diaryLink == diaryLink)&&(identical(other.selectedText, selectedText) || other.selectedText == selectedText)&&(identical(other.contentError, contentError) || other.contentError == contentError));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_marks),block,list,canIndent,canOutdent,canUndo,canRedo,selection,node,inTable,link,diaryLink,selectedText,contentError);
}

@override
String toString() {
    return 'EditorState(marks: $marks, block: $block, list: $list, canIndent: $canIndent, canOutdent: $canOutdent, canUndo: $canUndo, canRedo: $canRedo, selection: $selection, node: $node, inTable: $inTable, link: $link, diaryLink: $diaryLink, selectedText: $selectedText, contentError: $contentError)';
}


}

/// @nodoc
abstract mixin class _$EditorStateCopyWith<$Res> implements $EditorStateCopyWith<$Res> {
  factory _$EditorStateCopyWith(_EditorState value, $Res Function(_EditorState) _then) = __$EditorStateCopyWithImpl;
@override @useResult
$Res call({
 Set<EditorMark> marks, EditorBlock block, EditorList? list, bool canIndent, bool canOutdent, bool canUndo, bool canRedo, EditorSelectionKind selection, EditorSelectedNode? node, bool inTable, EditorLinkInfo? link, EditorDiaryLink? diaryLink, String selectedText, bool contentError
});


@override $EditorSelectedNodeCopyWith<$Res>? get node;

}
/// @nodoc
class __$EditorStateCopyWithImpl<$Res>
    implements _$EditorStateCopyWith<$Res> {
  __$EditorStateCopyWithImpl(this._self, this._then);

  final _EditorState _self;
  final $Res Function(_EditorState) _then;

/// Create a copy of EditorState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? marks = null,Object? block = null,Object? list = freezed,Object? canIndent = null,Object? canOutdent = null,Object? canUndo = null,Object? canRedo = null,Object? selection = null,Object? node = freezed,Object? inTable = null,Object? link = freezed,Object? diaryLink = freezed,Object? selectedText = null,Object? contentError = null,}) {
  return _then(_EditorState(
marks: null == marks ? _self._marks : marks // ignore: cast_nullable_to_non_nullable
as Set<EditorMark>,block: null == block ? _self.block : block // ignore: cast_nullable_to_non_nullable
as EditorBlock,list: freezed == list ? _self.list : list // ignore: cast_nullable_to_non_nullable
as EditorList?,canIndent: null == canIndent ? _self.canIndent : canIndent // ignore: cast_nullable_to_non_nullable
as bool,canOutdent: null == canOutdent ? _self.canOutdent : canOutdent // ignore: cast_nullable_to_non_nullable
as bool,canUndo: null == canUndo ? _self.canUndo : canUndo // ignore: cast_nullable_to_non_nullable
as bool,canRedo: null == canRedo ? _self.canRedo : canRedo // ignore: cast_nullable_to_non_nullable
as bool,selection: null == selection ? _self.selection : selection // ignore: cast_nullable_to_non_nullable
as EditorSelectionKind,node: freezed == node ? _self.node : node // ignore: cast_nullable_to_non_nullable
as EditorSelectedNode?,inTable: null == inTable ? _self.inTable : inTable // ignore: cast_nullable_to_non_nullable
as bool,link: freezed == link ? _self.link : link // ignore: cast_nullable_to_non_nullable
as EditorLinkInfo?,diaryLink: freezed == diaryLink ? _self.diaryLink : diaryLink // ignore: cast_nullable_to_non_nullable
as EditorDiaryLink?,selectedText: null == selectedText ? _self.selectedText : selectedText // ignore: cast_nullable_to_non_nullable
as String,contentError: null == contentError ? _self.contentError : contentError // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

/// Create a copy of EditorState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$EditorSelectedNodeCopyWith<$Res>? get node {
    if (_self.node == null) {
    return null;
  }

  return $EditorSelectedNodeCopyWith<$Res>(_self.node!, (value) {
    return _then(_self.copyWith(node: value));
  });
}
}

// dart format on
